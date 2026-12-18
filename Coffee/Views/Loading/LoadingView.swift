import SwiftUI

/// The loader: a small drawing of a mug (left) and a French press (right).
/// Grounds drift in the press, the plunger presses itself down and packs them,
/// the brew turns rich, then the press lifts, tips and pours a curving stream
/// into the mug. Crema, a wisp of steam, and the feed fades in.
struct LoadingView: View {
    var onFinished: () -> Void

    enum Phase: Int, Comparable {
        case steeping, plunging, pouring, poured
        static func < (a: Phase, b: Phase) -> Bool { a.rawValue < b.rawValue }
    }

    @State private var phase: Phase = .steeping
    @State private var drift = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Drawing is laid out on a 220 x 160 stage, then scaled.
    private let stage = CGSize(width: 220, height: 160)

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            ZStack(alignment: .topLeading) {
                mug.offset(x: 18, y: 86)
                press
                    .rotationEffect(.degrees(phase == .pouring ? -48 : 0), anchor: UnitPoint(x: 0.1, y: 0.2))
                    .offset(x: phase == .pouring ? 112 : 128, y: phase == .pouring ? 4 : 24)
                if phase == .pouring { stream.transition(.opacity) }
            }
            .frame(width: stage.width, height: stage.height, alignment: .topLeading)
            .scaleEffect(1.1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Brewing your feed")
        }
        .task { await run() }
    }

    private func run() async {
        if reduceMotion {
            phase = .poured
            try? await Task.sleep(for: .milliseconds(600))
            onFinished()
            return
        }
        withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { drift = true }
        try? await Task.sleep(for: .milliseconds(900))
        withAnimation(.easeInOut(duration: 1.1)) { phase = .plunging }
        try? await Task.sleep(for: .milliseconds(1300))
        withAnimation(.spring(duration: 0.9, bounce: 0.25)) { phase = .pouring }
        try? await Task.sleep(for: .milliseconds(1500))
        withAnimation(.spring(duration: 0.8, bounce: 0.3)) { phase = .poured }
        try? await Task.sleep(for: .milliseconds(900))
        onFinished()
    }

    // MARK: Press

    private var press: some View {
        let glass = CGRect(x: 0, y: 14, width: 44, height: 92)
        let brewTop: CGFloat = phase >= .plunging ? 58 : 50
        let plungerY: CGFloat = phase >= .plunging ? 52 : 4
        return ZStack(alignment: .topLeading) {
            // Brew: pale and cloudy while steeping, rich and dark once pressed. Less of it after pouring.
            Rectangle()
                .fill(LinearGradient(
                    colors: phase >= .plunging ? [Color(hex: 0x4A2E1A), Color(hex: 0x2B1A0E)] : [Color(hex: 0xA88664), Color(hex: 0x8A6A4C)],
                    startPoint: .top, endPoint: .bottom))
                .frame(width: glass.width - 6, height: phase >= .poured ? 14 : glass.maxY - brewTop - 4)
                .offset(x: 3, y: phase >= .poured ? glass.maxY - 18 : brewTop)

            // Grounds: drifting, then packed into a thin layer at the bottom.
            ForEach(0..<9, id: \.self) { i in
                Circle()
                    .fill(Color(hex: 0x2B1A0E))
                    .frame(width: 3, height: 3)
                    .offset(x: groundX(i), y: groundY(i, floor: glass.maxY - 8))
                    .scaleEffect(y: phase >= .plunging ? 0.4 : 1)
            }

            // Glass, handle, base.
            RoundedRectangle(cornerRadius: 3).stroke(Color.ink, lineWidth: 2)
                .frame(width: glass.width, height: glass.height).offset(x: 0, y: glass.minY)
            Path { p in
                p.move(to: CGPoint(x: 44, y: 34))
                p.addLine(to: CGPoint(x: 56, y: 34))
                p.addLine(to: CGPoint(x: 56, y: 84))
                p.addLine(to: CGPoint(x: 44, y: 84))
            }.stroke(Color.ink, lineWidth: 2)
            Capsule().fill(Color.ink).frame(width: 48, height: 4).offset(x: -2, y: glass.maxY)

            // Lid, rod, knob, plunger.
            Capsule().fill(Color.ink).frame(width: 50, height: 6).offset(x: -3, y: 10)
            Rectangle().fill(Color.ink).frame(width: 2, height: plungerY + 6).offset(x: 21, y: 4)
            Circle().fill(Color.ink).frame(width: 8, height: 8).offset(x: 18, y: -2)
            Capsule().fill(Color.ink).frame(width: 38, height: 3).offset(x: 3, y: 14 + plungerY)
        }
        .frame(width: 60, height: 112, alignment: .topLeading)
    }

    private func groundX(_ i: Int) -> CGFloat { 6 + CGFloat((i * 37) % 30) }

    private func groundY(_ i: Int, floor: CGFloat) -> CGFloat {
        if phase >= .plunging { return floor }
        let bob: CGFloat = drift ? -4 : 4
        let direction: CGFloat = i.isMultiple(of: 2) ? 1 : -1
        return 60 + CGFloat((i * 23) % 36) + bob * direction
    }

    // MARK: Stream and mug

    private var stream: some View {
        Path { p in
            p.move(to: CGPoint(x: 112, y: 32))
            p.addCurve(to: CGPoint(x: 60, y: 104), control1: CGPoint(x: 84, y: 30), control2: CGPoint(x: 62, y: 60))
        }
        .stroke(Color(hex: 0x3A2414), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    private var mug: some View {
        ZStack(alignment: .topLeading) {
            // Coffee in the cup, rising as it pours, with a ring of crema at the end.
            let level: CGFloat = phase >= .poured ? 34 : (phase == .pouring ? 18 : 0)
            Rectangle()
                .fill(LinearGradient(colors: [Color(hex: 0x5A3820), Color(hex: 0x2B1A0E)], startPoint: .top, endPoint: .bottom))
                .frame(width: 58, height: level)
                .offset(x: 3, y: 42 - level)
            if phase >= .poured {
                Capsule().fill(Color(hex: 0xC9A27A)).frame(width: 52, height: 4).offset(x: 6, y: 6)
                steam.offset(x: 20, y: -30)
            }
            // Cup outline, handle and saucer.
            UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10)
                .stroke(Color.ink, lineWidth: 2)
                .frame(width: 64, height: 46)
            Circle().trim(from: 0.75, to: 1.25).stroke(Color.ink, lineWidth: 2)
                .frame(width: 22, height: 22).offset(x: 54, y: 10)
            Capsule().fill(Color.ink).frame(width: 84, height: 3).offset(x: -10, y: 50)
        }
        .frame(width: 84, height: 54, alignment: .topLeading)
    }

    private var steam: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Path { p in
                    p.move(to: CGPoint(x: 4, y: 24))
                    p.addCurve(to: CGPoint(x: 4, y: 0), control1: CGPoint(x: -2, y: 16), control2: CGPoint(x: 10, y: 8))
                }
                .stroke(Color.ink.opacity(0.45), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                .frame(width: 8, height: 24)
                .offset(y: drift ? -3 : 3)
                .opacity(i == 1 ? 1 : 0.7)
            }
        }
    }
}
