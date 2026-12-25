import Foundation

public struct CatAnimationController {
    public private(set) var player: CatAnimationPlayer
    private var desired: CatAnimation
    private var timeUntilBlink = Double.random(in: 3...8)

    public init(definitions: [CatAnimation: CatAnimationDefinition], initialAnimation: CatAnimation = .stand) {
        player = CatAnimationPlayer(definitions: definitions, initialAnimation: initialAnimation)
        desired = initialAnimation
    }

    public mutating func select(action: CatAction, approachingPlaymate: Bool = false) {
        let next: CatAnimation
        switch action {
        case .idle, .sitting, .grooming: next = .sit
        case .standing, .dragging: next = .stand
        case .walking: next = .walk
        case .running, .chasing: next = .run
        case .jumping: next = .jump
        case .resting: next = .loaf
        case .sleeping: next = .sleep
        case .stretching: next = .stretch
        case .playing: next = approachingPlaymate ? .walk : .play
        }
        guard next != desired else { return }

        let previous = desired
        desired = next
        if next == .sit {
            timeUntilBlink = Double.random(in: 3...8)
        } else if next == .loaf {
            timeUntilBlink = Double.random(in: 8...30)
        }
        if action == .dragging {
            player.start(.stand)
        } else if previous == .sleep && next != .sleep {
            player.start(.doze, reversed: true)
            player.request(next)
        } else if previous == .loaf && next == .sleep {
            player.start(.doze)
            player.request(.sleep)
        } else if next == .sit && [.stand, .walk, .run].contains(previous) {
            player.start(.sitDown)
            player.request(.sit)
        } else if next == .loaf && [.stand, .sit, .walk, .run].contains(previous) {
            player.start(.lieDown)
            player.request(.loaf)
        } else {
            player.start(next)
        }
    }

    @discardableResult
    public mutating func advance(action: CatAction, approachingPlaymate: Bool = false,
                                 elapsed: TimeInterval) throws -> TimeInterval {
        guard elapsed.isFinite && elapsed >= 0 else { throw AnimationAdvanceError.invalidElapsedTime }
        select(action: action, approachingPlaymate: approachingPlaymate)
        if action != .dragging {
            if desired == .sit || desired == .loaf {
                if player.animation == desired {
                    timeUntilBlink -= elapsed
                    if timeUntilBlink <= 0 {
                        let blink = desired == .sit
                            ? (Int.random(in: 0..<5) == 0 ? CatAnimation.wink : .blink)
                            : .loafBlink
                        player.start(blink)
                        player.request(desired)
                        timeUntilBlink = desired == .sit
                            ? Double.random(in: 3...8) : Double.random(in: 8...30)
                    }
                }
            }
            return try player.advance(by: elapsed)
        }
        return 0
    }
}
