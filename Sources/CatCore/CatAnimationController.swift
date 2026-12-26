import Foundation

public struct CatAnimationController {
    private enum Pose {
        case stand, sit, loaf, sleep
    }

    public private(set) var player: CatAnimationPlayer
    private var desired: CatAnimation
    private var pose: Pose
    private var transitionEnd: Pose?
    private var oneShotDone = false
    private let randomDelay: (ClosedRange<TimeInterval>) -> TimeInterval
    private let randomWink: () -> Bool
    private var timeUntilBlink: TimeInterval

    public init(definitions: [CatAnimation: CatAnimationDefinition], initialAnimation: CatAnimation = .stand,
                randomDelay: @escaping (ClosedRange<TimeInterval>) -> TimeInterval = { Double.random(in: $0) },
                randomWink: @escaping () -> Bool = { Int.random(in: 0..<5) == 0 }) {
        player = CatAnimationPlayer(definitions: definitions, initialAnimation: initialAnimation)
        desired = initialAnimation
        self.randomDelay = randomDelay
        self.randomWink = randomWink
        timeUntilBlink = randomDelay(initialAnimation == .loaf ? 8...30 : 3...8)
        switch initialAnimation {
        case .sit: pose = .sit
        case .loaf: pose = .loaf
        case .sleep: pose = .sleep
        default: pose = .stand
        }
    }

    public mutating func select(action: CatAction, approachingPlaymate: Bool = false) {
        let next: CatAnimation
        switch action {
        case .idle, .sitting, .grooming: next = .sit
        case .standing, .dragging: next = .stand
        case .walking, .following, .toying: next = .walk
        case .running, .chasing: next = .run
        case .jumping: next = .jump
        case .resting: next = .loaf
        case .sleeping: next = .sleep
        case .stretching: next = .stretch
        case .playing: next = approachingPlaymate ? .walk : .play
        }
        if next != desired {
            desired = next
            oneShotDone = false
            if next == .sit || next == .loaf {
                timeUntilBlink = randomDelay(next == .sit ? 3...8 : 8...30)
            }
        }
        if action == .dragging {
            transitionEnd = nil
            pose = .stand
            player.start(.stand)
            return
        }
        prepare()
    }

    public mutating func forceStatic(action: CatAction) {
        switch action {
        case .resting, .sleeping:
            pose = .loaf
            desired = .loaf
        case .idle, .sitting, .grooming:
            pose = .sit
            desired = .sit
        default:
            pose = .stand
            desired = .stand
        }
        transitionEnd = nil
        oneShotDone = false
        player.start(desired)
    }

    private mutating func transition(_ animation: CatAnimation, reversed: Bool, to pose: Pose) {
        transitionEnd = pose
        player.start(animation, reversed: reversed, skipFirstFrame: true)
    }

    private mutating func prepare() {
        guard transitionEnd == nil else { return }
        if [.jump, .land, .play, .stretch, .blink, .wink, .loafBlink].contains(player.animation) {
            return
        }
        let target: Pose
        switch desired {
        case .sit: target = .sit
        case .loaf: target = .loaf
        case .sleep: target = .sleep
        default: target = .stand
        }
        if pose != target {
            switch pose {
            case .sleep:
                transition(.doze, reversed: true, to: .loaf)
            case .loaf:
                if target == .sleep {
                    transition(.doze, reversed: false, to: .sleep)
                } else {
                    transition(.lieDown, reversed: true, to: .stand)
                }
            case .sit:
                transition(.sitDown, reversed: true, to: .stand)
            case .stand:
                if target == .sit {
                    transition(.sitDown, reversed: false, to: .sit)
                } else {
                    transition(.lieDown, reversed: false, to: .loaf)
                }
            }
            return
        }
        if oneShotDone && [.jump, .play, .stretch].contains(desired) {
            if player.animation != .stand { player.start(.stand) }
        } else if player.animation != desired {
            player.start(desired)
        }
    }

    @discardableResult
    public mutating func advance(action: CatAction, approachingPlaymate: Bool = false,
                                 elapsed: TimeInterval) throws -> TimeInterval {
        try advanceDetailed(action: action, approachingPlaymate: approachingPlaymate,
                            elapsed: elapsed).movingTime
    }

    public mutating func advanceDetailed(action: CatAction, approachingPlaymate: Bool = false,
                                         elapsed: TimeInterval) throws -> CatAnimationAdvance {
        guard elapsed.isFinite && elapsed >= 0 else { throw AnimationAdvanceError.invalidElapsedTime }
        select(action: action, approachingPlaymate: approachingPlaymate)
        guard action != .dragging else { return CatAnimationAdvance() }
        var result = CatAnimationAdvance()
        var remaining = elapsed
        var offset: TimeInterval = 0
        while remaining > 1e-12 {
            let resting = (player.animation == .sit || player.animation == .loaf) && player.animation == desired
            if resting && timeUntilBlink <= 1e-12 {
                let blink: CatAnimation = desired == .sit
                    ? (randomWink() ? .wink : .blink) : .loafBlink
                player.start(blink, skipFirstFrame: true)
                timeUntilBlink = randomDelay(desired == .sit ? 3...8 : 8...30)
                continue
            }
            let chunk = min(remaining, player.timeUntilCompletion ?? remaining,
                            resting ? timeUntilBlink : remaining)
            if resting { timeUntilBlink -= chunk }
            let advance = try player.advanceDetailed(by: chunk)
            result.movingTime += advance.movingTime
            for event in advance.events {
                switch event {
                case .frame(let animation, let index, let time):
                    result.events.append(.frame(animation: animation, index: index, offset: offset + time))
                case .named(let name, let time):
                    result.events.append(.named(name, offset: offset + time))
                case .completed(let animation, let time):
                    result.events.append(.completed(animation, offset: offset + time))
                    if let end = transitionEnd {
                        pose = end
                        transitionEnd = nil
                    } else if (animation == .land && desired == .jump) ||
                                (animation == desired && [.play, .stretch].contains(animation)) {
                        oneShotDone = true
                    }
                }
            }
            remaining -= chunk
            offset += chunk
            prepare()
        }
        return result
    }
}
