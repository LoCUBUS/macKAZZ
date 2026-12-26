import Foundation
import CoreGraphics

public enum CatAction: Equatable {
    case idle, sitting, standing, walking, running, jumping, resting, sleeping, stretching, grooming
    case chasing, following, toying, playing, dragging
}

public struct CatState {
    public var position: CGPoint
    public let kind: CatKind?
    public var action: CatAction = .idle
    public var facingRight = true
    public var remaining: TimeInterval = 2
    public var frame = 0

    public init(position: CGPoint, action: CatAction = .idle, kind: CatKind? = nil) {
        self.position = position
        self.action = action
        self.kind = kind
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

    @discardableResult
    public mutating func advanceAnimated(
        elapsed: TimeInterval,
        activity: Int,
        floor: CGRect,
        mouse: CGPoint,
        other: CGPoint?,
        choice: Int,
        animation: inout CatAnimationController,
        walkSpeed: CGFloat = WalkCycle.speed,
        runSpeed: CGFloat = WalkCycle.runSpeed,
        spriteScale: CGFloat = 1,
        autonomousInteractions: Bool = false
    ) throws -> CatAnimationAdvance {
        guard elapsed.isFinite && elapsed >= 0 else { throw AnimationAdvanceError.invalidElapsedTime }
        guard action != .dragging, elapsed > 0 else { return CatAnimationAdvance() }
        let current = animation.player.animation
        let countsTime: Bool
        switch action {
        case .resting: countsTime = current == .loaf
        case .sleeping: countsTime = current == .sleep
        case .sitting, .idle, .grooming: countsTime = current == .sit
        case .walking, .following, .toying: countsTime = current == .walk
        case .running, .chasing: countsTime = current == .run
        default: countsTime = true
        }
        let autonomousWalk = !autonomousInteractions && (action == .walking || action == .running)
        chooseAction(elapsed: countsTime && !autonomousWalk ? elapsed : 0, activity: activity, choice: choice,
                     autonomousInteractions: autonomousInteractions)
        let target = min(max(mouse.x, floor.minX), floor.maxX)
        if action == .toying {
            if target != position.x { facingRight = target > position.x }
        } else if action == .playing, let other, isApproaching(other) {
            facingRight = other.x > position.x
        }
        let walkingRoutine = !autonomousInteractions && (action == .walking || action == .running)
        let animationElapsed = walkingRoutine && (current == .walk || current == .run)
            ? min(elapsed, max(0, remaining)) : elapsed
        let advance = try animation.advanceDetailed(action: action,
                                                    approachingPlaymate: isApproaching(other),
                                                    elapsed: animationElapsed)
        if walkingRoutine { remaining -= advance.movingTime }
        for event in advance.events {
            guard case .frame(let clip, _, _) = event, clip == .walk || clip == .run else { continue }
            let distance = animation.player.horizontalStep(for: clip) * spriteScale
            let signed = facingRight ? distance : -distance
            let next = position.x + signed
            if next < floor.minX || next > floor.maxX {
                action = .standing
                remaining = 1
                break
            }
            if action == .chasing || action == .following || action == .toying {
                let tolerance = action == .toying ? distance / 2 : 30 * spriteScale
                if abs(target - position.x) <= tolerance ||
                    abs(target - next) > abs(target - position.x) {
                    action = .standing
                    remaining = 1
                    break
                }
            } else if action == .playing, let other,
                      abs(other.x - next) < 105 * spriteScale {
                break
            }
            position.x = next
            if action == .toying && abs(target - position.x) < distance / 2 {
                action = .standing
                remaining = 1
                break
            }
        }
        let verticalStep = CGFloat(12 + min(5, max(1, activity)) * 9) * elapsed
        let verticalDelta = floor.minY - position.y
        position.y += min(verticalStep, abs(verticalDelta)) * (verticalDelta >= 0 ? 1 : -1)
        frame += 1
        animation.select(action: action, approachingPlaymate: isApproaching(other))
        return advance
    }

    private mutating func chooseAction(elapsed: TimeInterval, activity: Int, choice: Int,
                                       autonomousInteractions: Bool = true) {
        let level = min(5, max(1, activity))
        remaining -= elapsed
        if remaining <= 0 {
            if !autonomousInteractions {
                chooseRoutine(activity: level, choice: choice)
                return
            }
            let roll = abs(choice % 100)
            let sleepLimit = 35 - 5 * level
            let idleLimit = 68 - 7 * level
            if roll < sleepLimit {
                action = (choice / 100).isMultiple(of: 2) ? .sleeping : .resting
                remaining = action == .sleeping
                    ? Double(30 + abs(choice / 100) % 91)
                    : Double(8 + abs(choice / 100) % 23)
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

    private mutating func chooseRoutine(activity: Int, choice: Int) {
        let roll = abs(choice % 100)
        let random = abs(choice / 100)
        let afterWalk = action == .walking || action == .running
        if afterWalk && roll < 50 {
            action = .sitting
        } else if afterWalk && roll < 75 {
            action = .resting
        } else if afterWalk {
            action = .walking
        } else if roll < 8 {
            action = .sleeping
        } else if roll < 18 {
            action = .resting
        } else if roll < 28 {
            action = .stretching
        } else if roll < 55 - activity * 5 {
            action = .sitting
        } else {
            let movement = random % 10
            action = activity >= 3 && movement == 0 ? .jumping :
                (activity >= 2 && movement < activity ? .running : .walking)
        }
        switch action {
        case .sleeping: remaining = Double(30 + random % 91)
        case .resting: remaining = Double(8 + random % 23)
        case .sitting:
            let bounds: ClosedRange<Int>
            switch kind {
            case .carlos: bounds = 6...14
            case .floki: bounds = 3...9
            case .cooky, .none: bounds = 5...12
            }
            remaining = Double(bounds.lowerBound + random % (bounds.upperBound - bounds.lowerBound + 1))
        case .jumping: remaining = 1.5
        case .stretching: remaining = 2
        case .running, .walking:
            facingRight = choice.isMultiple(of: 2)
            remaining = Double(1 + random % 3) * (action == .running ? 0.48 : 0.8)
        default: remaining = 2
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
