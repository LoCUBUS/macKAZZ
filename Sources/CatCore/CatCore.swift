import Foundation
import CoreGraphics

public enum CatAction: Equatable {
    case idle, walking, sleeping, chasing, playing, dragging
}

public struct CatState {
    public var position: CGPoint
    public var action: CatAction = .idle
    public var facingRight = true
    public var remaining: TimeInterval = 2
    public var frame = 0

    public init(position: CGPoint) {
        self.position = position
    }

    public mutating func applyActivity(_ activity: Int) {
        guard action != .dragging else { return }
        let level = min(5, max(1, activity))
        action = level == 1 ? .idle : .walking
        remaining = level == 1 ? 3 : Double(level + 2)
    }

    public mutating func advance(
        elapsed: TimeInterval,
        activity: Int,
        floor: CGRect,
        mouse: CGPoint,
        other: CGPoint,
        choice: Int,
        ceiling: CGFloat? = nil
    ) {
        guard action != .dragging, elapsed > 0 else { return }
        let level = min(5, max(1, activity))
        remaining -= elapsed
        if remaining <= 0 {
            let roll = abs(choice % 100)
            let sleepLimit = 35 - 5 * level
            let idleLimit = 68 - 7 * level
            if roll < sleepLimit {
                action = .sleeping
                remaining = Double(13 - level)
            } else if roll < idleLimit {
                action = .idle
                remaining = Double(7 - level)
            } else if roll < idleLimit + 15 {
                action = .playing
                remaining = 2.5
            } else if roll < idleLimit + 30 {
                action = .chasing
                remaining = Double(level) + 1
            } else {
                action = .walking
                facingRight = choice.isMultiple(of: 2)
                remaining = Double(level) + 2
            }
        }

        if action == .chasing {
            facingRight = mouse.x >= position.x
        } else if action == .playing {
            facingRight = other.x >= position.x
        }

        let wantsToPlay = action == .playing && abs(other.x - position.x) > 105
        if action == .walking || action == .chasing || wantsToPlay {
            let speed = CGFloat(12 + level * 9)
            let step = speed * elapsed
            if action == .chasing {
                let delta = mouse.x - position.x
                position.x += min(step, abs(delta)) * (delta >= 0 ? 1 : -1)
            } else {
                position.x += (facingRight ? 1 : -1) * step
            }
            if position.x < floor.minX {
                position.x = floor.minX
                facingRight = true
            } else if position.x > floor.maxX {
                position.x = floor.maxX
                facingRight = false
            }
        }
        let targetY = action == .chasing
            ? max(floor.minY, min(ceiling ?? floor.minY, mouse.y))
            : floor.minY
        let verticalStep = CGFloat(12 + level * 9) * elapsed
        let verticalDelta = targetY - position.y
        position.y += min(verticalStep, abs(verticalDelta)) * (verticalDelta >= 0 ? 1 : -1)
        frame += 1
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
