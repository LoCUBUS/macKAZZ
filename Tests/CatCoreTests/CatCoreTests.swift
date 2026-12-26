import XCTest
@testable import CatCore

final class CatCoreTests: XCTestCase {
    func testAvailableFloorRespectsOtherCatsAndActualLanes() {
        let floor = CGRect(x: -500, y: 0, width: 1000, height: 0)
        let position = CGPoint(x: 0, y: 0)
        XCTAssertEqual(availableFloor(for: position, on: floor, avoiding: []), floor)
        XCTAssertEqual(availableFloor(for: position, on: floor,
                                      avoiding: [CGPoint(x: -300, y: 0), CGPoint(x: 400, y: 0)]),
                       CGRect(x: -140, y: 0, width: 380, height: 0))
        XCTAssertNil(availableFloor(for: position, on: floor, avoiding: [CGPoint(x: 100, y: 0)]))
        XCTAssertEqual(availableFloor(for: position, on: floor, avoiding: [CGPoint(x: 100, y: 200)]), floor)
    }

    func testMouseChaseHysteresisDirectionAndTimeout() {
        var chase = MouseChase()
        chase.observe(.zero, elapsed: 0)
        chase.observe(CGPoint(x: 1, y: 0), elapsed: 0.01)
        XCTAssertEqual(chase.action(position: 0, target: 45, facingRight: true, elapsed: 0.01).0, .standing)
        XCTAssertEqual(chase.action(position: 0, target: 47, facingRight: true, elapsed: 0.01).0, .following)
        XCTAssertEqual(chase.action(position: 0, target: 231, facingRight: true, elapsed: 0.01).0, .chasing)
        XCTAssertEqual(chase.action(position: 0, target: 150, facingRight: true, elapsed: 0.01).0, .chasing)
        XCTAssertEqual(chase.action(position: 0, target: 139, facingRight: true, elapsed: 0.01).0, .following)
        XCTAssertEqual(chase.action(position: 0, target: -100, facingRight: true, elapsed: 0.06).0, .standing)
        let reversed = chase.action(position: 0, target: -100, facingRight: true, elapsed: 0.06)
        XCTAssertEqual(reversed.0, .following)
        XCTAssertFalse(reversed.1)
        XCTAssertEqual(chase.action(position: 0, target: 29, facingRight: false, elapsed: 0.01).0, .standing)
        chase.observe(CGPoint(x: 1, y: 0), elapsed: 4)
        XCTAssertFalse(chase.isActive)
    }

    func testYarnBallHopRollingAndLargeTickAtEdge() throws {
        var ball = YarnBall(x: 100, limits: 0...1000)
        ball.hit(facingRight: true)
        try ball.advance(elapsed: 0.315)
        XCTAssertEqual(ball.x, 204.265, accuracy: 0.0001)
        XCTAssertEqual(ball.height, 0, accuracy: 0.0001)
        try ball.advance(elapsed: 0.1)
        XCTAssertEqual(ball.x, 217.565, accuracy: 0.0001)

        var large = YarnBall(x: 100, limits: 0...180)
        var small = large
        large.hit(facingRight: true)
        small.hit(facingRight: true)
        try large.advance(elapsed: 0.8)
        for _ in 0..<80 { try small.advance(elapsed: 0.01) }
        XCTAssertEqual(large.x, small.x, accuracy: 0.0001)
        XCTAssertEqual(large.frame, small.frame)
        XCTAssertLessThan(large.x, 180)

        var left = YarnBall(x: 500, limits: 0...1000)
        left.hit(facingRight: false)
        try left.advance(elapsed: 0.01)
        XCTAssertEqual(left.frame, 0)
        try left.advance(elapsed: 0.01)
        XCTAssertEqual(left.frame, 3)
    }

    func testYarnRoundRespondsOnceToHitAndCanPlayAgain() throws {
        let sprites = try AssetPackSprites()
        var round = YarnRoundState(floor: CGRect(x: 0, y: 0, width: 1000, height: 0),
                                   target: 200, ballX: 292, strikes: 2)
        var player = CatAnimationPlayer(definitions: sprites.definitions, initialAnimation: .play)
        round.beginStrike(catX: 200, facingRight: true, event: sprites.playEvent)
        let beforeHit = try player.advanceDetailed(by: 0.344)
        try round.advance(events: beforeHit.events, elapsed: 0.344, facingRight: true)
        XCTAssertFalse(round.ball.isMoving)
        let hit = try player.advanceDetailed(by: 0.001)
        try round.advance(events: hit.events, elapsed: 0.001, facingRight: true)
        XCTAssertTrue(round.ball.isMoving)
        XCTAssertEqual(round.ball.x, 292, accuracy: 0.0001)
        XCTAssertEqual(round.strikesLeft, 1)
        try round.advance(events: hit.events, elapsed: 0, facingRight: true)
        XCTAssertEqual(round.strikesLeft, 1)

        let rest = try player.advanceDetailed(by: 0.315)
        try round.advance(events: rest.events, elapsed: 0.315, facingRight: true)
        try round.advance(events: [], elapsed: 2, facingRight: true)
        XCTAssertEqual(round.stage, .rolling)
        XCTAssertFalse(round.ball.isMoving)
        XCTAssertTrue(round.prepareNextStrike(catX: 200, event: sprites.playEvent, shouldJump: true))
        XCTAssertEqual(round.stage, .jumping)
        var jumping = CatAnimationController(definitions: sprites.definitions)
        let jumpEvents = try jumping.advanceDetailed(action: .jumping, elapsed: 1.2)
        XCTAssertTrue(jumpEvents.events.contains {
            if case .completed(.land, _) = $0 { return true }
            return false
        })
        round.finishJump()
        XCTAssertEqual(round.stage, .approaching)
        let next = round.target
        round.beginStrike(catX: next, facingRight: true, event: sprites.playEvent)
        player.start(.play)
        let second = try player.advanceDetailed(by: 0.66)
        try round.advance(events: second.events, elapsed: 0.66, facingRight: true)
        try round.advance(events: [], elapsed: 2, facingRight: true)
        XCTAssertEqual(round.strikesLeft, 0)
        XCTAssertFalse(round.prepareNextStrike(catX: next, event: sprites.playEvent))
    }

    func testCatAndYarnRoundAdvanceTogetherWithoutReturningToStart() throws {
        let sprites = try AssetPackSprites()
        let floor = CGRect(x: 0, y: 0, width: 1000, height: 0)
        var cat = CatState(position: CGPoint(x: 200, y: 0), action: .toying)
        cat.remaining = 60
        var animation = CatAnimationController(definitions: sprites.definitions)
        var round = YarnRoundState(floor: floor, target: 232, ballX: 324, strikes: 1)
        var lastX: CGFloat = round.ball.x
        var sawHit = false
        for _ in 0..<240 {
            if round.stage == .approaching && cat.action == .standing {
                cat.facingRight = round.ball.x > cat.position.x
                cat.action = .playing
                cat.remaining = 60
                round.beginStrike(catX: cat.position.x, facingRight: cat.facingRight, event: sprites.playEvent)
            }
            let result = try cat.advanceAnimated(elapsed: 1.0 / 60, activity: 3, floor: floor,
                                                 mouse: CGPoint(x: round.target, y: 0), other: nil,
                                                 choice: 1, animation: &animation)
            try round.advance(events: result.events, elapsed: 1.0 / 60, facingRight: cat.facingRight)
            if round.ball.isMoving || sawHit {
                sawHit = true
                XCTAssertGreaterThanOrEqual(round.ball.x, lastX - 0.0001)
            }
            lastX = round.ball.x
            if sawHit && round.stage == .rolling && !round.ball.isMoving { break }
        }
        XCTAssertTrue(sawHit)
        XCTAssertGreaterThan(round.ball.x, 450)
    }

    func testYarnUsesBallBoundaryRatherThanCatAnchorBoundary() throws {
        let sprites = try AssetPackSprites()
        var round = YarnRoundState(floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                                   target: 283, ballX: 375, strikes: 1, ballLimits: -60...560)
        var player = CatAnimationPlayer(definitions: sprites.definitions, initialAnimation: .play)
        round.beginStrike(catX: 283, facingRight: true, event: sprites.playEvent)
        let events = try player.advanceDetailed(by: 0.66)
        try round.advance(events: events.events, elapsed: 0.66, facingRight: true)
        try round.advance(events: [], elapsed: 2, facingRight: true)
        XCTAssertGreaterThan(round.ball.x, 500)
        XCTAssertLessThan(round.ball.x, 560)
    }

    func testCatSelectionPersistsIndependentChoicesIncludingNone() throws {
        let suite = "de.locubus.macKAZZ.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        var selection = CatSelection(defaults: defaults)
        XCTAssertEqual(selection.enabled, [.carlos, .floki])
        selection.setEnabled(false, for: .carlos)
        selection.setEnabled(false, for: .floki)
        XCTAssertTrue(CatSelection(defaults: defaults).enabled.isEmpty)
        selection.setEnabled(true, for: .cooky)
        XCTAssertEqual(CatSelection(defaults: defaults).enabled, [.cooky])
        selection.setEnabled(true, for: .carlos)
        selection.setEnabled(true, for: .floki)
        XCTAssertEqual(CatSelection(defaults: defaults).enabled, Set(CatKind.allCases))
    }

    func testNearestPlaymateHandlesSoloAndThreeCats() {
        let position = CGPoint(x: 100, y: 0)
        let near = CGPoint(x: 150, y: 0)
        let far = CGPoint(x: 500, y: 0)
        XCTAssertNil(nearestPlaymate(to: position, among: []))
        XCTAssertEqual(nearestPlaymate(to: position, among: [far]), far)
        XCTAssertEqual(nearestPlaymate(to: position, among: [far, near]), near)
    }

    func testWalkingStaysWithinBoundsAndTurns() {
        var cat = CatState(position: CGPoint(x: 99, y: 0))
        cat.action = .walking
        cat.remaining = 5
        cat.advance(elapsed: 1, activity: 3, floor: CGRect(x: 0, y: 10, width: 100, height: 0),
                    mouse: .zero, other: .zero, choice: 0)
        XCTAssertEqual(cat.position, CGPoint(x: 100, y: 10))
        XCTAssertFalse(cat.facingRight)
    }

    func testRunSpeedAndDraggingDoesNotMove() {
        var slow = CatState(position: .zero)
        slow.action = .running
        slow.remaining = 5
        var fast = slow
        slow.advance(elapsed: 1, activity: 1, floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                     mouse: .zero, other: .zero, choice: 0)
        fast.advance(elapsed: 1, activity: 5, floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                     mouse: .zero, other: .zero, choice: 0)
        XCTAssertEqual(fast.position.x, WalkCycle.runSpeed)
        XCTAssertEqual(slow.position.x, WalkCycle.runSpeed)
        fast.action = .dragging
        let before = fast.position
        fast.advance(elapsed: 1, activity: 5, floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                     mouse: .zero, other: .zero, choice: 0)
        XCTAssertEqual(fast.position, before)
    }

    func testRunningReversesAtExactEdgesAndKeepsMoving() {
        let floor = CGRect(x: 80, y: 0, width: 500, height: 0)
        var cat = CatState(position: CGPoint(x: 560, y: 0))
        cat.action = .running
        cat.remaining = 100

        cat.advance(elapsed: 0.06, activity: 5, floor: floor, mouse: .zero, other: .zero, choice: 0)
        XCTAssertEqual(cat.position.x, floor.maxX, accuracy: 0.001)
        XCTAssertFalse(cat.facingRight)

        cat.advance(elapsed: 0.06, activity: 5, floor: floor, mouse: .zero, other: .zero, choice: 0)
        XCTAssertEqual(cat.position.x, floor.maxX - WalkCycle.runSpeed * 0.06, accuracy: 0.001)
        XCTAssertFalse(cat.facingRight)

        cat.position.x = floor.minX + WalkCycle.runSpeed * 0.06
        cat.facingRight = false
        cat.advance(elapsed: 0.06, activity: 5, floor: floor, mouse: .zero, other: .zero, choice: 0)
        XCTAssertEqual(cat.position.x, floor.minX, accuracy: 0.001)
        XCTAssertTrue(cat.facingRight)
        cat.advance(elapsed: 0.06, activity: 5, floor: floor, mouse: .zero, other: .zero, choice: 0)
        XCTAssertGreaterThan(cat.position.x, floor.minX)
    }

    func testRunningContinuesMovingAcrossRepeatedBounces() {
        let floor = CGRect(x: 80, y: 0, width: 500, height: 0)
        var cat = CatState(position: CGPoint(x: 300, y: 0))
        cat.action = .running
        cat.remaining = 100
        var directionChanges = 0

        for _ in 0..<100 {
            let previousX = cat.position.x
            let previousDirection = cat.facingRight
            cat.advance(elapsed: 0.06, activity: 5, floor: floor, mouse: .zero,
                        other: .zero, choice: 0)
            XCTAssertNotEqual(cat.position.x, previousX)
            if cat.facingRight != previousDirection {
                directionChanges += 1
            }
        }

        XCTAssertGreaterThanOrEqual(directionChanges, 3)
    }

    func testChasingAtEdgeDoesNotFlipWhenAlreadyAtItsTarget() {
        let floor = CGRect(x: 80, y: 0, width: 500, height: 0)
        var cat = CatState(position: CGPoint(x: floor.maxX, y: 0))
        cat.action = .chasing
        cat.remaining = 100
        let target = cat.position
        cat.advance(elapsed: 0.06, activity: 5, floor: floor,
                    mouse: target, other: .zero, choice: 0)
        XCTAssertEqual(cat.position.x, floor.maxX)
        XCTAssertTrue(cat.facingRight)
        XCTAssertEqual(cat.action, .standing)
    }

    func testChasingStopsRunningAtTheReachableScreenEdge() {
        let floor = CGRect(x: 80, y: 0, width: 500, height: 0)
        var cat = CatState(position: CGPoint(x: 560, y: 0))
        cat.action = .chasing
        cat.remaining = 5
        cat.advance(elapsed: 0.06, activity: 5, floor: floor,
                    mouse: CGPoint(x: 1000, y: 0), other: .zero, choice: 0)
        XCTAssertEqual(cat.position.x, floor.maxX)
        XCTAssertEqual(cat.action, .standing)
    }

    func testWalkSpeedMatchesAnimationDistanceAtEveryActivity() {
        let floor = CGRect(x: 0, y: 0, width: 500, height: 0)
        for activity in 1...5 {
            var cat = CatState(position: .zero)
            cat.action = .walking
            cat.remaining = 5
            cat.advance(elapsed: 1, activity: activity, floor: floor, mouse: .zero,
                        other: .zero, choice: 0)
            XCTAssertEqual(cat.position.x, 80)
        }
    }

    func testRunningIsFasterThanWalkingAtSameActivity() {
        var walking = CatState(position: .zero)
        walking.action = .walking
        walking.remaining = 5
        var running = walking
        running.action = .running
        let floor = CGRect(x: 0, y: 0, width: 500, height: 0)
        walking.advance(elapsed: 1, activity: 3, floor: floor, mouse: .zero, other: .zero, choice: 0)
        running.advance(elapsed: 1, activity: 3, floor: floor, mouse: .zero, other: .zero, choice: 0)
        XCTAssertGreaterThan(running.position.x, walking.position.x)
    }

    func testClampingWorksWithNegativeScreenCoordinates() {
        let screen = CGRect(x: -1000, y: 200, width: 800, height: 600)
        XCTAssertEqual(clampedOrigin(CGPoint(x: -1100, y: 900), size: CGSize(width: 100, height: 100), in: screen),
                       CGPoint(x: -1000, y: 700))
    }

    func testPlayingApproachesOtherCatButStopsNearby() {
        var cat = CatState(position: .zero)
        cat.action = .playing
        cat.remaining = 5
        let floor = CGRect(x: 0, y: 0, width: 500, height: 0)
        cat.advance(elapsed: 1, activity: 3, floor: floor, mouse: .zero,
                    other: CGPoint(x: 200, y: 0), choice: 0)
        XCTAssertGreaterThan(cat.position.x, 0)
        let position = cat.position
        cat.advance(elapsed: 1, activity: 3, floor: floor, mouse: .zero,
                    other: CGPoint(x: 100, y: 0), choice: 0)
        XCTAssertEqual(cat.position, position)
    }

    func testRightFacingSpriteMovesTailToLeft() {
        XCTAssertEqual(spriteColumn(22, width: 24, facingRight: false), 22)
        XCTAssertEqual(spriteColumn(22, width: 24, facingRight: true), 1)
    }

    func testActivityChangeImmediatelyChangesBehavior() {
        var cat = CatState(position: .zero)
        cat.applyActivity(1)
        XCTAssertEqual(cat.action, .idle)
        cat.applyActivity(5)
        XCTAssertEqual(cat.action, .running)
        cat.action = .dragging
        cat.applyActivity(1)
        XCTAssertEqual(cat.action, .dragging)
    }

    func testHigherActivityChoosesMovementMoreOften() {
        let floor = CGRect(x: 0, y: 0, width: 500, height: 0)
        var quiet = CatState(position: .zero)
        var active = quiet
        quiet.remaining = 0
        active.remaining = 0
        quiet.advance(elapsed: 0.1, activity: 1, floor: floor, mouse: .zero, other: .zero, choice: 40)
        active.advance(elapsed: 0.1, activity: 5, floor: floor, mouse: .zero, other: .zero, choice: 40)
        XCTAssertEqual(quiet.action, .standing)
        XCTAssertEqual(active.action, .playing)
    }

    func testAdjacentDisplaysMayHaveDifferentBottomEdges() {
        let laptop = CGRect(x: 0, y: 0, width: 1000, height: 700)
        let monitor = CGRect(x: 1000, y: 150, width: 1600, height: 900)
        XCTAssertTrue(screensAreAdjacent(laptop, monitor, movingRight: true))
        XCTAssertTrue(screensAreAdjacent(monitor, laptop, movingRight: false))
        XCTAssertFalse(screensAreAdjacent(laptop, monitor, movingRight: false))
        XCTAssertFalse(screensAreAdjacent(laptop, CGRect(x: 1000, y: 701, width: 900, height: 500),
                                          movingRight: true))
    }

    func testChasingFollowsMouseHorizontallyAndStopsWithoutChasingItsHeight() {
        var cat = CatState(position: .zero)
        cat.action = .chasing
        cat.remaining = 5
        let floor = CGRect(x: 0, y: 0, width: 500, height: 0)
        cat.advance(elapsed: 1, activity: 3, floor: floor, mouse: CGPoint(x: 100, y: 200),
                    other: .zero, choice: 0)
        XCTAssertEqual(cat.position.x, 100)
        XCTAssertEqual(cat.position.y, floor.minY)
        XCTAssertEqual(cat.action, .standing)
    }

    func testEveryPoseIsDistinctForBothCats() {
        let actions: [CatAction] = [.idle, .standing, .walking, .running, .jumping, .playing,
                                    .resting, .sleeping, .stretching, .grooming]
        for kind in [CatKind.carlos, .floki] {
            let poses = actions.map { CatSprite.pixels(kind: kind, action: $0, frame: 10, facingRight: false) }
            for first in poses.indices {
                for second in poses.indices where second > first {
                    XCTAssertNotEqual(poses[first], poses[second], "\(actions[first]) and \(actions[second])")
                }
            }
            XCTAssertNotEqual(CatSprite.pixels(kind: kind, action: .sleeping, frame: 0, facingRight: false),
                              CatSprite.pixels(kind: kind, action: .sleeping, frame: 20, facingRight: false))
            XCTAssertNotEqual(CatSprite.pixels(kind: kind, action: .grooming, frame: 0, facingRight: false),
                              CatSprite.pixels(kind: kind, action: .grooming, frame: 10, facingRight: false))
        }
        XCTAssertNotEqual(CatSprite.pixels(kind: .carlos, action: .idle, frame: 10, facingRight: false),
                          CatSprite.pixels(kind: .floki, action: .idle, frame: 10, facingRight: false))
    }

    func testAdditionalActionsCanBeSelected() {
        let choices: [(Int, CatAction)] = [
            (0, .sleeping), (100, .resting), (20, .standing), (120, .sitting),
            (220, .stretching), (320, .grooming), (90, .jumping)
        ]
        for (choice, expected) in choices {
            var cat = CatState(position: .zero)
            cat.remaining = 0
            cat.advance(elapsed: 0.1, activity: 3, floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                        mouse: .zero, other: .zero, choice: choice)
            XCTAssertEqual(cat.action, expected, "choice \(choice)")
        }
    }

    func testJumpUsesItsAuthoredInPlaceTrajectory() {
        var cat = CatState(position: .zero)
        cat.action = .jumping
        cat.remaining = 1.5
        for _ in 0..<12 {
            cat.advance(elapsed: 0.125, activity: 3, floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                        mouse: .zero, other: .zero, choice: 20)
        }
        XCTAssertEqual(cat.position.x, 0, accuracy: 0.001)
        XCTAssertEqual(cat.position.y, 0)
    }

    func testSpriteMirrorsAllVisiblePixels() {
        for action in [CatAction.idle, .standing, .walking, .running, .jumping, .resting,
                       .sleeping, .stretching, .grooming] {
            let left = CatSprite.pixels(kind: .carlos, action: action, frame: 10, facingRight: false)
            let right = CatSprite.pixels(kind: .carlos, action: action, frame: 10, facingRight: true)
            XCTAssertEqual(left.map { Array($0.reversed()) }, right)
        }
    }

    func testWalkingAndRunningAnimateWhileFeetStayOnGround() {
        for kind in [CatKind.carlos, .floki] {
            for (action, cadence) in [(CatAction.walking, 5), (.running, 2)] {
                let frames = (0..<4).map {
                    CatSprite.pixels(kind: kind, action: action, frame: $0 * cadence, facingRight: false)
                }
                for index in 0..<4 {
                    XCTAssertNotEqual(frames[index], frames[(index + 1) % 4], "\(action) frame \(index)")
                    XCTAssertTrue(frames[index][CatSprite.height - 1].contains { $0 != nil })
                }
            }
            XCTAssertNotEqual(CatSprite.pixels(kind: kind, action: .walking, frame: 0, facingRight: false),
                              CatSprite.pixels(kind: kind, action: .running, frame: 0, facingRight: false))
        }
    }

    func testAnimatedPosesRemainConnected() {
        for action in [CatAction.idle, .standing, .walking, .running, .jumping, .resting,
                       .sleeping, .stretching, .grooming] {
            for frame in stride(from: 0, to: 40, by: 5) {
                let pixels = CatSprite.pixels(kind: .carlos, action: action, frame: frame, facingRight: false)
                let visible = Set((0..<CatSprite.height).flatMap { y in
                    (0..<CatSprite.width).compactMap { x in
                        pixels[y][x] == nil ? nil : y * CatSprite.width + x
                    }
                })
                guard let first = visible.first else {
                    XCTFail("Sprite must not be empty")
                    continue
                }
                var visited: Set<Int> = [first]
                var pending = [first]
                while let position = pending.popLast() {
                    let x = position % CatSprite.width
                    let y = position / CatSprite.width
                    for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                        let nx = x + dx
                        let ny = y + dy
                        guard (0..<CatSprite.width).contains(nx), (0..<CatSprite.height).contains(ny) else { continue }
                        let neighbor = ny * CatSprite.width + nx
                        if visible.contains(neighbor), visited.insert(neighbor).inserted {
                            pending.append(neighbor)
                        }
                    }

                }
                XCTAssertEqual(visited, visible, "Disconnected pixels for \(action), frame \(frame)")
            }
        }
    }
}
