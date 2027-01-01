import SwiftUI
import PiksCore

// MARK: - Artwork

/// The Piks mark in its own 96 x 96 space: one line draws a photo and ends in a devil tail.
/// Keep in step with `ic_piks_mark.xml` on Android, which the app icons are made from.
private enum PiksMark {
    static let side: CGFloat = 96
    static let lineWidth: CGFloat = 7.6
    static let tipOutline: CGFloat = 2.7
    /// Where the tail tip sits on the line.
    static let tailEnd = UnitPoint(x: 82.1 / 96, y: 37.5 / 96)
    static let sunCenter = UnitPoint(x: 45.1 / 96, y: 31.0 / 96)

    /// From the tail to the hill.
    static let line = Path { p in
        p.move(to: CGPoint(x: 82.1, y: 37.5))
        p.addCurve(to: CGPoint(x: 85.1, y: 58.5), control1: CGPoint(x: 79.6, y: 45.5), control2: CGPoint(x: 85.1, y: 50.5))
        p.addCurve(to: CGPoint(x: 59.6, y: 82.5), control1: CGPoint(x: 85.1, y: 73.5), control2: CGPoint(x: 75.6, y: 82.5))
        p.addLine(to: CGPoint(x: 20.1, y: 82.5))
        p.addQuadCurve(to: CGPoint(x: 6.1, y: 68.5), control: CGPoint(x: 6.1, y: 82.5))
        p.addLine(to: CGPoint(x: 6.1, y: 27.5))
        p.addQuadCurve(to: CGPoint(x: 20.1, y: 13.5), control: CGPoint(x: 6.1, y: 13.5))
        p.addLine(to: CGPoint(x: 49.1, y: 13.5))
        p.addQuadCurve(to: CGPoint(x: 63.1, y: 27.5), control: CGPoint(x: 63.1, y: 13.5))
        p.addLine(to: CGPoint(x: 63.1, y: 50))
        p.addCurve(to: CGPoint(x: 52.1, y: 57.5), control1: CGPoint(x: 63.1, y: 61), control2: CGPoint(x: 57.1, y: 63))
        p.addLine(to: CGPoint(x: 46.4, y: 51.2))
        p.addQuadCurve(to: CGPoint(x: 39.2, y: 51), control: CGPoint(x: 42.6, y: 47.3))
        p.addLine(to: CGPoint(x: 35.3, y: 55.3))
        p.addLine(to: CGPoint(x: 26.8, y: 43.5))
        p.addQuadCurve(to: CGPoint(x: 18.8, y: 43.5), control: CGPoint(x: 22.8, y: 38.5))
        p.addLine(to: CGPoint(x: 6.1, y: 59.5))
    }

    static let tip = Path { p in
        p.move(to: CGPoint(x: 87.74, y: 17.87))
        p.addLine(to: CGPoint(x: 92.36, y: 40.6))
        p.addQuadCurve(to: CGPoint(x: 82.3, y: 36.54), control: CGPoint(x: 87.35, y: 34.64))
        p.addQuadCurve(to: CGPoint(x: 71.63, y: 34.55), control: CGPoint(x: 79.06, y: 32.22))
        p.closeSubpath()
    }

    static let sun = Path(ellipseIn: CGRect(x: 39.7, y: 25.6, width: 10.8, height: 10.8))
}

private struct PiksMarkPart: Shape {
    let artwork: Path

    func path(in rect: CGRect) -> Path {
        let scale = rect.width / PiksMark.side
        return artwork.applying(CGAffineTransform(scaleX: scale, y: scale))
    }
}

/// The whole mark, or part of it while an animation runs. `from` and `to` go along the line, from the hill (0) to the tail (1).
private struct PiksMarkView: View {
    @Environment(\.piksColors) private var c
    let size: CGFloat
    /// nil is the logo's crimson.
    var color: Color? = nil
    var from: CGFloat = 0
    var to: CGFloat = 1
    var tipScale: CGFloat = 1
    var sunScale: CGFloat = 1

    var body: some View {
        let unit = size / PiksMark.side
        // Crimson like the doomlabs site, which also uses the lighter one in dark mode
        let color = self.color ?? Color(hex: c.isDark ? 0xFF4A68 : 0xC41E38)
        ZStack {
            PiksMarkPart(artwork: PiksMark.line)
                .trim(from: 1 - to, to: 1 - from)
                .stroke(color, style: StrokeStyle(lineWidth: PiksMark.lineWidth * unit, lineCap: .round, lineJoin: .round))
            ZStack {
                PiksMarkPart(artwork: PiksMark.tip)
                    .fill(color)
                PiksMarkPart(artwork: PiksMark.tip)
                    .stroke(color, style: StrokeStyle(lineWidth: PiksMark.tipOutline * unit, lineJoin: .round))
            }
            .scaleEffect(tipScale, anchor: PiksMark.tailEnd)
            PiksMarkPart(artwork: PiksMark.sun)
                .fill(color)
                .scaleEffect(sunScale, anchor: PiksMark.sunCenter)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Logo views

/// The Piks logo: the bare outline, without a background. Only the app icon puts it on a solid color.
public struct PiksLogo: View {
    public var size: CGFloat = 28
    /// Shows that uploads or other background work are running.
    public var animating: Bool = false

    public init(size: CGFloat = 28, animating: Bool = false) {
        self.size = size
        self.animating = animating
    }

    public var body: some View {
        if animating {
            UploadingPiksLogo(size: size)
        } else {
            PiksMarkView(size: size)
        }
    }
}

/// An app icon as the Home Screen shows it, for the app icon settings.
struct PiksAppIconPreview: View {
    let icon: PiksAppIcon
    let dark: Bool
    let size: CGFloat

    var body: some View {
        PiksMarkView(size: size * 0.8, color: Color(hex: dark ? 0x1E2030 : 0xFFFFFF))
            // Where generate_app_icon.py puts the mark
            .offset(x: size * 0.124, y: size * 0.1125)
            .frame(width: size, height: size, alignment: .topLeading)
            .background(Color(hex: dark ? icon.darkGround : icon.lightGround))
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Shown while uploads and other background work run: a bright stretch keeps running along the faded line.
private struct UploadingPiksLogo: View {
    let size: CGFloat

    private static let period = 1.8
    private static let runner: CGFloat = 0.34

    var body: some View {
        ZStack {
            PiksMarkView(size: size)
                .compositingGroup()
                .opacity(0.35)
            TimelineView(.animation) { timeline in
                let seconds = timeline.date.timeIntervalSinceReferenceDate
                let phase = CGFloat(seconds.truncatingRemainder(dividingBy: Self.period) / Self.period)
                let head = phase * (1 + Self.runner)
                PiksMarkView(
                    size: size,
                    from: clamp(head - Self.runner),
                    to: clamp(head),
                    tipScale: clamp((head - 0.94) / 0.1) * clamp((1 + Self.runner - head) / 0.2),
                    sunScale: 0
                )
            }
        }
    }

    private func clamp(_ value: CGFloat) -> CGFloat { min(1, max(0, value)) }
}

/// Splash and sign-in logo: one line draws the photo and runs out into the tail, then the sun and the tip pop in.
public struct AnimatedPiksLogo: View {
    public var size: CGFloat = 84
    public var continuousPulse: Bool = true

    @State private var line: CGFloat = 0
    @State private var sun: CGFloat = 0
    @State private var tip: CGFloat = 0
    @State private var swollen = false

    public init(size: CGFloat = 84, continuousPulse: Bool = true) {
        self.size = size
        self.continuousPulse = continuousPulse
    }

    public var body: some View {
        PiksMarkView(size: size, to: line, tipScale: tip, sunScale: sun)
            .scaleEffect(swollen ? 1.025 : 1)
            .onAppear {
                let pop = Animation.spring(response: 0.36, dampingFraction: 0.5)
                withAnimation(.easeInOut(duration: 0.9)) { line = 1 }
                withAnimation(pop.delay(0.48)) { sun = 1 }
                withAnimation(pop.delay(0.78)) { tip = 1 }
                breathe(continuousPulse)
            }
            .onChange(of: continuousPulse) { _, on in breathe(on) }
    }

    private func breathe(_ on: Bool) {
        withAnimation(on ? .easeInOut(duration: 1.05).repeatForever(autoreverses: true) : .easeOut(duration: 0.2)) {
            swollen = on
        }
    }
}

/// App Lock logo. On unlock it swells a little, then the line slips away through the tail.
public struct PiksLogoTransformOut: View {
    public let transformingOut: Bool
    public var size: CGFloat = 64

    @State private var gone: CGFloat = 0
    @State private var sun: CGFloat = 1
    @State private var scale: CGFloat = 1
    @State private var visible: Double = 1

    public init(transformingOut: Bool, size: CGFloat = 64) {
        self.transformingOut = transformingOut
        self.size = size
    }

    public var body: some View {
        PiksMarkView(size: size, from: gone, sunScale: sun)
            .compositingGroup()
            .scaleEffect(scale)
            .opacity(visible)
            .task(id: transformingOut) {
                guard transformingOut else {
                    gone = 0
                    sun = 1
                    scale = 1
                    visible = 1
                    return
                }
                withAnimation(.easeInOut(duration: 0.095)) { scale = 1.12 }
                try? await Task.sleep(nanoseconds: 95_000_000)
                withAnimation(.easeInOut(duration: 0.39)) { gone = 1 }
                withAnimation(.easeInOut(duration: 0.24)) { sun = 0 }
                withAnimation(.easeInOut(duration: 0.44)) { scale = 1.32 }
                withAnimation(.easeInOut(duration: 0.26).delay(0.2)) { visible = 0 }
            }
    }
}
