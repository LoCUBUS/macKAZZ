import AppKit

public enum WalkCycle {
    public static let groundInset = CGFloat(CatArtDirection.frameHeight - 1 - CatArtDirection.anchorY)
    public static let speed: CGFloat = 64 / 0.8
    public static let runSpeed: CGFloat = 160 / 0.48
}

public enum CatSpriteError: LocalizedError {
    case missingFile(String)
    case invalidImage(String)
    case invalidManifest

    public var errorDescription: String? {
        switch self {
        case .missingFile(let name): return "Katzengrafik fehlt: \(name)."
        case .invalidImage(let name): return "Katzengrafik ist ungültig: \(name)."
        case .invalidManifest: return "Das KAZZ-Manifest ist ungültig oder unvollständig."
        }
    }
}

public struct CatSpriteFrame {
    public let image: CGImage
    private let alpha: [UInt8]

    init(name: String, subdirectory: String) throws {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: subdirectory) else {
            throw CatSpriteError.missingFile(name)
        }

        let data = try Data(contentsOf: url)
        guard let bitmap = NSBitmapImageRep(data: data),
              bitmap.pixelsWide == CatArtDirection.frameWidth,
              bitmap.pixelsHigh == CatArtDirection.frameHeight,
              bitmap.hasAlpha,
              bitmap.samplesPerPixel == 4,
              bitmap.bitsPerPixel == 32,
              let pixels = bitmap.bitmapData,
              let image = bitmap.cgImage else {
            throw CatSpriteError.invalidImage(name)
        }
        let alphaOffset = bitmap.bitmapFormat.contains(.alphaFirst) ? 0 : 3
        var alpha = [UInt8](repeating: 0, count: bitmap.pixelsWide * bitmap.pixelsHigh)
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                alpha[y * bitmap.pixelsWide + x] =
                    pixels[y * bitmap.bytesPerRow + x * 4 + alphaOffset]
            }
        }
        self.image = image
        self.alpha = alpha
    }

    public func isVisible(x: Int, y: Int) -> Bool {
        guard (0..<CatArtDirection.frameWidth).contains(x),
              (0..<CatArtDirection.frameHeight).contains(y) else { return false }
        return alpha[y * CatArtDirection.frameWidth + x] != 0
    }

    public func isVisible(at point: CGPoint) -> Bool {
        let column = Int(floor(point.x))
        let y = CatArtDirection.frameHeight - 1 - Int(floor(point.y))
        return isVisible(x: column, y: y)
    }

    public func draw(in context: CGContext) {
        context.saveGState()
        context.interpolationQuality = .none
        context.setShouldAntialias(false)
        context.draw(image, in: CGRect(x: 0, y: 0, width: CatArtDirection.frameWidth,
                                       height: CatArtDirection.frameHeight))
        context.restoreGState()
    }
}
