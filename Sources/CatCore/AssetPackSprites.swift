import AppKit

public struct AssetPackSprites {
    private struct Manifest: Decodable {
        let size: [Int]
        let pivot: [Int]
        let cats: [String]
        let directions: [String]
        let clips: [String: Clip]
        let toy: Toy
        let contactsRight: [String: [[Int?]]]
    }

    private struct Clip: Decodable {
        let ms: [Double]
        let loop: Bool
        let dx: Double
        let event: Event?
    }

    private struct Event: Decodable {
        let frame: Int
        let name: String
        let ballCenterRight: [Int]
        let ballCenterLeft: [Int]
    }

    private struct Toy: Decodable {
        let size: [Int]
        let pivot: [Int]
        let count: Int
    }

    private let frames: [CatKind: [CatAnimation: [[CatSpriteFrame]]]]
    public let definitions: [CatAnimation: CatAnimationDefinition]
    public let toyFrames: [CGImage]
    public let playEvent: CatAnimationEventDefinition
    public let contactsRight: [CatAnimation: [[Int?]]]

    private static let cached: Result<AssetPackSprites, Error> = Result {
        try AssetPackSprites(loadFromBundle: ())
    }

    public init() throws {
        switch Self.cached {
        case .success(let sprites):
            self = sprites
        case .failure(let error):
            throw error
        }
    }

    private init(loadFromBundle: Void) throws {
        guard let manifestURL = Bundle.module.url(forResource: "manifest", withExtension: "json",
                                                   subdirectory: "KAZZ") else {
            throw CatSpriteError.invalidManifest
        }
        let data = try Data(contentsOf: manifestURL)
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard manifest.size == [CatArtDirection.frameWidth, CatArtDirection.frameHeight],
              manifest.pivot == [CatArtDirection.anchorX, CatArtDirection.anchorY],
              manifest.cats == CatKind.allCases.map(\.rawValue),
              manifest.directions == ["R", "L"],
              manifest.toy.size == [48, 48], manifest.toy.pivot == [24, 44],
              manifest.toy.count == 4 else {
            throw CatSpriteError.invalidManifest
        }

        var definitions: [CatAnimation: CatAnimationDefinition] = [:]
        for animation in CatAnimation.allCases {
            guard let clip = manifest.clips[animation.rawValue],
                  !clip.ms.isEmpty,
                  clip.ms.allSatisfy({ $0.isFinite && $0 > 0 }),
                  clip.dx.isFinite else {
                throw CatSpriteError.invalidManifest
            }
            var event: CatAnimationEventDefinition?
            if let source = clip.event {
                guard clip.ms.indices.contains(source.frame), !source.name.isEmpty,
                      source.ballCenterRight.count == 2, source.ballCenterLeft.count == 2 else {
                    throw CatSpriteError.invalidManifest
                }
                event = CatAnimationEventDefinition(
                    frame: source.frame, name: source.name,
                    ballCenterRight: CGPoint(x: source.ballCenterRight[0], y: source.ballCenterRight[1]),
                    ballCenterLeft: CGPoint(x: source.ballCenterLeft[0], y: source.ballCenterLeft[1]))
            }
            if animation == .play && event?.name != "hit" { throw CatSpriteError.invalidManifest }
            definitions[animation] = CatAnimationDefinition(
                frameDurations: clip.ms.map { $0 / 1000 },
                loops: clip.loop,
                horizontalStep: CGFloat(clip.dx),
                event: event
            )
        }

        var result: [CatKind: [CatAnimation: [[CatSpriteFrame]]]] = [:]
        guard let playEvent = definitions[.play]?.event else { throw CatSpriteError.invalidManifest }
        var contacts: [CatAnimation: [[Int?]]] = [:]
        for animation in [CatAnimation.walk, .run] {
            guard let values = manifest.contactsRight[animation.rawValue],
                  values.count == definitions[animation]?.frameDurations.count,
                  values.allSatisfy({ $0.count == 4 }) else {
                throw CatSpriteError.invalidManifest
            }
            contacts[animation] = values
        }
        for kind in CatKind.allCases {
            let character = kind.rawValue
            var animations: [CatAnimation: [[CatSpriteFrame]]] = [:]
            for animation in CatAnimation.allCases {
                let count = definitions[animation]!.frameDurations.count
                var directions: [[CatSpriteFrame]] = []
                for direction in manifest.directions {
                    let frames = try (0..<count).map { index in
                        try CatSpriteFrame(
                            name: String(format: "%02d", index),
                            subdirectory: "KAZZ/frames/\(character)/\(direction)/\(animation.rawValue)"
                        )
                    }
                    directions.append(frames)
                }
                animations[animation] = directions
            }
            result[kind] = animations
        }
        self.frames = result
        self.definitions = definitions
        self.playEvent = playEvent
        self.contactsRight = contacts
        self.toyFrames = try (0..<manifest.toy.count).map { index in
            let name = String(format: "%02d", index)
            guard let url = Bundle.module.url(forResource: name, withExtension: "png",
                                               subdirectory: "KAZZ/toy") else {
                throw CatSpriteError.missingFile("toy/\(name)")
            }
            guard let bitmap = NSBitmapImageRep(data: try Data(contentsOf: url)),
                  bitmap.pixelsWide == 48, bitmap.pixelsHigh == 48, bitmap.hasAlpha,
                  let image = bitmap.cgImage else {
                throw CatSpriteError.invalidImage("toy/\(name)")
            }
            return image
        }
    }

    public func frameCount(for animation: CatAnimation) -> Int {
        definitions[animation]!.frameDurations.count
    }

    public func speed(for animation: CatAnimation) -> CGFloat {
        let definition = definitions[animation]!
        return definition.horizontalStep * CGFloat(definition.frameDurations.count) / CGFloat(definition.duration)
    }

    public func frame(kind: CatKind, animation: CatAnimation, index: Int,
                      facingRight: Bool) -> CatSpriteFrame {
        frames[kind]![animation]![facingRight ? 0 : 1][index]
    }
}
