import SwiftUI

struct DrawingCanvas: View {
    @Bindable var state: DrawingState

    @State private var dragStart: CGPoint?
    @State private var dragMax: CGFloat = 0
    @State private var splatTrigger: Int = 0
    @State private var popTrigger: Int = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !state.hasActiveAnimation)) { timeline in
            Canvas { context, _ in
                CanvasPainter.draw(state: state, in: &context, now: timeline.date)
            }
        }
        .background(Color.white)
        .contentShape(Rectangle())
        .onGeometryChange(for: CGSize.self, of: { $0.size }) { newSize in
            state.canvasSize = newSize
            state.ensureColorMatchStarted()
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: splatTrigger)
        .sensoryFeedback(.success, trigger: popTrigger)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if state.currentSmear == nil {
                        state.beginSmear(at: value.location)
                        dragStart = value.location
                        dragMax = 0
                    } else {
                        state.extendSmear(to: value.location)
                        if let start = dragStart {
                            let dx = value.location.x - start.x
                            let dy = value.location.y - start.y
                            dragMax = max(dragMax, sqrt(dx * dx + dy * dy))
                        }
                    }
                }
                .onEnded { value in
                    if dragMax < 8 {
                        state.cancelSmear()
                        if let bubble = state.bubbleHit(at: value.location) {
                            state.popBubble(bubble, at: value.location)
                            popTrigger &+= 1
                        } else {
                            state.dropSplat(at: value.location)
                            splatTrigger &+= 1
                        }
                    } else {
                        state.endSmear()
                    }
                    dragStart = nil
                    dragMax = 0
                }
        )
    }
}

struct CanvasSnapshot: View {
    let state: DrawingState

    var body: some View {
        Canvas { context, _ in
            CanvasPainter.draw(state: state, in: &context, now: Date())
        }
        .background(Color.white)
    }
}
