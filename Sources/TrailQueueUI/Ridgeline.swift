import SwiftUI

enum Ink {
    static let canvas = Color(red: 0.018, green: 0.063, blue: 0.11)
    static let card = Color(red: 0.052, green: 0.135, blue: 0.19)
    static let accent = Color(red: 0.30, green: 0.95, blue: 0.79)
    static let muted = Color(red: 0.68, green: 0.78, blue: 0.84)
    static let amber = Color(red: 1, green: 0.78, blue: 0.41)
    static let rule = Color.white.opacity(0.12)
}

/// A decorative trail map, drawn entirely in SwiftUI.
struct Ridgeline: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 390, y: size.height / 180)
            let sky = Path(CGRect(x: 0, y: 0, width: 390, height: 180))
            let sun = CGPoint(x: 314, y: 64)
            context.fill(sky, with: .radialGradient(
                Gradient(colors: [Ink.amber.opacity(0.65), .teal.opacity(0.7), Ink.canvas]),
                center: sun, startRadius: 16, endRadius: 233
            ))
            context.fill(Path(ellipseIn: CGRect(x: 292, y: 42, width: 44, height: 44)),
                         with: .color(Color(red: 1, green: 0.89, blue: 0.65)))

            func ridge(_ points: [(CGFloat, CGFloat)], _ color: Color) {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: 180))
                for (x, y) in points { line.addLine(to: CGPoint(x: x, y: y)) }
                line.addLine(to: CGPoint(x: 390, y: 180))
                line.closeSubpath()
                context.fill(line, with: .color(color))
            }

            ridge([(0, 106), (118, 119), (197, 82), (216, 86), (236, 68), (255, 79),
                   (274, 62), (300, 78), (327, 70), (344, 79), (390, 54)],
                  Color(red: 0.21, green: 0.55, blue: 0.56))
            ridge([(0, 134), (158, 125), (214, 95), (250, 108), (281, 84), (305, 91),
                   (359, 55), (390, 69)], Color(red: 0.07, green: 0.34, blue: 0.39))
            ridge([(0, 112), (93, 129), (163, 102), (208, 75), (233, 93), (262, 99),
                   (300, 119), (390, 100)], Color(red: 0.045, green: 0.23, blue: 0.29))
            ridge([(0, 145), (91, 123), (210, 135), (285, 106), (344, 95), (390, 77)],
                  Color(red: 0.035, green: 0.14, blue: 0.2))

            // Near-side evergreens and a few points of light above the pass.
            for (x, y, h) in [(6, 147, 29), (24, 144, 49), (42, 146, 32),
                              (297, 111, 24), (371, 96, 33), (387, 88, 24)] {
                var pine = Path()
                for level in 0..<3 {
                    let offset = CGFloat(h) * CGFloat(level) * 0.21
                    let tip = CGFloat(y - h) + offset
                    let base = tip + CGFloat(h) * 0.5
                    let width = CGFloat(h) * 0.12 + offset * 0.2
                    pine.move(to: CGPoint(x: CGFloat(x), y: tip))
                    pine.addLine(to: CGPoint(x: CGFloat(x) - width, y: base))
                    pine.addLine(to: CGPoint(x: CGFloat(x) + width, y: base))
                    pine.closeSubpath()
                }
                context.fill(pine, with: .color(Ink.card))
            }
            for (x, y) in [(192, 36), (165, 24), (214, 54), (180, 65), (234, 26)] {
                let star = Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2))
                context.fill(star, with: .color(.white.opacity(0.7)))
            }

            var trail = Path()
            trail.move(to: CGPoint(x: 40, y: 158))
            trail.addCurve(to: CGPoint(x: 200, y: 126),
                           control1: CGPoint(x: 76, y: 86), control2: CGPoint(x: 142, y: 157))
            trail.addCurve(to: CGPoint(x: 349, y: 93),
                           control1: CGPoint(x: 265, y: 87), control2: CGPoint(x: 310, y: 149))
            context.stroke(trail, with: .color(Ink.accent),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 5]))
            for (x, y) in [(200, 126), (349, 93)] {
                let dot = Path(ellipseIn: CGRect(x: x - 5, y: y - 5, width: 10, height: 10))
                context.fill(dot, with: .color(Ink.canvas))
                context.stroke(dot, with: .color(Ink.accent), lineWidth: 3)
            }
            context.fill(sky, with: .linearGradient(
                Gradient(colors: [.clear, Ink.canvas]),
                startPoint: CGPoint(x: 0, y: 129), endPoint: CGPoint(x: 0, y: 179)
            ))
        }
        .accessibilityHidden(true)
    }
}
