import Foundation
import CoreGraphics

public enum CatAction: Equatable {
    case idle, sitting, standing, walking, running, jumping, resting, sleeping, stretching, grooming
    case chasing, playing, dragging
}

public struct CatState {
    public var position: CGPoint
    public var action: CatAction = .idle
    public var facingRight = true
    public var remaining: TimeInterval = 2
    public var frame = 0

    public init(position: CGPoint, action: CatAction = .idle) {
        self.position = position
        self.action = action
    }

    public mutating func applyActivity(_ activity: Int) {
        guard action != .dragging else { return }
        let level = min(5, max(1, activity))
        action = level == 1 ? .idle : (level >= 4 ? .running : .walking)
        remaining = level == 1 ? 3 : Double(level + 2)
    }

    public mutating func advance(
        elapsed: TimeInterval,
        activity: Int,
        floor: CGRect,
        mouse: CGPoint,
        other: CGPoint?,
        choice: Int,
        walkSpeed: CGFloat = WalkCycle.speed,
        runSpeed: CGFloat = WalkCycle.runSpeed
    ) {
        guard action != .dragging, elapsed > 0 else { return }
        chooseAction(elapsed: elapsed, activity: activity, choice: choice)
        move(elapsed: elapsed, movingTime: elapsed, activity: activity, floor: floor, mouse: mouse,
             other: other, walkSpeed: walkSpeed, runSpeed: runSpeed)
    }

    public mutating func advanceAnimated(
        elapsed: TimeInterval,
        activity: Int,
        floor: CGRect,
        mouse: CGPoint,
        other: CGPoint?,
        choice: Int,
        animation: inout CatAnimationController,
        walkSpeed: CGFloat = WalkCycle.speed,
        runSpeed: CGFloat = WalkCycle.runSpeed
    ) throws {
        guard elapsed.isFinite && elapsed >= 0 else { throw AnimationAdvanceError.invalidElapsedTime }
        guard action != .dragging, elapsed > 0 else { return }
        chooseAction(elapsed: elapsed, activity: activity, choice: choice)
        let movingTime = try animation.advance(action: action,
                                               approachingPlaymate: isApproaching(other),
                                               elapsed: elapsed)
        move(elapsed: elapsed, movingTime: movingTime, activity: activity, floor: floor, mouse: mouse,
             other: other, walkSpeed: walkSpeed, runSpeed: runSpeed)
        animation.select(action: action, approachingPlaymate: isApproaching(other))
    }

    private mutating func chooseAction(elapsed: TimeInterval, activity: Int, choice: Int) {
        let level = min(5, max(1, activity))
        remaining -= elapsed
        if remaining <= 0 {
            let roll = abs(choice % 100)
            let sleepLimit = 35 - 5 * level
            let idleLimit = 68 - 7 * level
            if roll < sleepLimit {
                action = (choice / 100).isMultiple(of: 2) ? .sleeping : .resting
                remaining = Double(13 - level)
            } else if roll < idleLimit {
                switch abs(choice / 100) % 4 {
                case 0: action = .standing
                case 1: action = .sitting
                case 2: action = .stretching
                default: action = .grooming
                }
                remaining = Double(7 - level)
            } else if roll < idleLimit + 15 {
                action = .playing
                remaining = 2.5
            } else if roll < idleLimit + 30 {
                action = .chasing
                remaining = Double(level) + 1
            } else {
                let movement = abs(choice / 100) % 10
                action = level >= 3 && movement == 0 ? .jumping :
                    (level >= 2 && movement < level ? .running : .walking)
                facingRight = choice.isMultiple(of: 2)
                remaining = action == .jumping ? 1.5 : Double(level) + 2
            }
        }
    }

    private mutating func move(elapsed: TimeInterval, movingTime: TimeInterval, activity: Int,
                               floor: CGRect, mouse: CGPoint, other: CGPoint?,
                               walkSpeed: CGFloat, runSpeed: CGFloat) {
        let level = min(5, max(1, activity))
        let chaseTargetX = min(max(mouse.x, floor.minX), floor.maxX)
        if action == .chasing {
            facingRight = chaseTargetX >= position.x
        } else if action == .playing, let other {
            facingRight = other.x >= position.x
        }

        let wantsToPlay = action == .playing && isApproaching(other)
        if action == .walking || action == .running || action == .jumping || action == .chasing || wantsToPlay {
            let speed: CGFloat
            switch action {
            case .walking, .playing: speed = walkSpeed
            case .running, .chasing: speed = runSpeed
            case .jumping: speed = 0
            default: speed = 0
            }
            let step = speed * movingTime
            let movement: CGFloat
            if action == .chasing {
                let delta = chaseTargetX - position.x
                movement = min(step, abs(delta)) * (delta >= 0 ? 1 : -1)
            } else if wantsToPlay, let other {
                let delta = other.x - position.x
                movement = min(step, max(0, abs(delta) - 105)) * (delta >= 0 ? 1 : -1)
            } else {
                movement = (facingRight ? 1 : -1) * step
            }
            position.x += movement
            if position.x < floor.minX || (position.x == floor.minX && movement < 0) {
                position.x = floor.minX
                facingRight = true
            } else if position.x > floor.maxX || (position.x == floor.maxX && movement > 0) {
                position.x = floor.maxX
                facingRight = false
            }
        }
        let targetY = floor.minY
        let verticalStep = CGFloat(12 + level * 9) * elapsed
        let verticalDelta = targetY - position.y
        position.y += min(verticalStep, abs(verticalDelta)) * (verticalDelta >= 0 ? 1 : -1)
        if action == .chasing && abs(chaseTargetX - position.x) <= 0.5 {
            action = .standing
        }
        frame += 1
    }

    public func isApproaching(_ other: CGPoint?) -> Bool {
        guard let other else { return false }
        return abs(other.x - position.x) > 105
    }
}

public func nearestPlaymate(to position: CGPoint, among others: [CGPoint]) -> CGPoint? {
    others.min {
        hypot($0.x - position.x, $0.y - position.y) < hypot($1.x - position.x, $1.y - position.y)
    }
}

public func clampedOrigin(_ point: CGPoint, size: CGSize, in screen: CGRect) -> CGPoint {
    CGPoint(
        x: min(max(point.x, screen.minX), max(screen.minX, screen.maxX - size.width)),
        y: min(max(point.y, screen.minY), max(screen.minY, screen.maxY - size.height))
    )
}

public func spriteColumn(_ column: Int, width: Int, facingRight: Bool) -> Int {
    facingRight ? width - 1 - column : column
}

public func screensAreAdjacent(_ first: CGRect, _ second: CGRect, movingRight: Bool) -> Bool {
    let gap = movingRight ? second.minX - first.maxX : first.minX - second.maxX
    let verticalOverlap = min(first.maxY, second.maxY) - max(first.minY, second.minY)
    return abs(gap) <= 1 && verticalOverlap > 0
}
