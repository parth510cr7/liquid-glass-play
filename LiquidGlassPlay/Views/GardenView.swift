import SwiftUI

@Observable
final class GardenState {
    var plants: [Plant] = []
    var selectedColor: Color = Color(red: 1.00, green: 0.42, blue: 0.62)
    var canvasSize: CGSize = .zero

    var subMode: GardenSubMode = .freeGarden

    // Bloom Race state
    var raceActive: Bool = false
    var raceStart: Date = .distantPast
    var raceDuration: TimeInterval = 60
    var raceTarget: Int = 5
    var raceFinished: Bool = false
    var raceWon: Bool = false

    func plant(at point: CGPoint) {
        let soilStartY = canvasSize.height * 0.62
        guard point.y >= soilStartY else { return }
        var newPlant = Plant.make(at: point, color: selectedColor)
        if subMode == .bloomRace {
            // Race plants grow faster
            newPlant.growthDuration = max(2.2, newPlant.growthDuration * 0.4)
            newPlant.maxHeight = min(newPlant.maxHeight, 150)
        }
        plants.append(newPlant)
    }

    func clear() {
        plants.removeAll()
        raceActive = false
        raceFinished = false
        raceWon = false
    }

    func startRace() {
        plants.removeAll()
        raceStart = Date()
        raceActive = true
        raceFinished = false
        raceWon = false
    }

    func bloomCount(at now: Date) -> Int {
        plants.filter { $0.bloomScale(at: now) > 0.85 }.count
    }

    func raceTimeRemaining(at now: Date) -> TimeInterval {
        guard raceActive else { return raceDuration }
        return max(0, raceDuration - now.timeIntervalSince(raceStart))
    }

    func tickRace(now: Date) {
        guard raceActive, !raceFinished else { return }
        let blooms = bloomCount(at: now)
        if blooms >= raceTarget {
            raceFinished = true
            raceWon = true
            raceActive = false
        } else if raceTimeRemaining(at: now) <= 0 {
            raceFinished = true
            raceWon = false
            raceActive = false
        }
    }
}

struct GardenView: View {
    @Bindable var state: GardenState
    var onHome: () -> Void = {}
    @State private var plantTrigger: Int = 0
    @State private var raceTickTrigger: Int = 0

    private let palette: [Color] = [
        Color(red: 1.00, green: 0.42, blue: 0.62),
        Color(red: 1.00, green: 0.58, blue: 0.24),
        Color(red: 1.00, green: 0.85, blue: 0.30),
        Color(red: 0.45, green: 0.85, blue: 0.50),
        Color(red: 0.30, green: 0.85, blue: 0.80),
        Color(red: 0.68, green: 0.42, blue: 0.95)
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.92, green: 0.93, blue: 1.00), location: 0.0),
                    .init(color: Color(red: 0.93, green: 0.96, blue: 0.96), location: 0.45),
                    .init(color: Color(red: 0.66, green: 0.83, blue: 0.74), location: 0.62),
                    .init(color: Color(red: 0.26, green: 0.18, blue: 0.12), location: 0.63),
                    .init(color: Color(red: 0.16, green: 0.10, blue: 0.07), location: 1.0)
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            TimelineView(.animation) { timeline in
                Canvas { context, _ in
                    for plant in state.plants {
                        drawPlant(plant, in: &context, now: timeline.date)
                    }
                }
            }
            .contentShape(Rectangle())
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { newSize in
                state.canvasSize = newSize
            }
            .onTapGesture { location in
                state.plant(at: location)
                plantTrigger &+= 1
            }
            .sensoryFeedback(.impact(weight: .light), trigger: plantTrigger)
            .task(id: state.raceActive) {
                guard state.raceActive else { return }
                while !Task.isCancelled, state.raceActive {
                    try? await Task.sleep(nanoseconds: 200_000_000)
                    state.tickRace(now: Date())
                }
            }

            // Top chrome
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    HomeButton(action: onHome)
                    Spacer()
                    SubModePicker(
                        selection: $state.subMode,
                        options: GardenSubMode.allCases,
                        labelFor: { $0.title },
                        accent: GameMode.garden.accent
                    )
                    .onChange(of: state.subMode) { _, newValue in
                        if newValue == .bloomRace && !state.raceFinished {
                            state.startRace()
                        }
                    }
                    Spacer().frame(width: 40)
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)

                if state.subMode == .bloomRace {
                    RaceHUD(state: state)
                        .padding(.horizontal, 18)
                }

                Spacer()
            }

            VStack {
                Spacer()
                if state.subMode == .freeGarden {
                    HStack(spacing: 4) {
                        Image(systemName: "leaf")
                        Text("Tap the soil to plant in the chosen color")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(.regular, in: Capsule())
                    .padding(.bottom, 8)
                }

                HStack(spacing: 8) {
                    ForEach(Array(palette.enumerated()), id: \.offset) { _, color in
                        Button {
                            state.selectedColor = color
                        } label: {
                            Circle()
                                .fill(color)
                                .frame(width: 30, height: 30)
                                .overlay(
                                    Circle().stroke(
                                        state.selectedColor == color ? Color.white : Color.white.opacity(0.4),
                                        lineWidth: state.selectedColor == color ? 3 : 1
                                    )
                                )
                                .shadow(color: color.opacity(0.4), radius: 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .glassEffect(.regular, in: Capsule())
                .padding(.bottom, 24)
            }

            if state.raceFinished {
                RaceResultCard(state: state)
            }
        }
    }

    private func drawPlant(_ plant: Plant, in context: inout GraphicsContext, now: Date) {
        let height = plant.currentHeight(at: now)
        guard height > 2 else { return }

        let age = now.timeIntervalSince(plant.plantedAt)
        let progress = height / plant.maxHeight
        let sway = CGFloat(sin(age * 1.3 + plant.wobblePhase)) * 6 * progress
        let topX = plant.root.x + sway
        let topY = plant.root.y - height

        // Stem
        var stem = Path()
        stem.move(to: plant.root)
        stem.addQuadCurve(
            to: CGPoint(x: topX, y: topY),
            control: CGPoint(x: plant.root.x + sway * 0.5, y: (plant.root.y + topY) / 2)
        )
        context.stroke(stem,
                       with: .color(Color(red: 0.28, green: 0.52, blue: 0.30)),
                       style: StrokeStyle(lineWidth: 4, lineCap: .round))
        context.stroke(stem,
                       with: .color(.white.opacity(0.28)),
                       style: StrokeStyle(lineWidth: 1.2, lineCap: .round))

        // Leaves
        for i in 0..<plant.leafCount {
            let leafProgress = 0.3 + Double(i) * 0.22
            let leafAge = age - plant.growthDuration * Double(0.3 + Double(i) * 0.12)
            guard leafAge > 0 else { continue }
            let scale = CGFloat(min(1.0, leafAge / 0.8))
            let leafY = plant.root.y - height * CGFloat(leafProgress)
            let leafX = plant.root.x + sway * CGFloat(leafProgress) * 0.7
            let side: CGFloat = i % 2 == 0 ? 1 : -1
            let leafLen = height * 0.16 * scale
            let leafW = leafLen * 0.5
            let leafCenter = CGPoint(x: leafX + side * leafLen * 0.6, y: leafY)
            // Rotate leaf via control points (a simple tilted oval)
            let leafRect = CGRect(
                x: leafCenter.x - leafLen * 0.5,
                y: leafCenter.y - leafW * 0.5,
                width: leafLen, height: leafW
            )
            context.fill(Path(ellipseIn: leafRect),
                         with: .color(Color(red: 0.35, green: 0.65, blue: 0.36)))
            let hl = CGRect(
                x: leafRect.minX + leafRect.width * 0.15,
                y: leafRect.minY + 1,
                width: leafRect.width * 0.6,
                height: leafRect.height * 0.35
            )
            context.fill(Path(ellipseIn: hl), with: .color(.white.opacity(0.25)))
        }

        // Bloom
        let bloomScale = plant.bloomScale(at: now)
        if bloomScale > 0 {
            drawBloom(at: CGPoint(x: topX, y: topY),
                      color: plant.color,
                      scale: bloomScale,
                      kind: plant.bloomKind,
                      in: &context)
        }
    }

    private func drawBloom(at point: CGPoint, color: Color, scale: CGFloat, kind: Int, in context: inout GraphicsContext) {
        let baseR: CGFloat = 22 * min(1.2, max(0, scale))
        guard baseR > 1 else { return }
        switch kind {
        case 0:
            for i in 0..<5 {
                let angle = Double(i) * (2 * .pi / 5) - .pi / 2
                let px = point.x + CGFloat(cos(angle)) * baseR * 0.7
                let py = point.y + CGFloat(sin(angle)) * baseR * 0.7
                let r = baseR * 0.6
                let rect = CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.95)))
                let hl = CGRect(x: px - r * 0.4, y: py - r * 0.65, width: r * 0.6, height: r * 0.35)
                context.fill(Path(ellipseIn: hl), with: .color(.white.opacity(0.55)))
            }
            CanvasPainter.fillCircle(in: &context, center: point, radius: baseR * 0.5,
                                     color: Color(red: 1.0, green: 0.88, blue: 0.35))
        case 1:
            let petalRect = CGRect(x: point.x - baseR * 0.9, y: point.y - baseR * 1.1,
                                   width: baseR * 1.8, height: baseR * 1.45)
            context.fill(Path(ellipseIn: petalRect), with: .color(color.opacity(0.95)))
            let hl = CGRect(x: point.x - baseR * 0.5, y: point.y - baseR * 0.95,
                            width: baseR, height: baseR * 0.5)
            context.fill(Path(ellipseIn: hl), with: .color(.white.opacity(0.55)))
        case 2:
            CanvasPainter.fillCircle(in: &context, center: point, radius: baseR * 1.35,
                                     color: color.opacity(0.30))
            CanvasPainter.fillCircle(in: &context, center: point, radius: baseR,
                                     color: color.opacity(0.95))
            CanvasPainter.fillCircle(in: &context,
                                     center: CGPoint(x: point.x - baseR * 0.3, y: point.y - baseR * 0.35),
                                     radius: baseR * 0.4, color: .white.opacity(0.75))
        default:
            for i in 0..<4 {
                let off = CGFloat(i - 2) * baseR * 0.36
                let rect = CGRect(x: point.x + off - baseR * 0.18,
                                  y: point.y - baseR * 1.1,
                                  width: baseR * 0.36, height: baseR * 1.55)
                context.fill(Path(rect), with: .color(color.opacity(0.9)))
                let hl = CGRect(x: rect.minX + rect.width * 0.2,
                                y: rect.minY + rect.height * 0.05,
                                width: rect.width * 0.4,
                                height: rect.height * 0.7)
                context.fill(Path(hl), with: .color(.white.opacity(0.35)))
            }
        }
    }
}

private struct RaceHUD: View {
    @Bindable var state: GardenState

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { tl in
            let now = tl.date
            let timeLeft = state.raceTimeRemaining(at: now)
            let blooms = state.bloomCount(at: now)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bloom Race")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                    Text(String(format: "%.0fs", max(0, timeLeft)))
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Blooms")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                    Text("\(blooms) / \(state.raceTarget)")
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassEffect(.regular.tint(Color.black.opacity(0.25)), in: Capsule())
        }
    }
}

private struct RaceResultCard: View {
    @Bindable var state: GardenState

    var body: some View {
        VStack(spacing: 14) {
            Text(state.raceWon ? "Garden in bloom!" : "Time's up")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)

            Image(systemName: state.raceWon ? "sparkles" : "clock.badge.exclamationmark")
                .font(.system(size: 38))
                .foregroundStyle(state.raceWon ? .yellow : .orange)

            Text(state.raceWon
                ? "You grew \(state.raceTarget) blooms in time."
                : "You grew \(state.bloomCount(at: Date())) of \(state.raceTarget) blooms.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)

            HStack(spacing: 10) {
                Button {
                    state.startRace()
                } label: {
                    Label("Race Again", systemImage: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .glassEffect(.regular.tint(GameMode.garden.accent.opacity(0.85)).interactive(), in: Capsule())
                        .foregroundStyle(.white)
                }
                Button {
                    state.subMode = .freeGarden
                    state.raceFinished = false
                } label: {
                    Label("Free Garden", systemImage: "leaf")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .foregroundStyle(.white)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .glassEffect(.regular.tint(Color.black.opacity(0.35)), in: RoundedRectangle(cornerRadius: 28))
        .padding(.horizontal, 40)
    }
}
