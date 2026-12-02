import Foundation
import UIKit

/// WndrGram: expressive avatar outlines.
public enum AyuAvatarShape: Int32, CaseIterable {
    case standard = 0
    case wavy = 1
    case cookie = 2
    case clover = 3
    case flower = 4
    case octagon = 5
    case hexagon = 6
    case squircle = 7
    case drop = 8
    case blob = 9

    public var title: String {
        switch self {
        case .standard:
            return "Обычная"
        case .wavy:
            return "Волна"
        case .cookie:
            return "Печенька"
        case .clover:
            return "Клевер"
        case .flower:
            return "Цветок"
        case .octagon:
            return "Восьмиугольник"
        case .hexagon:
            return "Шестиугольник"
        case .squircle:
            return "Сквиркл"
        case .drop:
            return "Капля"
        case .blob:
            return "Клякса"
        }
    }

    /// The outline, always inscribed in `rect`.
    public func path(in rect: CGRect) -> CGPath {
        let side = min(rect.width, rect.height)
        switch self {
        case .standard:
            return CGPath(ellipseIn: rect, transform: nil)
        case .drop:
            let path = UIBezierPath()
            let radius = side / 2.0
            let center = CGPoint(x: rect.midX, y: rect.midY)
            path.move(to: CGPoint(x: center.x + radius, y: center.y))
            path.addArc(withCenter: center, radius: radius, startAngle: 0.0, endAngle: CGFloat.pi * 1.5, clockwise: true)
            path.addLine(to: CGPoint(x: center.x + radius * 0.72, y: center.y - radius))
            path.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y - radius * 0.72), controlPoint: CGPoint(x: center.x + radius, y: center.y - radius))
            path.close()
            return path.cgPath
        default:
            return self.polarPath(in: rect, radius: side / 2.0)
        }
    }

    /// Distance to the outline at `angle`, 1 = the inscribed circle's radius.
    private func distance(at angle: CGFloat) -> CGFloat {
        switch self {
        case .standard, .drop:
            return 1.0
        case .wavy:
            return 0.965 + 0.035 * cos(8.0 * angle)
        case .cookie:
            return 0.945 + 0.055 * cos(12.0 * angle)
        case .clover:
            return 0.87 + 0.13 * cos(4.0 * angle)
        case .flower:
            return 0.905 + 0.095 * cos(6.0 * angle)
        case .octagon:
            return AyuAvatarShape.polygonDistance(angle: angle, sides: 8)
        case .hexagon:
            return AyuAvatarShape.polygonDistance(angle: angle, sides: 6)
        case .squircle:
            let x: CGFloat = pow(abs(cos(angle)), 4.0)
            let y: CGFloat = pow(abs(sin(angle)), 4.0)
            return pow(x + y, -0.25)
        case .blob:
            let first: CGFloat = 0.06 * cos(3.0 * angle + 0.6)
            let second: CGFloat = 0.04 * cos(2.0 * angle - 0.9)
            return 0.9 + first + second
        }
    }

    /// A polygon with rounded corners: a high-order norm of the distances to its sides.
    private static func polygonDistance(angle: CGFloat, sides: Int) -> CGFloat {
        let step: CGFloat = CGFloat.pi * 2.0 / CGFloat(sides)
        let power: CGFloat = 26.0
        var sum: CGFloat = 0.0
        for i in 0 ..< sides {
            let projection: CGFloat = cos(angle - (CGFloat(i) + 0.5) * step)
            if projection > 0.0 {
                sum += pow(projection, power)
            }
        }
        return (sides == 6 ? 0.885 : 0.94) * pow(sum, -1.0 / power)
    }

    private func polarPath(in rect: CGRect, radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let count = 180
        for i in 0 ..< count {
            let angle: CGFloat = CGFloat(i) / CGFloat(count) * CGFloat.pi * 2.0
            // Lobes point up, as on the reference shapes.
            let distance: CGFloat = self.distance(at: angle + CGFloat.pi * 0.5) * radius
            let x: CGFloat = max(rect.minX, min(rect.maxX, rect.midX + cos(angle) * distance))
            let y: CGFloat = max(rect.minY, min(rect.maxY, rect.midY + sin(angle) * distance))
            if i == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        path.closeSubpath()
        return path
    }
}

/// Bottom and top colour per pair, the order AvatarNode.gradientColors uses.
let ayuPastelAvatarColors: [[UIColor]] = [
    [UIColor(red: 0.42, green: 0.61, blue: 1.0, alpha: 1.0), UIColor(red: 0.66, green: 0.72, blue: 1.0, alpha: 1.0)],
    [UIColor(red: 0.66, green: 0.44, blue: 1.0, alpha: 1.0), UIColor(red: 0.84, green: 0.70, blue: 1.0, alpha: 1.0)],
    [UIColor(red: 0.30, green: 0.72, blue: 0.48, alpha: 1.0), UIColor(red: 0.44, green: 0.83, blue: 0.91, alpha: 1.0)],
    [UIColor(red: 0.96, green: 0.66, blue: 0.0, alpha: 1.0), UIColor(red: 1.0, green: 0.83, blue: 0.30, alpha: 1.0)],
    [UIColor(red: 1.0, green: 0.44, blue: 0.37, alpha: 1.0), UIColor(red: 1.0, green: 0.56, blue: 0.75, alpha: 1.0)],
    [UIColor(red: 0.0, green: 0.33, blue: 0.62, alpha: 1.0), UIColor(red: 0.16, green: 0.50, blue: 0.82, alpha: 1.0)]
]
