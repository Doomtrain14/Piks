import SwiftUI

/// Kuro, the doomlabs cat. One drawing in a 120-unit space, shared by the storage offer and the Settings footer.
private enum PiksKuroArt {
    static let ink = Color(hex: 0x1E2030)
    static let face = Color(hex: 0xF6F2EA)

    /// The right ear is the left one mirrored around the middle of the face (x = 53).
    private static let mirrored = CGAffineTransform(translationX: 106, y: 0).scaledBy(x: -1, y: 1)

    static let ears: [Path] = {
        let left = Path { p in
            p.move(to: CGPoint(x: 17, y: 22))
            p.addCurve(to: CGPoint(x: 43, y: 40), control1: CGPoint(x: 29, y: 23), control2: CGPoint(x: 38, y: 30))
            p.addLine(to: CGPoint(x: 18, y: 55))
            p.addCurve(to: CGPoint(x: 17, y: 22), control1: CGPoint(x: 14, y: 44), control2: CGPoint(x: 14, y: 31))
            p.closeSubpath()
        }
        return [left, left.applying(mirrored)]
    }()

    static func drawHead(in ctx: GraphicsContext, mouthOffset: CGFloat) {
        let innerEar = Path { p in
            p.move(to: CGPoint(x: 21, y: 29))
            p.addCurve(to: CGPoint(x: 37, y: 41), control1: CGPoint(x: 28, y: 30), control2: CGPoint(x: 34, y: 35))
            p.addLine(to: CGPoint(x: 22, y: 48))
            p.addCurve(to: CGPoint(x: 21, y: 29), control1: CGPoint(x: 20, y: 42), control2: CGPoint(x: 20, y: 35))
            p.closeSubpath()
        }
        for shape in ears {
            ctx.fill(shape, with: .color(Color(hex: 0x282B42)))
            ctx.stroke(shape, with: .color(ink), style: line(3.2))
        }
        for shape in [innerEar, innerEar.applying(mirrored)] {
            ctx.fill(shape, with: .color(Color(hex: 0xE87A90)))
        }

        let head = ellipse(53, 69, 39, 32)
        ctx.fill(head, with: .color(face))
        ctx.stroke(head, with: .color(ink), style: line(3.6))

        ctx.fill(ellipse(24, 78, 6.2, 3.6), with: .color(Color(hex: 0xF29EB0)))
        ctx.fill(ellipse(82, 78, 6.2, 3.6), with: .color(Color(hex: 0xF29EB0)))

        let eyeCenters: [CGFloat] = [36.5, 69.5]
        for x in eyeCenters {
            ctx.fill(ellipse(x, 68, 8.8, 10.4), with: .color(Color(hex: 0x9E1428)))
            ctx.fill(ellipse(x - 3.3, 64, 3.3, 3.3), with: .color(.white))
            ctx.fill(ellipse(x + 2.5, 72, 1.5, 1.5), with: .color(.white))
        }

        var mouthCtx = ctx
        mouthCtx.translateBy(x: 0, y: mouthOffset)
        let mouth = Path { p in
            p.move(to: CGPoint(x: 44, y: 78))
            p.addQuadCurve(to: CGPoint(x: 53, y: 78.5), control: CGPoint(x: 48.5, y: 83))
            p.addQuadCurve(to: CGPoint(x: 62, y: 78), control: CGPoint(x: 57.5, y: 83))
        }
        mouthCtx.stroke(mouth, with: .color(ink), style: line(3.4))
        let fang = Path { p in
            p.move(to: CGPoint(x: 56.6, y: 80.5))
            p.addLine(to: CGPoint(x: 59, y: 86.4))
            p.addLine(to: CGPoint(x: 61.4, y: 79.5))
            p.closeSubpath()
        }
        mouthCtx.fill(fang, with: .color(.white))
        mouthCtx.stroke(fang, with: .color(ink), style: line(1.3))
    }

    static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }

    static func line(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
    }
}

/// Head and paws looking over a ledge. The ledge is the bottom edge of the view. Decorative.
struct PiksKuroPeeking: View {
    var width: CGFloat = 76

    var body: some View {
        Canvas { context, size in
            var ctx = context
            let scale = size.width / 94
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -6, y: -15)
            PiksKuroArt.drawHead(in: ctx, mouthOffset: -1)

            // The paws run past the bottom edge, where they are cut off
            let pawEdges: [CGFloat] = [17, 72]
            for x in pawEdges {
                let paw = Path(
                    roundedRect: CGRect(x: x, y: 83.5, width: 17, height: 30),
                    cornerRadius: 8.5,
                    style: .circular
                )
                ctx.fill(paw, with: .color(PiksKuroArt.face))
                ctx.stroke(paw, with: .color(PiksKuroArt.ink), style: PiksKuroArt.line(3.4))
            }
        }
        .frame(width: width, height: width * 80 / 94)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The one-color doomlabs mark, without a background: `doomlabs-mark-mono.svg` from the website, cropped to the drawing.
struct PiksDoomlabsIcon: View {
    @Environment(\.piksColors) private var c
    var size: CGFloat = 44

    var body: some View {
        let ink = c.ink
        Canvas { context, canvasSize in
            var ctx = context
            let scale = canvasSize.width / 106
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -11.1, y: -8.5)

            let tail = Path { p in
                p.move(to: CGPoint(x: 88, y: 83))
                p.addQuadCurve(to: CGPoint(x: 105, y: 64), control: CGPoint(x: 105, y: 81))
            }
            ctx.stroke(tail, with: .color(ink), style: PiksKuroArt.line(6))
            let tailTip = Path { p in
                p.move(to: CGPoint(x: 105, y: 51))
                p.addLine(to: CGPoint(x: 113.5, y: 65.5))
                p.addLine(to: CGPoint(x: 105, y: 62.5))
                p.addLine(to: CGPoint(x: 96.5, y: 65.5))
                p.closeSubpath()
            }
            ctx.fill(tailTip, with: .color(ink))

            for ear in PiksKuroArt.ears {
                ctx.fill(ear, with: .color(ink))
            }

            // Even-odd filling leaves the eyes open
            var head = PiksKuroArt.ellipse(53, 69, 39, 32)
            head.addPath(PiksKuroArt.ellipse(36.5, 68, 8.6, 10.2))
            head.addPath(PiksKuroArt.ellipse(69.5, 68, 8.6, 10.2))
            ctx.fill(head, with: .color(ink), style: FillStyle(eoFill: true))
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel("doomlabs")
        .accessibilityAddTraits(.isImage)
    }
}
