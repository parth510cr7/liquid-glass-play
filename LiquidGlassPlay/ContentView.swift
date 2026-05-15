import SwiftUI
import UIKit

struct ContentView: View {
    @State private var app = AppState()
    @State private var shareableImage: ShareableImage?

    var body: some View {
        ZStack {
            switch app.screen {
            case .home:
                HomeView(creatureCount: app.creatures.count) { mode in
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                        app.enter(mode)
                    }
                }
                .transition(.opacity)
            case .mode(let mode):
                modeView(for: mode)
                    .transition(.opacity)
            }
        }
        .preferredColorScheme(app.screen == .mode(.cauldron) ? .dark : .light)
        .persistentSystemOverlays(.hidden)
        .sheet(item: $shareableImage) { item in
            ShareSheet(items: [item.image])
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 600_000_000)
                if case .mode(.playground) = app.screen {
                    app.playground.cullOffscreenBubbles()
                }
            }
        }
    }

    @ViewBuilder
    private func modeView(for mode: GameMode) -> some View {
        switch mode {
        case .playground:
            PlaygroundView(state: app.playground, onHome: goHome, onShare: captureSnapshot)
        case .cauldron:
            CauldronView(state: app.cauldron, onHome: goHome)
        case .sanctuary:
            SanctuaryView(state: app.sanctuary, onHome: goHome)
        case .garden:
            GardenView(state: app.garden, onHome: goHome)
        }
    }

    private func goHome() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
            app.goHome()
        }
    }

    @MainActor
    private func captureSnapshot() {
        let size = app.playground.canvasSize
        guard size.width > 0, size.height > 0 else { return }
        let snap = CanvasSnapshot(state: app.playground)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: snap)
        renderer.scale = 3
        renderer.isOpaque = true
        if let uiImage = renderer.uiImage {
            shareableImage = ShareableImage(image: uiImage)
        }
    }
}

struct ShareableImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview {
    ContentView()
}
