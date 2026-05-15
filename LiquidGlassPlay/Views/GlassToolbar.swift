import SwiftUI

struct GlassToolbar: View {
    @Bindable var state: DrawingState
    var onShare: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                ToolButton(systemImage: "arrow.uturn.backward", disabled: state.isEmpty) {
                    state.undo()
                }
                ToolButton(systemImage: "trash", disabled: state.isEmpty) {
                    state.clear()
                }
                ToolButton(systemImage: "wand.and.sparkles", tint: state.brushColor) {
                    state.rainColors()
                }
                Spacer(minLength: 6)
                BrushTube(width: $state.brushWidth, tint: state.brushColor)
                ToolButton(systemImage: "square.and.arrow.up", disabled: state.isEmpty) {
                    onShare()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
    }
}

private struct ToolButton: View {
    let systemImage: String
    var disabled: Bool = false
    var tint: Color? = nil
    let action: () -> Void

    @State private var pressed: Bool = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(
                    disabled ? AnyShapeStyle(Color.secondary.opacity(0.55))
                             : AnyShapeStyle(tint ?? Color.primary)
                )
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: Circle())
                .scaleEffect(pressed ? 0.9 : 1.0)
                .animation(.spring(response: 0.25, dampingFraction: 0.55), value: pressed)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .sensoryFeedback(.impact(weight: .light), trigger: pressed)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { _ in pressed = false }
        )
    }
}

private struct BrushTube: View {
    @Binding var width: CGFloat
    var tint: Color

    private let minWidth: CGFloat = 8
    private let maxWidth: CGFloat = 64

    var body: some View {
        let progress = (width - minWidth) / (maxWidth - minWidth)
        GeometryReader { geo in
            let tubeW = geo.size.width
            let tubeH: CGFloat = 28
            ZStack(alignment: .leading) {
                // Liquid fill
                Capsule()
                    .fill(tint.opacity(0.92))
                    .overlay(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [.white.opacity(0.55), .clear, .white.opacity(0.25)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
                    .frame(width: max(tubeH, tubeW * progress), height: tubeH)
                    .shadow(color: tint.opacity(0.4), radius: 4, y: 1)

                // Brush size pill
                Circle()
                    .fill(.white.opacity(0.9))
                    .frame(width: tubeH - 6, height: tubeH - 6)
                    .overlay(
                        Circle().fill(tint).frame(width: max(4, width * 0.35),
                                                  height: max(4, width * 0.35))
                    )
                    .padding(.leading, 3)
                    .offset(x: max(0, (tubeW * progress) - (tubeH - 6) - 3))
            }
            .frame(width: tubeW, height: tubeH)
            .glassEffect(.regular, in: Capsule())
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let p = max(0, min(1, value.location.x / tubeW))
                        width = minWidth + p * (maxWidth - minWidth)
                    }
            )
        }
        .frame(width: 150, height: 30)
    }
}
