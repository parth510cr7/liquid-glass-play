import SwiftUI

struct GlassColorPalette: View {
    @Bindable var state: DrawingState

    @State private var activeSlot: Slot = .a

    enum Slot { case a, b }

    private let swatches: [Color] = [
        Color(red: 1.00, green: 0.42, blue: 0.62),   // pink
        Color(red: 0.98, green: 0.27, blue: 0.27),   // red
        Color(red: 1.00, green: 0.58, blue: 0.24),   // orange
        Color(red: 1.00, green: 0.85, blue: 0.30),   // yellow
        Color(red: 0.45, green: 0.85, blue: 0.50),   // green
        Color(red: 0.30, green: 0.85, blue: 0.80),   // mint
        Color(red: 0.36, green: 0.66, blue: 0.98),   // sky
        Color(red: 0.40, green: 0.42, blue: 0.95),   // indigo
        Color(red: 0.68, green: 0.42, blue: 0.95),   // violet
        Color(red: 0.55, green: 0.36, blue: 0.26),   // brown
        Color(red: 0.20, green: 0.20, blue: 0.24),   // ink
        Color(red: 0.92, green: 0.92, blue: 0.96)    // ghost white
    ]

    var body: some View {
        VStack(spacing: 12) {
            mixerRow
            swatchRow
        }
        .padding(.horizontal, 14)
    }

    private var mixerRow: some View {
        HStack(spacing: 14) {
            slotBubble(color: state.colorA, isActive: activeSlot == .a) {
                activeSlot = .a
            }

            VStack(spacing: 6) {
                Circle()
                    .fill(state.brushColor)
                    .frame(width: 34, height: 34)
                    .overlay(
                        Circle().stroke(.white.opacity(0.7), lineWidth: 1.2)
                    )
                    .shadow(color: state.brushColor.opacity(0.4), radius: 6)

                Slider(value: $state.mixAmount, in: 0...1)
                    .tint(state.brushColor)
                    .frame(width: 130)
            }

            slotBubble(color: state.colorB, isActive: activeSlot == .b) {
                activeSlot = .b
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: Capsule())
    }

    private var swatchRow: some View {
        HStack(spacing: 6) {
            ForEach(Array(swatches.enumerated()), id: \.offset) { _, color in
                Button {
                    switch activeSlot {
                    case .a: state.colorA = color
                    case .b: state.colorB = color
                    }
                } label: {
                    Circle()
                        .fill(color)
                        .frame(width: 26, height: 26)
                        .overlay(
                            Circle().stroke(.white.opacity(0.55), lineWidth: 1)
                        )
                        .shadow(color: color.opacity(0.35), radius: 3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: Capsule())
    }

    private func slotBubble(color: Color, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle()
                .fill(color)
                .frame(width: 42, height: 42)
                .overlay(
                    Circle()
                        .stroke(isActive ? Color.white : Color.white.opacity(0.35),
                                lineWidth: isActive ? 3 : 1)
                )
                .shadow(color: color.opacity(0.5), radius: isActive ? 8 : 3)
                .scaleEffect(isActive ? 1.08 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isActive)
        }
        .buttonStyle(.plain)
    }
}
