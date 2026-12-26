import Foundation

public enum CatKind: String, CaseIterable {
    case carlos = "Carlos", floki = "Floki", cooky = "Cooky"

    fileprivate var colors: [Character: UInt32] {
        switch self {
        case .carlos:
            return ["O": 0x292d31, "a": 0x858685, "s": 0x4c5052, "h": 0xb4b2ae,
                    "E": 0xc9d48c, "N": 0xc88786, "Y": 0x9b6fb8]
        case .floki:
            return ["O": 0x101018, "a": 0x292a37, "s": 0x20202c, "h": 0x3a3a4c,
                    "E": 0xa6c86a, "N": 0x4a3a44, "Y": 0x9b6fb8]
        case .cooky:
            return ["O": 0x314671, "a": 0x8fa9ce, "s": 0x314671, "h": 0xcbdcf0,
                    "E": 0xffdc59, "N": 0xc88786, "Y": 0x9b6fb8]
        }
    }
}

public enum CatSprite {
    public static let width = 52
    public static let height = 32
    public static let pixelSize = 3

    private struct Placed {
        let rows: [[Character]]
        let top: Int
        let left: Int
    }

    private struct Zones {
        var legTop = 0
        var split = 0
        var tailRows = 0
        var tailColumn = 0
        var bobRow = 0
    }

    private static let placed: [SpritePose: Placed] = {
        var result: [SpritePose: Placed] = [:]
        for pose in SpritePose.allCases {
            let source = (SpriteData.rows[pose] ?? []).map(Array.init)
            let top = height - source.count
            let left = (width - (source.first?.count ?? 0)) / 2
            var rows = Array(repeating: Array(repeating: Character("."), count: width), count: height)
            for (y, line) in source.enumerated() {
                for (x, character) in line.enumerated() {
                    rows[top + y][left + x] = character
                }
            }
            result[pose] = Placed(rows: rows, top: top, left: left)
        }
        return result
    }()

    private static let zones: [SpritePose: Zones] = [
        .walk: Zones(legTop: 20, split: 19, tailRows: 8, tailColumn: 28, bobRow: 14),
        .run: Zones(legTop: 17, split: 24, tailRows: 6, tailColumn: 31, bobRow: 10),
        .pounce: Zones(tailRows: 7, tailColumn: 27),
        .stretch: Zones(tailRows: 8, tailColumn: 28),
        .leap: Zones(tailRows: 5, tailColumn: 35),
        .loaf: Zones(bobRow: 12)
    ]

    private static func pose(for action: CatAction) -> SpritePose {
        switch action {
        case .standing, .walking, .following, .toying: return .walk
        case .running, .chasing: return .run
        case .jumping: return .leap
        case .playing: return .pounce
        case .stretching: return .stretch
        case .resting, .sleeping: return .loaf
        case .idle, .sitting, .grooming, .dragging: return .sit
        }
    }

    // Moves the lower rows sideways in proportion to their distance from the body.
    private static func shearLegs(_ rows: inout [[Character]], top: Int, split: Int, front: Int, hind: Int) {
        let depth = height - top
        for y in top..<height {
            let weight = Double(y - top + 1) / Double(depth)
            var line = Array(repeating: Character("."), count: width)
            for (x, character) in rows[y].enumerated() where character != "." {
                let shift = Int(Double(x < split ? front : hind) * weight)
                let target = x + shift
                if (0..<width).contains(target) && (line[target] == "." || x >= split) {
                    line[target] = character
                }
            }
            rows[y] = line
        }
    }

    private static func swayTail(_ rows: inout [[Character]], top: Int, rowCount: Int, column: Int, amount: Int) {
        for y in top..<(top + rowCount) {
            let weight = Double(top + rowCount - y) / Double(rowCount)
            let shift = Int(Double(amount) * weight)
            var line = rows[y]
            for x in column..<width { line[x] = "." }
            for x in column..<width where rows[y][x] != "." {
                let target = x + shift
                if (0..<width).contains(target) { line[target] = rows[y][x] }
            }
            rows[y] = line
        }
    }

    // Removes one row so the part above sinks down, giving a small bounce or breath.
    private static func squash(_ rows: inout [[Character]], at row: Int) {
        rows.remove(at: row)
        rows.insert(Array(repeating: ".", count: width), at: 0)
    }

    private static func closeEyes(_ rows: inout [[Character]], to replacement: Character) {
        for y in rows.indices {
            for x in rows[y].indices where rows[y][x] == "E" { rows[y][x] = replacement }
        }
    }

    public static func pixels(kind: CatKind, action: CatAction, frame: Int, facingRight: Bool) -> [[UInt32?]] {
        let spritePose = pose(for: action)
        guard let base = placed[spritePose] else { return [] }
        var rows = base.rows
        let zone = zones[spritePose] ?? Zones()
        let cadence = action == .running ? 2 : (action == .chasing ? 3 : 5)
        let phase = (frame / cadence) % 4

        switch spritePose {
        case .walk:
            let strides = [(-1, 1), (0, 0), (2, -2), (0, 0)]
            let stride = action == .standing ? (0, 0) : strides[phase]
            shearLegs(&rows, top: base.top + zone.legTop, split: base.left + zone.split,
                      front: stride.0, hind: stride.1)
            swayTail(&rows, top: base.top, rowCount: zone.tailRows, column: base.left + zone.tailColumn,
                     amount: action == .standing ? 0 : [0, 1, 0, -1][phase] * 2)
            if action != .standing && !phase.isMultiple(of: 2) {
                squash(&rows, at: base.top + zone.bobRow)
            }
        case .run:
            let gather = [0, 2, 4, 2][phase]
            shearLegs(&rows, top: base.top + zone.legTop, split: base.left + zone.split,
                      front: gather, hind: -gather)
            swayTail(&rows, top: base.top, rowCount: zone.tailRows, column: base.left + zone.tailColumn,
                     amount: [0, 2, 0, -2][phase])
            if !phase.isMultiple(of: 2) { squash(&rows, at: base.top + zone.bobRow) }
        case .leap, .pounce, .stretch:
            swayTail(&rows, top: base.top, rowCount: zone.tailRows, column: base.left + zone.tailColumn,
                     amount: [0, 1, 2, 1][(frame / 4) % 4])
        case .loaf:
            if action == .sleeping {
                closeEyes(&rows, to: "s")
                if (frame / 20) % 2 == 1 { squash(&rows, at: base.top + zone.bobRow) }
            } else if frame % 90 < 4 {
                closeEyes(&rows, to: "a")
            }
        case .sit:
            if action == .grooming {
                let paw = ["OhhO", "OaaO", "OaaO", "OOOO"]
                let top = base.top + ((frame / 10).isMultiple(of: 2) ? 8 : 10)
                for (offset, line) in paw.enumerated() {
                    for (x, character) in line.enumerated() { rows[top + offset][base.left + 1 + x] = character }
                }
            } else if frame % 90 < 4 {
                closeEyes(&rows, to: "a")
            }
        }

        let colors = kind.colors
        var output = Array(repeating: Array<UInt32?>(repeating: nil, count: width), count: height)
        for y in 0..<height {
            for x in 0..<width {
                output[y][spriteColumn(x, width: width, facingRight: facingRight)] = colors[rows[y][x]]
            }
        }
        return output
    }
}
