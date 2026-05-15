import SwiftUI

struct PlaygroundView: View {
    @Bindable var state: DrawingState
    var onHome: () -> Void
    var onShare: () -> Void

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            DrawingCanvas(state: state)
                .ignoresSafeArea()

            // Color Match overlay
            if state.subMode == .colorMatch {
                ColorMatchOverlay(state: state)
                    .allowsHitTesting(state.matchGameOver)
            }

            // Top chrome
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    HomeButton(action: onHome)
                    Spacer()
                    SubModePicker(
                        selection: $state.subMode,
                        options: PlaygroundSubMode.allCases,
                        labelFor: { $0.title },
                        accent: GameMode.playground.accent
                    )
                    .onChange(of: state.subMode) { _, newValue in
                        if newValue == .colorMatch && state.matchTarget == nil && !state.matchGameOver {
                            state.startColorMatch()
                        }
                    }
                    Spacer()
                    Button(action: onShare) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 40, height: 40)
                            .glassEffect(.regular.interactive(), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)

                if state.subMode == .freePaint {
                    GlassToolbar(state: state, onShare: onShare)
                        .padding(.horizontal, 14)
                }

                Spacer()

                if state.subMode == .freePaint {
                    GlassColorPalette(state: state)
                        .padding(.bottom, 16)
                } else {
                    GlassColorPalette(state: state)
                        .padding(.bottom, 16)
                }
            }
        }
    }
}

private struct ColorMatchOverlay: View {
    @Bindable var state: DrawingState

    var body: some View {
        ZStack {
            // Target zone marker on canvas
            if let target = state.matchTarget, !state.matchGameOver {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { tl in
                    Canvas { context, _ in
                        let pulse = sin(tl.date.timeIntervalSinceReferenceDate * 3) * 0.5 + 0.5
                        let r: CGFloat = 80 + CGFloat(pulse) * 6
                        let rect = CGRect(
                            x: state.matchTargetCenter.x - r,
                            y: state.matchTargetCenter.y - r,
                            width: r * 2, height: r * 2
                        )
                        // Ring
                        context.stroke(
                            Path(ellipseIn: rect),
                            with: .color(target.opacity(0.85)),
                            style: StrokeStyle(lineWidth: 4)
                        )
                        // Soft fill hint
                        context.fill(Path(ellipseIn: rect), with: .color(target.opacity(0.10)))
                        // Center dot in target color
                        let dotR: CGFloat = 10
                        let dotRect = CGRect(
                            x: state.matchTargetCenter.x - dotR,
                            y: state.matchTargetCenter.y - dotR,
                            width: dotR * 2, height: dotR * 2
                        )
                        context.fill(Path(ellipseIn: dotRect), with: .color(target))
                    }
                }
                .allowsHitTesting(false)
                .ignoresSafeArea()
            }

            // HUD card at top
            VStack {
                Spacer().frame(height: 70)
                if !state.matchGameOver, let target = state.matchTarget {
                    HUDCard(target: target, round: state.matchRound + 1,
                            total: state.matchTotalRounds, score: state.matchScore,
                            lastResult: state.matchLastResult,
                            lastResultAt: state.matchLastEvaluatedAt)
                }
                Spacer()
            }

            // Game over panel
            if state.matchGameOver {
                GameOverCard(
                    score: state.matchScore,
                    maxScore: state.matchTotalRounds * 3,
                    onReplay: {
                        state.startColorMatch()
                    },
                    onFreePaint: {
                        state.matchGameOver = false
                        state.subMode = .freePaint
                        state.clear()
                    }
                )
            }
        }
    }
}

private struct HUDCard: View {
    let target: Color
    let round: Int
    let total: Int
    let score: Int
    let lastResult: Int?
    let lastResultAt: Date

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Match this")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("Round \(round)/\(total)")
                    .font(.system(size: 13, weight: .bold))
            }

            Circle()
                .fill(target)
                .frame(width: 36, height: 36)
                .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 1.5))
                .shadow(color: target.opacity(0.5), radius: 6)

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("Score")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 2) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                    Text("\(score)")
                        .font(.system(size: 14, weight: .bold))
                        .monospacedDigit()
                }
            }

            if let stars = lastResult, Date().timeIntervalSince(lastResultAt) < 1.4 {
                HStack(spacing: 2) {
                    ForEach(0..<3) { i in
                        Image(systemName: i < stars ? "star.fill" : "star")
                            .font(.system(size: 11))
                            .foregroundStyle(i < stars ? .yellow : .secondary.opacity(0.4))
                    }
                }
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: Capsule())
        .padding(.horizontal, 18)
    }
}

private struct GameOverCard: View {
    let score: Int
    let maxScore: Int
    let onReplay: () -> Void
    let onFreePaint: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("Round complete!")
                .font(.system(size: 22, weight: .bold))
            HStack(spacing: 4) {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                Text("\(score) / \(maxScore)")
                    .font(.system(size: 28, weight: .heavy))
                    .monospacedDigit()
            }
            Text(verdict)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 10) {
                Button(action: onReplay) {
                    Label("Play Again", systemImage: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .glassEffect(.regular.tint(GameMode.playground.accent.opacity(0.8)).interactive(), in: Capsule())
                        .foregroundStyle(.white)
                }
                Button(action: onFreePaint) {
                    Label("Free Paint", systemImage: "paintbrush.pointed")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .glassEffect(.regular.interactive(), in: Capsule())
                }
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28))
        .padding(.horizontal, 40)
    }

    private var verdict: String {
        let pct = Double(score) / Double(maxScore)
        switch pct {
        case 0.85...: return "Master mixer! Your eye for color is uncanny."
        case 0.60..<0.85: return "Lovely work — your colors are dancing."
        case 0.30..<0.60: return "Nice try! Keep mixing to feel the colors."
        default: return "Splatter some more — every artist begins here."
        }
    }
}
