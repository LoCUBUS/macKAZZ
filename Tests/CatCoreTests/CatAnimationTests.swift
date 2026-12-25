import XCTest
import CoreFoundation
@testable import CatCore

final class CatAnimationTests: XCTestCase {
    func testEveryManifestFrameLoadsForAllCatsAndDirections() throws {
        let sprites = try AssetPackSprites()
        var frameTotal = 0
        for kind in CatKind.allCases {
            for animation in CatAnimation.allCases {
                for facingRight in [false, true] {
                    for index in 0..<sprites.frameCount(for: animation) {
                        let frame = sprites.frame(kind: kind, animation: animation, index: index,
                                                  facingRight: facingRight)
                        XCTAssertEqual(frame.image.width, 160)
                        XCTAssertEqual(frame.image.height, 160)
                        XCTAssertFalse(frame.isVisible(x: 0, y: 0))
                        XCTAssertTrue((0..<160).contains { x in
                            (0..<160).contains { y in frame.isVisible(x: x, y: y) }
                        }, "\(kind) \(animation) \(facingRight) \(index)")
                        frameTotal += 1
                    }
                }
            }
        }
        XCTAssertEqual(frameTotal, 528)
    }

    func testManifestTimingAndMovementMatchThePublishedClips() throws {
        let sprites = try AssetPackSprites()
        let walk = try XCTUnwrap(sprites.definitions[.walk])
        XCTAssertEqual(walk.frameDurations, Array(repeating: 0.1, count: 8))
        XCTAssertEqual(walk.horizontalStep, 8)
        XCTAssertTrue(walk.loops)

        let run = try XCTUnwrap(sprites.definitions[.run])
        XCTAssertEqual(run.frameDurations, Array(repeating: 0.06, count: 8))
        XCTAssertEqual(run.horizontalStep, 20)
        XCTAssertTrue(run.loops)

        let play = try XCTUnwrap(sprites.definitions[.play])
        XCTAssertEqual(play.frameDurations.reduce(0, +), 0.66, accuracy: 0.0001)
        XCTAssertFalse(play.loops)
        XCTAssertEqual(sprites.speed(for: .walk), 80)
        XCTAssertEqual(sprites.speed(for: .run), 160 / 0.48, accuracy: 0.001)
        XCTAssertEqual(WalkCycle.groundInset, 11)
    }

    func testIdleArtUsesAuthoredLeftAndRightFramesWithoutMirroring() throws {
        let sprites = try AssetPackSprites()
        for kind in CatKind.allCases {
            for animation in [CatAnimation.walk, .sit, .play] {
                let right = sprites.frame(kind: kind, animation: animation, index: 0, facingRight: true)
                let left = sprites.frame(kind: kind, animation: animation, index: 0, facingRight: false)
                let rightData = try XCTUnwrap(right.image.dataProvider?.data)
                let leftData = try XCTUnwrap(left.image.dataProvider?.data)
                XCTAssertFalse(CFEqual(rightData, leftData))

                for frame in [right, left] {
                    var bytes = [UInt8](repeating: 0, count: 160 * 160 * 4)
                    try bytes.withUnsafeMutableBytes { pixels in
                        let context = try XCTUnwrap(CGContext(data: pixels.baseAddress, width: 160, height: 160,
                            bitsPerComponent: 8, bytesPerRow: 160 * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                        frame.draw(in: context)
                    }
                    for point in [CGPoint(x: 40, y: 30), CGPoint(x: 40, y: 129),
                                  CGPoint(x: 75, y: 60), CGPoint(x: 119, y: 30),
                                  CGPoint(x: 119, y: 129)] {
                        let index = ((159 - Int(point.y)) * 160 + Int(point.x)) * 4 + 3
                        XCTAssertEqual(bytes[index] > 0, frame.isVisible(at: point),
                                       "\(kind) \(animation) \(point)")
                    }
                }
            }
        }
    }

    func testTrioArtworkContainsUpdatedFlokiAndCookyColors() throws {
        let sprites = try AssetPackSprites()
        for (kind, expectedColors) in [
            (CatKind.floki, [UInt32(0x2b2b39), 0x78e567]),
            (.cooky, [UInt32(0x8fa9ce), 0x314671, 0xffdc59])
        ] {
            for facingRight in [false, true] {
                let frame = sprites.frame(kind: kind, animation: .stand, index: 0, facingRight: facingRight)
                var bytes = [UInt8](repeating: 0, count: 160 * 160 * 4)
                try bytes.withUnsafeMutableBytes { pixels in
                    let context = try XCTUnwrap(CGContext(data: pixels.baseAddress, width: 160, height: 160,
                        bitsPerComponent: 8, bytesPerRow: 160 * 4, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                    frame.draw(in: context)
                }
                let colors = Set(stride(from: 0, to: bytes.count, by: 4).compactMap { index -> UInt32? in
                    guard bytes[index + 3] == 255 else { return nil }
                    return UInt32(bytes[index]) << 16 | UInt32(bytes[index + 1]) << 8 | UInt32(bytes[index + 2])
                })
                for color in expectedColors {
                    XCTAssertTrue(colors.contains(color), "\(kind) \(facingRight): missing \(color)")
                }
            }
        }
    }

    func testPlayingAloneDoesNotApproachADisabledCat() throws {
        let sprites = try AssetPackSprites()
        var cat = CatState(position: CGPoint(x: 200, y: 0), action: .playing)
        cat.remaining = 5
        let floor = CGRect(x: 0, y: 0, width: 1000, height: 0)
        var animation = CatAnimationController(definitions: sprites.definitions, initialAnimation: .walk)
        try cat.advanceAnimated(elapsed: 0.1, activity: 3, floor: floor, mouse: .zero,
                                other: nil, choice: 0, animation: &animation)
        XCTAssertEqual(cat.position.x, 200)
        XCTAssertEqual(animation.player.animation, .play)
        try cat.advanceAnimated(elapsed: 0.1, activity: 3, floor: floor, mouse: .zero,
                                other: CGPoint(x: 500, y: 0), choice: 0, animation: &animation)
        XCTAssertGreaterThan(cat.position.x, 200)
        XCTAssertEqual(animation.player.animation, .walk)
    }

    func testPlayerUsesVariableFrameDurationsAndLoops() throws {
        let sprites = try AssetPackSprites()
        var player = CatAnimationPlayer(definitions: sprites.definitions)
        XCTAssertEqual(player.request(.walk), .started)
        try player.advance(by: 0.25)
        XCTAssertEqual(player.frameIndex, 2)
        try player.advance(by: 0.55)
        XCTAssertEqual(player.frameIndex, 0)

        player.start(.run)
        try player.advance(by: 0.48)
        XCTAssertEqual(player.frameIndex, 0)

        player.start(.play)
        try player.advance(by: 0.18)
        XCTAssertEqual(player.frameIndex, 2)
    }

    func testRunAnimationAndWorldPositionAdvanceTogether() throws {
        let sprites = try AssetPackSprites()
        var player = CatAnimationPlayer(definitions: sprites.definitions, initialAnimation: .run)
        var cat = CatState(position: CGPoint(x: 100, y: 0))
        cat.action = .running
        cat.remaining = 100
        let floor = CGRect(x: 0, y: 0, width: 5000, height: 0)

        for frame in 0..<sprites.frameCount(for: .run) {
            let previousX = cat.position.x
            cat.advance(elapsed: 0.06, activity: 5, floor: floor, mouse: .zero, other: .zero,
                        choice: 0, runSpeed: sprites.speed(for: .run))
            try player.advance(by: 0.06)
            XCTAssertEqual(cat.position.x - previousX, 20, accuracy: 0.001)
            XCTAssertEqual(player.frameIndex, (frame + 1) % sprites.frameCount(for: .run))
        }
    }

    func testWakingBeforeMovingDoesNotMoveInLyingPose() throws {
        let sprites = try AssetPackSprites()
        let floor = CGRect(x: 0, y: 0, width: 2000, height: 0)
        let other = CGPoint(x: 1500, y: 0)
        for mode in 0..<5 {
            var cat = CatState(position: CGPoint(x: 500, y: 0), action: .sleeping)
            var animation = CatAnimationController(definitions: sprites.definitions, initialAnimation: .sleep)
            if mode == 0 {
                cat.remaining = 0
            } else if mode == 1 {
                cat.applyActivity(5)
            } else {
                cat.action = mode == 2 ? .chasing : (mode == 3 ? .walking : .playing)
                cat.remaining = 8
            }

            for _ in 0..<11 {
                let previousX = cat.position.x
                try cat.advanceAnimated(elapsed: 0.1, activity: 3, floor: floor,
                                        mouse: other, other: other,
                                        choice: 190, animation: &animation)
                XCTAssertEqual(cat.position.x, previousX, accuracy: 0.001, "mode \(mode)")
                XCTAssertEqual(animation.player.animation, .doze)
            }

            try cat.advanceAnimated(elapsed: 0.1, activity: 3, floor: floor,
                                    mouse: other, other: other,
                                    choice: 190, animation: &animation)
            let running = mode < 3
            XCTAssertEqual(animation.player.animation, running ? .run : .walk)
            let wakeDuration = try XCTUnwrap(sprites.definitions[.doze]).duration
            let speed = running ? WalkCycle.runSpeed : WalkCycle.speed
            XCTAssertEqual(cat.position.x, 500 + speed * (1.2 - wakeDuration), accuracy: 0.001)
        }
    }

    func testWakingToStandCompletesWithoutMoving() throws {
        let sprites = try AssetPackSprites()
        var cat = CatState(position: CGPoint(x: 500, y: 0), action: .standing)
        cat.remaining = 5
        var animation = CatAnimationController(definitions: sprites.definitions, initialAnimation: .sleep)
        let floor = CGRect(x: 0, y: 0, width: 2000, height: 0)

        try cat.advanceAnimated(elapsed: 0.5, activity: 3, floor: floor, mouse: .zero,
                                other: .zero, choice: 0, animation: &animation)
        XCTAssertEqual(animation.player.animation, .doze)
        XCTAssertEqual(cat.position.x, 500)
        try cat.advanceAnimated(elapsed: 0.7, activity: 3, floor: floor, mouse: .zero,
                                other: .zero, choice: 0, animation: &animation)
        XCTAssertEqual(animation.player.animation, .stand)
        XCTAssertEqual(cat.position.x, 500)
    }

    func testAnimatedMovementAndChaseArrivalStayInSync() throws {
        let sprites = try AssetPackSprites()
        var cat = CatState(position: CGPoint(x: 100, y: 0), action: .running)
        cat.remaining = 5
        var animation = CatAnimationController(definitions: sprites.definitions, initialAnimation: .run)
        let floor = CGRect(x: 0, y: 0, width: 1000, height: 0)

        try cat.advanceAnimated(elapsed: 0.06, activity: 3, floor: floor, mouse: .zero,
                                other: .zero, choice: 0, animation: &animation)
        XCTAssertEqual(cat.position.x, 120, accuracy: 0.001)
        XCTAssertEqual(animation.player.animation, .run)

        cat.action = .chasing
        try cat.advanceAnimated(elapsed: 0.06, activity: 3, floor: floor,
                                mouse: CGPoint(x: 130, y: 0), other: .zero,
                                choice: 0, animation: &animation)
        XCTAssertEqual(cat.position.x, 130, accuracy: 0.001)
        XCTAssertEqual(cat.action, .standing)
        XCTAssertEqual(animation.player.animation, .stand)
    }

    func testWakingAtEdgeDoesNotTurnUntilMovementStarts() throws {
        let sprites = try AssetPackSprites()
        let floor = CGRect(x: 0, y: 0, width: 500, height: 0)
        var cat = CatState(position: CGPoint(x: floor.maxX, y: 0), action: .running)
        cat.remaining = 5
        var animation = CatAnimationController(definitions: sprites.definitions, initialAnimation: .sleep)

        try cat.advanceAnimated(elapsed: 0.5, activity: 3, floor: floor, mouse: .zero,
                                other: .zero, choice: 0, animation: &animation)
        XCTAssertEqual(cat.position.x, floor.maxX)
        XCTAssertTrue(cat.facingRight)
        try cat.advanceAnimated(elapsed: 0.7, activity: 3, floor: floor, mouse: .zero,
                                other: .zero, choice: 0, animation: &animation)
        XCTAssertEqual(animation.player.animation, .run)
        XCTAssertFalse(cat.facingRight)
    }

    func testControllerUsesSitDownAndDozeTransitions() throws {
        let sprites = try AssetPackSprites()
        var controller = CatAnimationController(definitions: sprites.definitions)
        try controller.advance(action: .walking, elapsed: 0.25)
        XCTAssertEqual(controller.player.animation, .walk)
        XCTAssertEqual(controller.player.frameIndex, 2)

        try controller.advance(action: .sitting, elapsed: 0.2)
        XCTAssertEqual(controller.player.animation, .sitDown)
        try controller.advance(action: .sitting, elapsed: 0.38)
        XCTAssertEqual(controller.player.animation, .sit)

        try controller.advance(action: .resting, elapsed: 0)
        XCTAssertEqual(controller.player.animation, .lieDown)
        try controller.advance(action: .resting, elapsed: 0.6)
        XCTAssertEqual(controller.player.animation, .loaf)

        try controller.advance(action: .sleeping, elapsed: 0)
        XCTAssertEqual(controller.player.animation, .doze)
        try controller.advance(action: .sleeping, elapsed: 1.17)
        XCTAssertEqual(controller.player.animation, .sleep)
        try controller.advance(action: .resting, elapsed: 0)
        XCTAssertEqual(controller.player.animation, .doze)
        XCTAssertEqual(controller.player.frameIndex, 5)
        try controller.advance(action: .resting, elapsed: 1.17)
        XCTAssertEqual(controller.player.animation, .loaf)
    }

    func testJumpAlwaysCompletesItsLandingClip() throws {
        let sprites = try AssetPackSprites()
        var player = CatAnimationPlayer(definitions: sprites.definitions)
        XCTAssertEqual(player.request(.jump), .started)
        XCTAssertEqual(player.request(.land), .reservedForLanding)
        XCTAssertEqual(player.request(.run), .queued)
        try player.advance(by: 0.72)
        XCTAssertEqual(player.animation, .land)
        try player.advance(by: 0.33)
        XCTAssertEqual(player.animation, .run)
    }

    func testPlayerRejectsInvalidTimeWithoutChangingState() throws {
        let sprites = try AssetPackSprites()
        var player = CatAnimationPlayer(definitions: sprites.definitions)
        XCTAssertEqual(player.request(.play), .started)
        try player.advance(by: 0.25)
        for invalid in [-1.0, .infinity, .nan] {
            XCTAssertThrowsError(try player.advance(by: invalid)) {
                XCTAssertEqual($0 as? AnimationAdvanceError, .invalidElapsedTime)
            }
            XCTAssertEqual(player.animation, .play)
            XCTAssertEqual(player.frameIndex, 2)
        }
    }
}
