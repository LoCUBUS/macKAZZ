import Foundation

public struct AssetPackSprites {
    private struct Manifest: Decodable {
        let size: [Int]
        let pivot: [Int]
        let cats: [String]
        let directions: [String]
        let clips: [String: Clip]
    }

    private struct Clip: Decodable {
        let ms: [Double]
        let loop: Bool
        let dx: Double
    }

    private let frames: [CatKind: [CatAnimation: [[CatSpriteFrame]]]]
    public let definitions: [CatAnimation: CatAnimationDefinition]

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
              manifest.cats == ["Carlos", "Floki"],
              manifest.directions == ["R", "L"] else {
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
            definitions[animation] = CatAnimationDefinition(
                frameDurations: clip.ms.map { $0 / 1000 },
                loops: clip.loop,
                horizontalStep: CGFloat(clip.dx)
            )
        }

        var result: [CatKind: [CatAnimation: [[CatSpriteFrame]]]] = [:]
        for kind in [CatKind.carlos, .floki] {
            let character = kind == .carlos ? "Carlos" : "Floki"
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
