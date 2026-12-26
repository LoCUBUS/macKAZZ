import Foundation

public enum CatAnimation: String, CaseIterable {
    case stand, walk, run, sitDown, sit, blink, wink, lieDown, loaf, loafBlink
    case doze, sleep, stretch, play, jump, land
}

public struct CatAnimationDefinition: Equatable {
    public let frameDurations: [TimeInterval]
    public let loops: Bool
    public let horizontalStep: CGFloat
    public let event: CatAnimationEventDefinition?

    public var duration: TimeInterval {
        frameDurations.reduce(0, +)
    }

    public init(frameDurations: [TimeInterval], loops: Bool, horizontalStep: CGFloat,
                event: CatAnimationEventDefinition? = nil) {
        self.frameDurations = frameDurations
        self.loops = loops
        self.horizontalStep = horizontalStep
        self.event = event
    }
}

public struct CatAnimationEventDefinition: Equatable {
    public let frame: Int
    public let name: String
    public let ballCenterRight: CGPoint
    public let ballCenterLeft: CGPoint

    public init(frame: Int, name: String, ballCenterRight: CGPoint, ballCenterLeft: CGPoint) {
        self.frame = frame
        self.name = name
        self.ballCenterRight = ballCenterRight
        self.ballCenterLeft = ballCenterLeft
    }
}

public enum CatAnimationEvent: Equatable {
    case frame(animation: CatAnimation, index: Int, offset: TimeInterval)
    case named(String, offset: TimeInterval)
    case completed(CatAnimation, offset: TimeInterval)
}

public struct CatAnimationAdvance {
    public var events: [CatAnimationEvent] = []
    public var movingTime: TimeInterval = 0
}

public enum AnimationRequestResult: Equatable {
    case started
    case alreadyActive
    case queued
    case queueFull
    case reservedForLanding
}

public enum AnimationAdvanceError: Error, Equatable {
    case invalidElapsedTime
}

public struct CatAnimationPlayer {
    public private(set) var animation: CatAnimation
    public private(set) var queuedAnimation: CatAnimation?
    private let definitions: [CatAnimation: CatAnimationDefinition]
    private var elapsed: TimeInterval = 0
    private var reversed = false
    public private(set) var frameIndex: Int = 0

    public init(definitions: [CatAnimation: CatAnimationDefinition], initialAnimation: CatAnimation = .stand) {
        self.definitions = definitions
        animation = initialAnimation
    }

    public var timeUntilCompletion: TimeInterval? {
        let definition = definitions[animation]!
        guard !definition.loops, definition.frameDurations.count > 1 else { return nil }
        let remaining = reversed ? 0...frameIndex : frameIndex...(definition.frameDurations.count - 1)
        return remaining.reduce(-elapsed) { $0 + definition.frameDurations[$1] }
    }

    public func horizontalStep(for animation: CatAnimation) -> CGFloat {
        definitions[animation]!.horizontalStep
    }

    public mutating func start(_ next: CatAnimation, reversed: Bool = false, skipFirstFrame: Bool = false) {
        animation = next
        queuedAnimation = nil
        elapsed = 0
        self.reversed = reversed
        frameIndex = reversed ? definitions[next]!.frameDurations.count - 1 : 0
        if skipFirstFrame && definitions[next]!.frameDurations.count > 1 {
            frameIndex += reversed ? -1 : 1
        }
    }

    @discardableResult
    public mutating func request(_ next: CatAnimation) -> AnimationRequestResult {
        guard next != .land else { return .reservedForLanding }
        guard next != animation else { return .alreadyActive }
        let definition = definitions[animation]!
        if definition.frameDurations.count == 1 || definition.loops {
            start(next)
            return .started
        }
        guard queuedAnimation == nil else { return .queueFull }
        queuedAnimation = next
        return .queued
    }

    @discardableResult
    public mutating func advance(by delta: TimeInterval) throws -> TimeInterval {
        try advanceDetailed(by: delta).movingTime
    }

    public mutating func advanceDetailed(by delta: TimeInterval) throws -> CatAnimationAdvance {
        guard delta.isFinite && delta >= 0 else { throw AnimationAdvanceError.invalidElapsedTime }
        var result = CatAnimationAdvance()
        var remaining = delta
        var offset: TimeInterval = 0
        while remaining > 0 {
            let definition = definitions[animation]!
            let isMoving = animation == .walk || animation == .run
            if definition.frameDurations.count == 1 {
                if isMoving { result.movingTime += remaining }
                break
            }
            let untilBoundary = definition.frameDurations[frameIndex] - elapsed
            let consumed = min(remaining, untilBoundary)
            if isMoving { result.movingTime += consumed }
            elapsed += consumed
            remaining -= consumed
            offset += consumed
            guard elapsed + 1e-10 >= definition.frameDurations[frameIndex] else { break }
            elapsed = 0
            let nextIndex = frameIndex + (reversed ? -1 : 1)
            if definition.frameDurations.indices.contains(nextIndex) {
                frameIndex = nextIndex
            } else if definition.loops {
                frameIndex = reversed ? definition.frameDurations.count - 1 : 0
            } else {
                let completed = animation
                let next = completed == .jump ? CatAnimation.land : (queuedAnimation ?? .stand)
                result.events.append(.completed(completed, offset: offset))
                animation = next
                frameIndex = 0
                reversed = false
                if completed != .jump {
                    queuedAnimation = nil
                }
                continue
            }
            result.events.append(.frame(animation: animation, index: frameIndex, offset: offset))
            if let event = definition.event, event.frame == frameIndex {
                result.events.append(.named(event.name, offset: offset))
            }
            if remaining < 1e-12 {
                remaining = 0
            }
        }
        return result
    }
}

public enum CatArtDirection {
    public static let frameWidth = 160
    public static let frameHeight = 160
    public static let anchorX = 80
    public static let anchorY = 148

    public static let carlosSwatches: [UInt32] = [0xaba6a0, 0x48434b, 0xffe5c4, 0xc9e581]
    public static let flokiSwatches: [UInt32] = [0x2b2b39, 0x535368, 0x78e567]
    public static let cookySwatches: [UInt32] = [0x8fa9ce, 0x314671, 0xffdc59]
}
