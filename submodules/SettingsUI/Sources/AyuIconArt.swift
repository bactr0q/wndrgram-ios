import Foundation
import UIKit
import Display

// Vector icons of the WndrGram settings: an expressive gradient shape with a
// hand-drawn glyph (categories) or an SF Symbol (rows) on top. Everything is
// drawn from paths at the requested size and cached.

/// Silhouettes, as polar curves around the centre of the tile.
enum AyuIconShape: String {
    case scallop
    case cookie
    case flower
    case clam
    case blob
    case pill

    private func point(_ angle: Double) -> (Double, Double) {
        var r: Double = 1.0
        switch self {
        case .scallop:
            r = 1.0 + 0.05 * cos(12.0 * angle) - 0.009 * cos(24.0 * angle)
        case .cookie:
            r = 1.0 + 0.065 * cos(8.0 * angle) - 0.013 * cos(16.0 * angle)
        case .flower:
            r = 1.0 + 0.16 * cos(4.0 * angle + Double.pi) - 0.03 * cos(8.0 * angle)
        case .clam:
            r = 1.0 + 0.085 * cos(5.0 * angle + Double.pi * 0.5) - 0.012 * cos(10.0 * angle + Double.pi)
        case .blob:
            r = 1.0 + 0.075 * cos(3.0 * angle + 0.6) + 0.04 * cos(2.0 * angle + 1.1)
        case .pill:
            // A capsule, tilted.
            let c = cos(angle)
            let s = sin(angle)
            let x = 0.68 * c + 0.32 * tanh(2.6 * c) / tanh(2.6)
            let y = 0.68 * s
            let tilt = -0.5
            return (x * cos(tilt) - y * sin(tilt), x * sin(tilt) + y * cos(tilt))
        }
        return (r * cos(angle), r * sin(angle))
    }

    /// The closed outline, scaled to fit `rect`.
    func path(in rect: CGRect) -> UIBezierPath {
        let count = 240
        var points: [(Double, Double)] = []
        points.reserveCapacity(count)
        var extent: Double = 0.0
        for index in 0 ..< count {
            let value = self.point(Double(index) / Double(count) * 2.0 * Double.pi)
            extent = max(extent, max(abs(value.0), abs(value.1)))
            points.append(value)
        }
        let path = UIBezierPath()
        let scaleX = Double(rect.width) * 0.5 / extent
        let scaleY = Double(rect.height) * 0.5 / extent
        for (index, value) in points.enumerated() {
            let target = CGPoint(x: Double(rect.midX) + value.0 * scaleX, y: Double(rect.midY) + value.1 * scaleY)
            if index == 0 {
                path.move(to: target)
            } else {
                path.addLine(to: target)
            }
        }
        path.close()
        return path
    }
}

/// Two-tone gradients. `ink` is the glyph colour on top of the gradient.
enum AyuIconTint: String {
    case blue
    case lilac
    case green
    case yellow
    case coral
    case deep

    var colors: (UInt32, UInt32) {
        switch self {
        case .blue:
            return (0x6C9BFF, 0xA9B8FF)
        case .lilac:
            return (0xA970FF, 0xE3CFFF)
        case .green:
            return (0x81D684, 0x6FD3E8)
        case .yellow:
            return (0xFFCC00, 0xFFF3A0)
        case .coral:
            return (0xFF6F5E, 0xFF8FBF)
        case .deep:
            return (0x00539F, 0x2E8BE0)
        }
    }

    var ink: UInt32 {
        switch self {
        case .blue:
            return 0xFFFFFF
        case .lilac:
            return 0xFFFFFF
        case .green:
            return 0x0A4436
        case .yellow:
            return 0x5C4300
        case .coral:
            return 0xFFFFFF
        case .deep:
            return 0xFFFFFF
        }
    }

    var main: UIColor {
        return UIColor(rgb: self == .deep ? self.colors.1 : self.colors.0)
    }

    /// The closest tint for an iOS-style row colour.
    static func closest(to rgb: UInt32) -> AyuIconTint {
        switch rgb {
        case 0xAF52DE:
            return .lilac
        case 0x34C759, 0x30B0C7:
            return .green
        case 0xFF9500, 0xFFD60A:
            return .yellow
        case 0xFF3B30, 0xFF2D55:
            return .coral
        case 0x5856D6, 0x8E8E93:
            return .deep
        default:
            return .blue
        }
    }
}

/// Hand-drawn glyphs on a 24 x 24 grid. Layers are separated by "|": `s` strokes
/// (2 pt unless a width follows), `f` fills, `c` / `k` cut a fill / a stroke out of the
/// layers below. Absolute M L H V C Z, `O cx cy r` (circle), `R x y w h r` (rounded rectangle).
enum AyuIconGlyph: String {
    case mark
    case ghost
    case restore
    case glass
    case palette
    case sliders
    case shield
    case gift
    case box
    case chats
    case card
    case mask
    case people
    case sweep
    case braces
    case grid
    case star
    case camera
    case message
    case hide
    case sticker

    var layers: String {
        switch self {
        case .mark:
            return "s2.9 M 4 7 L 8.1 17 L 12 8.6 L 15.9 17 L 20 7"
        case .ghost:
            return "f M 4.5 20.2 V 11.4 C 4.5 7 7.8 3.4 12 3.4 C 16.2 3.4 19.5 7 19.5 11.4 V 20.2 C 19.5 21 18.6 21.3 18.1 20.8 L 16.8 19.5 C 16.4 19.1 15.9 19.1 15.5 19.5 L 14.6 20.4 C 14.2 20.8 13.7 20.8 13.3 20.4 L 12.6 19.7 C 12.2 19.3 11.8 19.3 11.4 19.7 L 10.7 20.4 C 10.3 20.8 9.8 20.8 9.4 20.4 L 8.5 19.5 C 8.1 19.1 7.6 19.1 7.2 19.5 L 5.9 20.8 C 5.4 21.3 4.5 21 4.5 20.2 Z|c O 9.3 10.6 1.55|c O 14.7 10.6 1.55"
        case .restore:
            return "f M 12 3.2 C 17.4 3.2 21.4 6.8 21.4 11.4 C 21.4 16 17.4 19.6 12 19.6 C 10.9 19.6 9.9 19.5 8.9 19.1 C 7.7 20.2 6.2 20.8 4.4 21 C 3.8 21.1 3.5 20.4 3.9 20 C 4.7 19.1 5.2 18.1 5.3 17.1 C 3.6 15.6 2.6 13.6 2.6 11.4 C 2.6 6.8 6.6 3.2 12 3.2 Z|k1.8 M 8.2 9.2 H 13.2 C 15 9.2 16.2 10.3 16.2 11.9 C 16.2 13.5 15 14.6 13.2 14.6 H 10.4|k1.8 M 10.4 6.8 L 8 9.2 L 10.4 11.6"
        case .glass:
            return "f M 12 2.9 C 12.5 2.9 13 3.2 13.3 3.6 C 15.8 6.7 18.9 10.6 18.9 14.2 C 18.9 18.2 15.8 21.2 12 21.2 C 8.2 21.2 5.1 18.2 5.1 14.2 C 5.1 10.6 8.2 6.7 10.7 3.6 C 11 3.2 11.5 2.9 12 2.9 Z|k M 8.5 14.6 C 8.6 16.4 9.9 17.7 11.6 17.8"
        case .palette:
            return "f M 12 2.9 C 17.2 2.9 21.3 6.6 21.3 11.2 C 21.3 14.4 18.9 16 16.3 16 H 14.9 C 13.7 16 13 16.9 13.5 18 C 14.1 19.4 13.6 21.1 12 21.1 C 6.8 21.1 2.7 17 2.7 12 C 2.7 7 6.8 2.9 12 2.9 Z|c O 7.3 12.2 1.35|c O 9.6 7.9 1.35|c O 14.4 7.3 1.35|c O 17.6 10.9 1.35"
        case .sliders:
            return "s2.4 M 3.6 8 H 20.4|s2.4 M 3.6 16 H 20.4|c O 15.2 8 4.6|c O 8.8 16 4.6|f O 15.2 8 3.1|f O 8.8 16 3.1"
        case .shield:
            return "f M 12 2.8 C 12.4 2.8 12.7 2.9 13 3.1 C 14.8 4.3 16.8 5 18.9 5.2 C 19.7 5.3 20.2 5.9 20.2 6.6 V 11.4 C 20.2 16 17.2 19.3 12.7 21.1 C 12.2 21.3 11.8 21.3 11.3 21.1 C 6.8 19.3 3.8 16 3.8 11.4 V 6.6 C 3.8 5.9 4.3 5.3 5.1 5.2 C 7.2 5 9.2 4.3 11 3.1 C 11.3 2.9 11.6 2.8 12 2.8 Z|c O 12 10.3 2.1|k M 12 11 V 14.8"
        case .gift:
            return "s M 12 7.2 C 10.4 3.2 6.4 2.9 6.4 5.4 C 6.4 7 8.6 7.2 12 7.2 C 15.4 7.2 17.6 7 17.6 5.4 C 17.6 2.9 13.6 3.2 12 7.2 Z|f R 2.9 7 18.2 5 1.7|f R 4.4 10.6 15.2 10.4 2.6|k1.6 M 12 8.4 V 21.4|k1.4 M 2.4 12.2 H 21.6"
        case .box:
            return "f R 2.9 3.8 18.2 5.4 1.9|f M 4.3 10.7 H 19.7 V 17.4 C 19.7 19.2 18.5 20.4 16.7 20.4 H 7.3 C 5.5 20.4 4.3 19.2 4.3 17.4 Z|k M 9.7 13.8 H 14.3"
        case .chats:
            return "f R 2.8 4 18.4 6.9 3|f R 2.8 13.1 18.4 6.9 3|c O 6.5 7.45 1.45|c O 6.5 16.55 1.45|k1.6 M 10.4 7.45 H 17.4|k1.6 M 10.4 16.55 H 15"
        case .card:
            return "f R 2.4 4.4 19.2 15.2 3.6|c O 8.3 10 2.1|k2 M 5.9 15.6 C 6.4 14.2 7.2 13.9 8.3 13.9 C 9.4 13.9 10.2 14.2 10.7 15.6|k1.7 M 14 10 H 18|k1.7 M 14 14 H 16.8"
        case .mask:
            return "f M 3 6.6 C 3 5.4 4.2 4.8 5.3 5.2 C 9.6 6.7 14.4 6.7 18.7 5.2 C 19.8 4.8 21 5.4 21 6.6 V 10.6 C 21 16 17.4 20.2 12 20.2 C 6.6 20.2 3 16 3 10.6 Z|k1.9 M 7 11.4 C 7.6 10.3 9.2 10.3 9.8 11.4|k1.9 M 14.2 11.4 C 14.8 10.3 16.4 10.3 17 11.4|k1.9 M 8.8 14.9 C 10.6 16.7 13.4 16.7 15.2 14.9"
        case .people:
            return "f O 16.2 8.8 3.1|f M 12.8 19 C 11.8 19 12.6 13.4 16.2 13.4 C 19.4 13.4 21.9 15.5 21.9 17.6 C 21.9 18.5 21.2 19 20.3 19 Z|c O 8.6 8 5|c M 0.6 21 V 18 C 0.6 14.5 4 11.2 8.6 11.2 C 13.2 11.2 16.6 14.5 16.6 18 V 21 Z|f O 8.6 8 3.7|f M 2 18 C 2 15.2 4.9 12.9 8.6 12.9 C 12.3 12.9 15.2 15.2 15.2 18 C 15.2 19 14.5 19.5 13.5 19.5 H 3.7 C 2.7 19.5 2 19 2 18 Z"
        case .sweep:
            return "f M 10.2 4.8 C 10.4 4 11.4 4 11.6 4.8 C 12.4 8.8 13.9 10.3 17.9 11.1 C 18.7 11.3 18.7 12.3 17.9 12.5 C 13.9 13.3 12.4 14.8 11.6 18.8 C 11.4 19.6 10.4 19.6 10.2 18.8 C 9.4 14.8 7.9 13.3 3.9 12.5 C 3.1 12.3 3.1 11.3 3.9 11.1 C 7.9 10.3 9.4 8.8 10.2 4.8 Z|f M 18.3 2.9 C 18.4 2.4 19.1 2.4 19.2 2.9 C 19.5 4.4 20 4.9 21.5 5.2 C 22 5.3 22 6 21.5 6.1 C 20 6.4 19.5 6.9 19.2 8.4 C 19.1 8.9 18.4 8.9 18.3 8.4 C 18 6.9 17.5 6.4 16 6.1 C 15.5 6 15.5 5.3 16 5.2 C 17.5 4.9 18 4.4 18.3 2.9 Z|f O 18.4 18.8 1.6"
        case .braces:
            return "s M 8.6 4.4 C 6.6 4.4 5.8 5.4 5.8 7 V 9.4 C 5.8 10.9 5 11.8 3.6 12 C 5 12.2 5.8 13.1 5.8 14.6 V 17 C 5.8 18.6 6.6 19.6 8.6 19.6|s M 15.4 4.4 C 17.4 4.4 18.2 5.4 18.2 7 V 9.4 C 18.2 10.9 19 11.8 20.4 12 C 19 12.2 18.2 13.1 18.2 14.6 V 17 C 18.2 18.6 17.4 19.6 15.4 19.6|f O 12 9.2 1.5|f O 12 14.8 1.5"
        case .grid:
            return "f R 3.6 3.6 7.4 7.4 2.5|f R 13 3.6 7.4 7.4 3.7|f R 3.6 13 7.4 7.4 3.7|f R 13 13 7.4 7.4 2.5"
        case .star:
            return "f M 12 2.9 C 12.6 2.9 13.1 3.2 13.4 3.8 L 15.2 7.6 C 15.4 8 15.7 8.3 16.2 8.3 L 20.3 8.9 C 21.6 9.1 22.1 10.6 21.2 11.5 L 18.2 14.5 C 17.9 14.8 17.8 15.2 17.8 15.6 L 18.5 19.8 C 18.7 21.1 17.4 22 16.3 21.4 L 12.6 19.4 C 12.2 19.2 11.8 19.2 11.4 19.4 L 7.7 21.4 C 6.6 22 5.3 21.1 5.5 19.8 L 6.2 15.6 C 6.2 15.2 6.1 14.8 5.8 14.5 L 2.8 11.5 C 1.9 10.6 2.4 9.1 3.7 8.9 L 7.8 8.3 C 8.3 8.3 8.6 8 8.8 7.6 L 10.6 3.8 C 10.9 3.2 11.4 2.9 12 2.9 Z"
        case .camera:
            return "f R 2 6 13.4 12 3.4|f M 16.7 10.6 L 20.4 8.1 C 21.2 7.6 22.2 8.1 22.2 9.1 V 14.9 C 22.2 15.9 21.2 16.4 20.4 15.9 L 16.7 13.4 Z|k5 M 4.2 3.6 L 18.6 20.4|s M 4.2 3.6 L 18.6 20.4"
        case .message:
            return "f M 6 3.6 H 18 C 20 3.6 21.4 5 21.4 7 V 14.2 C 21.4 16.2 20 17.6 18 17.6 H 12.6 L 8.4 21 C 7.7 21.5 6.8 21 6.8 20.2 V 17.6 H 6 C 4 17.6 2.6 16.2 2.6 14.2 V 7 C 2.6 5 4 3.6 6 3.6 Z|k1.8 M 7 8.6 H 17|k1.8 M 7 12.6 H 13"
        case .hide:
            return "f M 12 5 C 17 5 20.6 8.2 22 11 C 22.4 11.6 22.4 12.4 22 13 C 20.6 15.8 17 19 12 19 C 7 19 3.4 15.8 2 13 C 1.6 12.4 1.6 11.6 2 11 C 3.4 8.2 7 5 12 5 Z|c O 12 12 3.9|f O 12 12 2.1|k5 M 4.4 3.8 L 19.6 20.2|s M 4.4 3.8 L 19.6 20.2"
        case .sticker:
            return "f M 7.2 2.8 H 16.8 C 19.4 2.8 21.2 4.6 21.2 7.2 V 12.6 C 20.6 12.9 19.8 13 18.6 13 C 15 13 13 15 13 18.6 C 13 19.8 12.9 20.6 12.6 21.2 H 7.2 C 4.6 21.2 2.8 19.4 2.8 16.8 V 7.2 C 2.8 4.6 4.6 2.8 7.2 2.8 Z|f M 20.4 14.6 C 20.1 16.8 16.8 20.1 14.6 20.4 C 14.8 19.9 14.8 19.2 14.8 18.6 C 14.8 16 16 14.8 18.6 14.8 C 19.2 14.8 19.9 14.8 20.4 14.6 Z|c O 8.4 8.6 1.3|c O 14.6 8.6 1.3|k1.8 M 8 12.4 C 8.8 13.6 10 14.2 11.6 14"
        }
    }
}

enum AyuIconArt {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 400
        return cache
    }()

    // MARK: - Tiles

    /// The gradient silhouette alone.
    static func shapeImage(_ shape: AyuIconShape, tint: AyuIconTint, side: CGFloat) -> UIImage {
        return self.cached("shape-\(shape.rawValue)-\(tint.rawValue)", side: side, make: {
            return self.render(side: side, draw: { context, rect in
                self.drawTile(shape, tint: tint, rect: rect, context: context)
            })
        })
    }

    /// A category tile: silhouette and hand-drawn glyph.
    static func tile(_ shape: AyuIconShape, tint: AyuIconTint, glyph: AyuIconGlyph, side: CGFloat) -> UIImage {
        return self.cached("tile-\(shape.rawValue)-\(tint.rawValue)-\(glyph.rawValue)", side: side, make: {
            let glyphSide = floor(side * 0.57)
            let glyphImage = self.glyphImage(glyph, rgb: tint.ink, side: glyphSide)
            return self.render(side: side, draw: { context, rect in
                self.drawTile(shape, tint: tint, rect: rect, context: context)
                glyphImage.draw(in: CGRect(x: (side - glyphSide) * 0.5, y: (side - glyphSide) * 0.5, width: glyphSide, height: glyphSide))
            })
        })
    }

    /// A row tile: silhouette and SF Symbol, or `fallback` when this iOS has no such symbol.
    static func tile(_ shape: AyuIconShape, tint: AyuIconTint, symbol: String, fallback: AyuIconGlyph, side: CGFloat) -> UIImage {
        return self.cached("symbol-\(shape.rawValue)-\(tint.rawValue)-\(symbol)-\(fallback.rawValue)", side: side, make: {
            let configuration = UIImage.SymbolConfiguration(pointSize: side * 0.42, weight: .semibold)
            guard let image = UIImage(systemName: symbol, withConfiguration: configuration)?.withTintColor(UIColor(rgb: tint.ink), renderingMode: .alwaysOriginal) else {
                return self.tile(shape, tint: tint, glyph: fallback, side: side)
            }
            let limit = side * 0.56
            let fit = min(1.0, min(limit / max(1.0, image.size.width), limit / max(1.0, image.size.height)))
            let size = CGSize(width: image.size.width * fit, height: image.size.height * fit)
            return self.render(side: side, draw: { context, rect in
                self.drawTile(shape, tint: tint, rect: rect, context: context)
                image.draw(in: CGRect(x: (side - size.width) * 0.5, y: (side - size.height) * 0.5, width: size.width, height: size.height))
            })
        })
    }

    /// The tile of a settings row. The silhouette depends only on the row's title, so it never changes between launches.
    static func rowTile(title: String, symbol: String?, color: UInt32, fallback: AyuIconGlyph, side: CGFloat) -> UIImage {
        let shapes: [AyuIconShape] = [.scallop, .cookie, .flower, .clam, .blob, .pill]
        var hash: UInt32 = 5381
        for byte in title.utf8 {
            hash = (hash &* 33) ^ UInt32(byte)
        }
        let shape = shapes[Int(hash % UInt32(shapes.count))]
        let tint = AyuIconTint.closest(to: color)
        if let symbol {
            return self.tile(shape, tint: tint, symbol: symbol, fallback: fallback, side: side)
        } else {
            return self.tile(shape, tint: tint, glyph: fallback, side: side)
        }
    }

    static func glyphImage(_ glyph: AyuIconGlyph, rgb: UInt32, side: CGFloat) -> UIImage {
        return self.cached("glyph-\(glyph.rawValue)-\(rgb)", side: side, make: {
            return self.render(side: side, draw: { context, _ in
                let color = UIColor(rgb: rgb)
                context.scaleBy(x: side / 24.0, y: side / 24.0)
                context.setLineCap(.round)
                context.setLineJoin(.round)
                context.setFillColor(color.cgColor)
                context.setStrokeColor(color.cgColor)
                for layer in glyph.layers.components(separatedBy: "|") {
                    self.drawLayer(layer, context: context)
                }
            })
        })
    }

    // MARK: - Drawing

    private static func cached(_ name: String, side: CGFloat, make: () -> UIImage) -> UIImage {
        let key = "\(name)@\(side)x\(UIScreenScale)" as NSString
        if let image = self.cache.object(forKey: key) {
            return image
        }
        let image = make()
        self.cache.setObject(image, forKey: key)
        return image
    }

    private static func render(side: CGFloat, draw: (CGContext, CGRect) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreenScale
        format.opaque = false
        let size = CGSize(width: side, height: side)
        return UIGraphicsImageRenderer(size: size, format: format).image(actions: { rendererContext in
            draw(rendererContext.cgContext, CGRect(origin: CGPoint(), size: size))
        }).withRenderingMode(.alwaysOriginal)
    }

    private static func drawTile(_ shape: AyuIconShape, tint: AyuIconTint, rect: CGRect, context: CGContext) {
        let colors = [UIColor(rgb: tint.colors.0).cgColor, UIColor(rgb: tint.colors.1).cgColor] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) else {
            return
        }
        context.saveGState()
        context.addPath(shape.path(in: rect).cgPath)
        context.clip()
        context.drawLinearGradient(gradient, start: CGPoint(x: rect.minX + rect.width * 0.1, y: rect.minY), end: CGPoint(x: rect.maxX - rect.width * 0.1, y: rect.maxY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }

    private static func drawLayer(_ layer: String, context: CGContext) {
        var tokens = layer.components(separatedBy: " ")
        let mode = tokens.removeFirst()
        let width = Double(mode.dropFirst()) ?? 2.0
        context.saveGState()
        context.setLineWidth(CGFloat(width))
        context.addPath(self.parse(tokens))
        if mode.hasPrefix("f") {
            context.fillPath()
        } else if mode.hasPrefix("c") {
            context.setBlendMode(.clear)
            context.fillPath()
        } else {
            if mode.hasPrefix("k") {
                context.setBlendMode(.clear)
            }
            context.strokePath()
        }
        context.restoreGState()
    }

    private static func parse(_ tokens: [String]) -> CGPath {
        let path = CGMutablePath()
        var position = 0
        var command = ""

        func next() -> CGFloat {
            guard position < tokens.count else {
                return 0.0
            }
            let value = Double(tokens[position]) ?? 0.0
            position += 1
            return CGFloat(value)
        }
        func nextPoint() -> CGPoint {
            let x = next()
            let y = next()
            return CGPoint(x: x, y: y)
        }

        while position < tokens.count {
            if Double(tokens[position]) == nil {
                command = tokens[position]
                position += 1
            }
            switch command {
            case "M":
                path.move(to: nextPoint())
            case "L":
                path.addLine(to: nextPoint())
            case "H":
                path.addLine(to: CGPoint(x: next(), y: path.currentPoint.y))
            case "V":
                path.addLine(to: CGPoint(x: path.currentPoint.x, y: next()))
            case "C":
                let control1 = nextPoint()
                let control2 = nextPoint()
                path.addCurve(to: nextPoint(), control1: control1, control2: control2)
            case "O":
                let center = nextPoint()
                let radius = next()
                path.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2.0, height: radius * 2.0))
            case "R":
                let origin = nextPoint()
                let width = next()
                let height = next()
                let radius = min(next(), min(width, height) * 0.5)
                path.addRoundedRect(in: CGRect(x: origin.x, y: origin.y, width: width, height: height), cornerWidth: radius, cornerHeight: radius)
            case "Z":
                path.closeSubpath()
            default:
                position += 1
            }
        }
        return path
    }
}

// MARK: - Categories

/// A card of the settings hub: one or more groups of `AyuMenuController`.
struct AyuHubCategory {
    let title: String
    let subtitle: String
    let groups: [String]
    let shape: AyuIconShape
    let tint: AyuIconTint
    let glyph: AyuIconGlyph

    static let known: [AyuHubCategory] = [
        AyuHubCategory(title: "Призрак", subtitle: "Прочтения и онлайн", groups: ["Режим призрака"], shape: .cookie, tint: .lilac, glyph: .ghost),
        AyuHubCategory(title: "Удалённые", subtitle: "Сохранение и вид", groups: ["Удалённые и изменённые", "Вид удалённых"], shape: .flower, tint: .coral, glyph: .restore),
        AyuHubCategory(title: "Стекло", subtitle: "Панели, анимации, цвет", groups: ["Дизайн"], shape: .blob, tint: .blue, glyph: .glass),
        AyuHubCategory(title: "Внешний вид", subtitle: "Палитра, темы, пузыри", groups: ["Внешний вид"], shape: .scallop, tint: .yellow, glyph: .palette),
        AyuHubCategory(title: "Список чатов", subtitle: "Шапка, вкладки, снег", groups: ["Список чатов и вкладки"], shape: .clam, tint: .green, glyph: .chats),
        AyuHubCategory(title: "Поведение", subtitle: "Меню, подтверждения", groups: ["Поведение"], shape: .pill, tint: .blue, glyph: .sliders),
        AyuHubCategory(title: "Приватность", subtitle: "Стример, уведомления", groups: ["Приватность"], shape: .scallop, tint: .deep, glyph: .shield),
        AyuHubCategory(title: "Сообщения", subtitle: "Меню, ответы, реакции", groups: ["Чаты и сообщения"], shape: .flower, tint: .green, glyph: .message),
        AyuHubCategory(title: "Медиа и сеть", subtitle: "Стикеры, голос, загрузка", groups: ["Стикеры, медиа и сеть"], shape: .cookie, tint: .coral, glyph: .sticker),
        AyuHubCategory(title: "Фильтры", subtitle: "Скрытие сообщений", groups: ["Скрытие сообщений"], shape: .blob, tint: .lilac, glyph: .hide),
        AyuHubCategory(title: "Чистота", subtitle: "Убрать лишнее из чатов", groups: ["Лишнее в чатах"], shape: .flower, tint: .yellow, glyph: .sweep),
        AyuHubCategory(title: "Профили", subtitle: "ID, даты, дата-центр", groups: ["Профили"], shape: .blob, tint: .green, glyph: .card),
        AyuHubCategory(title: "Свой образ", subtitle: "Локальный вид профиля", groups: ["Локальный вид профиля"], shape: .cookie, tint: .lilac, glyph: .mask),
        AyuHubCategory(title: "Подарки", subtitle: "Скинченджер", groups: ["Скинченджер подарков"], shape: .clam, tint: .coral, glyph: .gift),
        AyuHubCategory(title: "Аккаунты", subtitle: "Лимит и переключение", groups: ["Аккаунты"], shape: .pill, tint: .blue, glyph: .people),
        AyuHubCategory(title: "Архив", subtitle: "Просмотр, размер, замок", groups: ["Хранилище"], shape: .cookie, tint: .deep, glyph: .box),
        AyuHubCategory(title: "Конфигурация", subtitle: "Экспорт, импорт, сброс", groups: ["Конфигурация"], shape: .scallop, tint: .lilac, glyph: .braces)
    ]

    /// Every group that exists, in card order; groups nobody described get a card of their own, before the last card.
    static func make(groupTitles: [String], rowTitles: (String) -> [String]) -> [AyuHubCategory] {
        var result: [AyuHubCategory] = []
        for category in self.known {
            let groups = category.groups.filter { groupTitles.contains($0) }
            if !groups.isEmpty {
                result.append(AyuHubCategory(title: category.title, subtitle: category.subtitle, groups: groups, shape: category.shape, tint: category.tint, glyph: category.glyph))
            }
        }
        let described = Set(self.known.flatMap { $0.groups })
        let tints: [AyuIconTint] = [.green, .blue, .coral, .lilac, .yellow]
        let shapes: [AyuIconShape] = [.flower, .clam, .blob, .scallop, .pill]
        var seen = Set<String>()
        var index = 0
        for title in groupTitles {
            if described.contains(title) || seen.contains(title) {
                continue
            }
            seen.insert(title)
            let subtitle = rowTitles(title).prefix(2).joined(separator: ", ")
            let category = AyuHubCategory(title: title, subtitle: subtitle, groups: [title], shape: shapes[index % shapes.count], tint: tints[index % tints.count], glyph: .grid)
            result.insert(category, at: max(0, result.count - 1))
            index += 1
        }
        return result
    }

    static func forGroup(_ title: String) -> AyuHubCategory? {
        return self.known.first(where: { $0.groups.contains(title) })
    }
}
