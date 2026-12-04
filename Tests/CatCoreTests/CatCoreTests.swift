import XCTest
@testable import CatCore

final class CatCoreTests: XCTestCase {
    func testWalkingStaysWithinBoundsAndTurns() {
        var cat = CatState(position: CGPoint(x: 99, y: 0))
        cat.action = .walking
        cat.remaining = 5
        cat.advance(elapsed: 1, activity: 3, floor: CGRect(x: 0, y: 10, width: 100, height: 0),
                    mouse: .zero, other: .zero, choice: 0)
        XCTAssertEqual(cat.position, CGPoint(x: 100, y: 10))
        XCTAssertFalse(cat.facingRight)
    }

    func testActivityChangesSpeedAndDraggingDoesNotMove() {
        var slow = CatState(position: .zero)
        slow.action = .walking
        slow.remaining = 5
        var fast = slow
        slow.advance(elapsed: 1, activity: 1, floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                     mouse: .zero, other: .zero, choice: 0)
        fast.advance(elapsed: 1, activity: 5, floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                     mouse: .zero, other: .zero, choice: 0)
        XCTAssertGreaterThan(fast.position.x, slow.position.x)
        fast.action = .dragging
        let before = fast.position
        fast.advance(elapsed: 1, activity: 5, floor: CGRect(x: 0, y: 0, width: 500, height: 0),
                     mouse: .zero, other: .zero, choice: 0)
        XCTAssertEqual(fast.position, before)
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
        XCTAssertEqual(cat.action, .walking)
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
        XCTAssertEqual(quiet.action, .idle)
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

    func testChasingMovesTowardMouseAndReturnsToFloor() {
        var cat = CatState(position: .zero)
        cat.action = .chasing
        cat.remaining = 5
        let floor = CGRect(x: 0, y: 0, width: 500, height: 0)
        cat.advance(elapsed: 1, activity: 3, floor: floor, mouse: CGPoint(x: 100, y: 200),
                    other: .zero, choice: 0, ceiling: 150)
        XCTAssertGreaterThan(cat.position.x, 0)
        XCTAssertGreaterThan(cat.position.y, 0)
        XCTAssertLessThanOrEqual(cat.position.y, 150)
        let airborneY = cat.position.y
        cat.action = .idle
        cat.advance(elapsed: 0.1, activity: 3, floor: floor, mouse: .zero,
                    other: .zero, choice: 0, ceiling: 150)
        XCTAssertLessThan(cat.position.y, airborneY)
        XCTAssertGreaterThanOrEqual(cat.position.y, 0)
    }
}
