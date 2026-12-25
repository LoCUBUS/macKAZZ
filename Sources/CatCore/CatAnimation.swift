import Foundation

public enum CatAnimation: String, CaseIterable {
    case stand, walk, run, sitDown, sit, blink, wink, lieDown, loaf, loafBlink
    case doze, sleep, stretch, play, jump, land
}

public struct CatAnimationDefinition: Equatable {
    public let frameDurations: [TimeInterval]
    public let loops: Bool
    public let horizontalStep: CGFloat

    public var duration: TimeInterval {
        frameDurations.reduce(0, +)
    }

    public init(frameDurations: [TimeInterval], loops: Bool, horizontalStep: CGFloat) {
        self.frameDurations = frameDurations
        self.loops = loops
        self.horizontalStep = horizontalStep
    }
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

    public init(definitions: [CatAnimation: CatAnimationDefinition], initialAnimation: CatAnimation = .stand) {
        self.definitions = definitions
        animation = initialAnimation
    }

    public var frameIndex: Int {
        let definition = definitions[animation]!
        let indices = reversed
            ? Array(definition.frameDurations.indices.reversed())
            : Array(definition.frameDurations.indices)
        var elapsed = self.elapsed
        for index in indices {
            let duration = definition.frameDurations[index]
            if elapsed < duration {
                return index
            }
            elapsed -= duration
        }
        return indices.last ?? 0
    }

    public mutating func start(_ next: CatAnimation, reversed: Bool = false) {
        animation = next
        queuedAnimation = nil
        elapsed = 0
        self.reversed = reversed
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
        guard delta.isFinite && delta >= 0 else { throw AnimationAdvanceError.invalidElapsedTime }
        var remaining = delta
        var movingTime: TimeInterval = 0
        while true {
            let definition = definitions[animation]!
            let isMoving = animation == .walk || animation == .run
            guard definition.frameDurations.count > 1 else {
                return movingTime + (isMoving ? remaining : 0)
            }
            let duration = definition.duration
            if definition.loops {
                elapsed = (elapsed + remaining.truncatingRemainder(dividingBy: duration))
                    .truncatingRemainder(dividingBy: duration)
                return movingTime + (isMoving ? remaining : 0)
            }
            let untilEnd = duration - elapsed
            if remaining < untilEnd {
                elapsed += remaining
                return movingTime + (isMoving ? remaining : 0)
            }
            if isMoving { movingTime += untilEnd }
            remaining -= untilEnd
            elapsed = 0
            reversed = false
            if animation == .jump {
                animation = .land
            } else {
                animation = queuedAnimation ?? .stand
                queuedAnimation = nil
            }
        }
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
