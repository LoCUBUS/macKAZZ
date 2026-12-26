import Foundation
import CoreGraphics

public func availableFloor(for position: CGPoint, on floor: CGRect, avoiding others: [CGPoint],
                           separation: CGFloat = 160) -> CGRect? {
    var low = floor.minX
    var high = floor.maxX
    for other in others where abs(other.y - position.y) < 1 {
        let delta = other.x - position.x
        guard abs(delta) >= separation else { return nil }
        if delta > 0 { high = min(high, other.x - separation) }
        else { low = max(low, other.x + separation) }
    }
    guard low <= high, (low...high).contains(position.x) else { return nil }
    return CGRect(x: low, y: floor.minY, width: high - low, height: 0)
}

public struct MouseChase {
    private var lastMouse: CGPoint?
    private var idle: TimeInterval = 4
    private var pendingDirection: Bool?
    private var directionTime: TimeInterval = 0
    private var moving = false
    private var running = false

    public init() {}

    public var isActive: Bool { idle < 4 }

    public mutating func observe(_ mouse: CGPoint, elapsed: TimeInterval) {
        if let lastMouse, lastMouse != mouse {
            idle = 0
        } else {
            idle += elapsed
        }
        lastMouse = mouse
        if idle >= 4 { stop() }
    }

    public mutating func start() {
        idle = 0
    }

    public mutating func stop() {
        idle = 4
        pendingDirection = nil
        directionTime = 0
        moving = false
        running = false
    }

    public mutating func action(position: CGFloat, target: CGFloat, facingRight: Bool,
                                elapsed: TimeInterval, scale: CGFloat = 1) -> (CatAction, Bool) {
        guard isActive else { return (.standing, facingRight) }
        let distance = abs(target - position)
        if moving {
            if distance < 30 * scale { moving = false; running = false }
        } else if distance > 46 * scale {
            moving = true
        }
        guard moving else { return (.standing, facingRight) }
        let direction = target > position
        if direction != facingRight {
            if pendingDirection != direction {
                pendingDirection = direction
                directionTime = 0
            }
            directionTime += elapsed
            guard directionTime >= 0.12 else { return (.standing, facingRight) }
        }
        pendingDirection = nil
        directionTime = 0
        if running {
            if distance < 140 * scale { running = false }
        } else if distance > 230 * scale {
            running = true
        }
        return (running ? .chasing : .following, direction)
    }
}

public struct YarnBall {
    public private(set) var x: CGFloat
    public private(set) var height: CGFloat = 0
    public private(set) var frame = 0
    public private(set) var isMoving = false
    private let limits: ClosedRange<CGFloat>
    private let scale: CGFloat
    private var direction: CGFloat = 1
    private var hopTime: TimeInterval = 0
    private var hopFactor: CGFloat = 1
    private var speed: CGFloat = 0
    private var frameDistance: CGFloat = 0

    public init(x: CGFloat, limits: ClosedRange<CGFloat>, scale: CGFloat = 1) {
        self.x = x
        self.limits = limits
        self.scale = scale
    }

    public mutating func hit(facingRight: Bool) {
        direction = facingRight ? 1 : -1
        hopTime = 0
        hopFactor = 1
        speed = 0
        isMoving = true
    }

    private mutating func travel(_ distance: CGFloat) {
        var remaining = distance
        while remaining > 1e-9 {
            let edge = direction > 0 ? limits.upperBound : limits.lowerBound
            let untilEdge = abs(edge - x)
            let amount = min(remaining, untilEdge)
            x += direction * amount
            frameDistance += direction * amount / (8 * scale)
            let index = Int(frameDistance)
            frame = ((index % 4) + 4) % 4
            remaining -= amount
            if remaining > 1e-9 || untilEdge < 1e-9 {
                direction = -direction
                hopFactor *= 0.5
                speed *= 0.5
                remaining *= 0.5
            } else {
                break
            }
        }
    }

    public mutating func advance(elapsed: TimeInterval) throws {
        guard elapsed.isFinite && elapsed >= 0 else { throw AnimationAdvanceError.invalidElapsedTime }
        guard isMoving, elapsed > 0 else { return }
        var remaining = elapsed
        if hopTime < 0.315 {
            let duration = min(remaining, 0.315 - hopTime)
            let start = hopTime * 1000
            let end = (hopTime + duration) * 1000
            let distance = (0.52 * end - 0.0006 * end * end) -
                (0.52 * start - 0.0006 * start * start)
            travel(CGFloat(distance) * scale * hopFactor)
            hopTime += duration
            remaining -= duration
            height = 18 * scale * CGFloat(sin(.pi * hopTime / 0.315))
            if hopTime >= 0.315 - 1e-10 {
                height = 0
                speed = 142 * scale * hopFactor
            }
        }
        while remaining > 1e-10 && speed >= 8 * scale {
            let deceleration = 180 * scale
            let untilStop = Double((speed - 8 * scale) / deceleration)
            let edge = direction > 0 ? limits.upperBound : limits.lowerBound
            let edgeDistance = abs(edge - x)
            let discriminant = max(0, speed * speed - 2 * deceleration * edgeDistance)
            let untilEdge = speed * speed >= 2 * deceleration * edgeDistance
                ? Double((speed - sqrt(discriminant)) / deceleration) : .infinity
            let duration = min(remaining, untilStop, untilEdge)
            let distance = speed * CGFloat(duration) - deceleration * CGFloat(duration * duration) / 2
            x += direction * distance
            frameDistance += direction * distance / (8 * scale)
            let index = Int(frameDistance)
            frame = ((index % 4) + 4) % 4
            speed -= deceleration * CGFloat(duration)
            remaining -= duration
            if untilEdge <= duration + 1e-10 {
                direction = -direction
                speed *= 0.5
            } else if untilStop <= duration + 1e-10 {
                speed = 0
                isMoving = false
                break
            }
        }
        if hopTime >= 0.315 && speed < 8 * scale { isMoving = false }
    }
}

public struct YarnRoundState {
    public enum Stage { case approaching, striking, rolling, jumping }

    public let floor: CGRect
    private let ballLimits: ClosedRange<CGFloat>
    public private(set) var target: CGFloat
    public private(set) var ball: YarnBall
    public private(set) var stage: Stage = .approaching
    public private(set) var strikesLeft: Int
    private var hitTriggered = false

    public init(floor: CGRect, target: CGFloat, ballX: CGFloat, strikes: Int,
                ballLimits: ClosedRange<CGFloat>? = nil) {
        self.floor = floor
        self.target = target
        let limits = ballLimits ?? floor.minX...floor.maxX
        self.ballLimits = limits
        self.ball = YarnBall(x: ballX, limits: limits)
        self.strikesLeft = strikes
    }

    public mutating func beginStrike(catX: CGFloat, facingRight: Bool, event: CatAnimationEventDefinition) {
        let contact = facingRight ? event.ballCenterRight : event.ballCenterLeft
        let ballX = catX + contact.x - CGFloat(CatArtDirection.anchorX)
        ball = YarnBall(x: ballX, limits: ballLimits)
        stage = .striking
        hitTriggered = false
    }

    public mutating func advance(events: [CatAnimationEvent], elapsed: TimeInterval,
                                 facingRight: Bool) throws {
        guard elapsed.isFinite && elapsed >= 0 else { throw AnimationAdvanceError.invalidElapsedTime }
        let alreadyMoving = ball.isMoving
        var hitTime: TimeInterval?
        for event in events {
            switch event {
            case .named("hit", let offset) where stage == .striking && !hitTriggered:
                ball.hit(facingRight: facingRight)
                strikesLeft -= 1
                hitTime = offset
                hitTriggered = true
            case .completed(.play, _) where stage == .striking:
                stage = .rolling
            default: break
            }
        }
        if let hitTime {
            try ball.advance(elapsed: max(0, elapsed - hitTime))
        } else if alreadyMoving {
            try ball.advance(elapsed: elapsed)
        }
    }

    public mutating func prepareNextStrike(catX: CGFloat, event: CatAnimationEventDefinition,
                                           shouldJump: Bool = false) -> Bool {
        guard stage == .rolling, !ball.isMoving, strikesLeft > 0 else { return false }
        let direction: CGFloat = catX < ball.x ? 1 : -1
        let contact = direction > 0 ? event.ballCenterRight : event.ballCenterLeft
        let rawTarget = ball.x - (contact.x - CGFloat(CatArtDirection.anchorX))
        let steps = ((rawTarget - catX) / 8).rounded()
        let next = catX + steps * 8
        let nextBall = next + contact.x - CGFloat(CatArtDirection.anchorX)
        guard (floor.minX...floor.maxX).contains(next),
              ballLimits.contains(nextBall),
              (floor.minX...floor.maxX).contains(nextBall + direction * 162),
              abs(rawTarget - next) <= 4 else { return false }
        target = next
        stage = shouldJump ? .jumping : .approaching
        return true
    }

    public mutating func finishJump() {
        guard stage == .jumping else { return }
        stage = .approaching
    }
}
