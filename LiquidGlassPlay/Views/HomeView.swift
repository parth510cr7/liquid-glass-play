import SwiftUI

struct HomeView: View {
    let creatureCount: Int
    let onEnter: (GameMode) -> Void

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                Spacer().frame(height: 28)

                Text("Liquid Glass Play")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)

                Text("A garden of color, motion, and tiny creatures")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.top, 4)

                if creatureCount > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text("\(creatureCount) \(creatureCount == 1 ? "creature" : "creatures") collected")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white.opacity(0.95))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .glassEffect(.regular, in: Capsule())
                    .padding(.top, 12)
                }

                Spacer(minLength: 24)

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 14),
                        GridItem(.flexible(), spacing: 14)
                    ],
                    spacing: 14
                ) {
                    ForEach(GameMode.allCases) { mode in
                        ModeTile(mode: mode) {
                            onEnter(mode)
                        }
                    }
                }
                .padding(.horizontal, 18)

                Spacer(minLength: 12)

                Text("Pick a mode to begin")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.bottom, 28)
            }
        }
    }

    private var background: some View {
        ZStack {
            TimelineView(.periodic(from: .now, by: 1.0 / 12.0)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                let cx = Float(0.50 + sin(t * 0.18) * 0.18)
                let cy = Float(0.50 + cos(t * 0.15) * 0.18)
                let mx1 = Float(0.50 + sin(t * 0.23 + 1.3) * 0.20)
                let my0 = Float(0.0)
                let my2 = Float(1.0)
                MeshGradient(
                    width: 3, height: 3,
                    points: [
                        SIMD2<Float>(0, 0),    SIMD2<Float>(mx1, my0), SIMD2<Float>(1, 0),
                        SIMD2<Float>(0, 0.5),  SIMD2<Float>(cx, cy),   SIMD2<Float>(1, 0.5),
                        SIMD2<Float>(0, 1),    SIMD2<Float>(0.5, my2), SIMD2<Float>(1, 1)
                    ],
                    colors: [
                        Color(red: 0.09, green: 0.05, blue: 0.22),
                        Color(red: 0.18, green: 0.10, blue: 0.38),
                        Color(red: 0.22, green: 0.13, blue: 0.46),
                        Color(red: 0.62, green: 0.24, blue: 0.55),
                        Color(red: 0.44, green: 0.24, blue: 0.62),
                        Color(red: 0.30, green: 0.42, blue: 0.86),
                        Color(red: 0.86, green: 0.40, blue: 0.58),
                        Color(red: 0.55, green: 0.32, blue: 0.78),
                        Color(red: 0.30, green: 0.62, blue: 0.74)
                    ]
                )
                .ignoresSafeArea()
            }

            // Soft vignette to focus the center
            RadialGradient(
                colors: [.clear, .black.opacity(0.32)],
                center: .center,
                startRadius: 180,
                endRadius: 540
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}

private struct ModeTile: View {
    let mode: GameMode
    let onTap: () -> Void

    @State private var pressed: Bool = false

    var body: some View {
        Button {
            onTap()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(systemName: mode.systemImage)
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }

                Spacer(minLength: 16)

                Text(mode.title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                Text(mode.tagline)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.top, 3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 175)
            .padding(18)
            .background {
                ZStack {
                    LinearGradient(
                        colors: [mode.accent, mode.accent.opacity(0.55)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    LinearGradient(
                        colors: [.white.opacity(0.32), .clear],
                        startPoint: .topLeading,
                        endPoint: .center
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: 28))
            }
            .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 28))
            .shadow(color: mode.accent.opacity(0.5), radius: 14, y: 6)
            .scaleEffect(pressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: pressed)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { _ in pressed = false }
        )
        .sensoryFeedback(.selection, trigger: pressed)
    }
}
