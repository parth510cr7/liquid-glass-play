import SwiftUI

@Observable
final class SanctuaryState {
    var dwellers: [SanctuaryDweller] = []
    var canvasSize: CGSize = .zero

    var subMode: SanctuarySubMode = .petting
    var foods: [Food] = []
    var hearts: [Heart] = []

    var onSummon: (Color) -> Void = { _ in }

    private let summonPalette: [Color] = [
        Color(red: 1.00, green: 0.42, blue: 0.62),
        Color(red: 0.98, green: 0.55, blue: 0.27),
        Color(red: 1.00, green: 0.85, blue: 0.30),
        Color(red: 0.45, green: 0.85, blue: 0.50),
        Color(red: 0.30, green: 0.85, blue: 0.80),
        Color(red: 0.36, green: 0.66, blue: 0.98),
        Color(red: 0.68, green: 0.42, blue: 0.95),
        Color(red: 0.88, green: 0.36, blue: 0.78)
    ]

    func summonRandom() {
        let color = summonPalette.randomElement() ?? .pink
        onSummon(color)
    }

    func welcome(creature: Creature) {
        let w = canvasSize.width > 0 ? canvasSize.width : 400
        let h = canvasSize.height > 0 ? canvasSize.height : 700
        let origin = CGPoint(
            x: CGFloat.random(in: w * 0.2...w * 0.8),
            y: CGFloat.random(in: h * 0.25...h * 0.65)
        )
        let radius = CGFloat.random(in: 42...58)
        dwellers.append(.make(creature: creature, at: origin, radius: radius))
    }

    func tickle(id: UUID) {
        if let idx = dwellers.firstIndex(where: { $0.id == id }) {
            dwellers[idx].lastTickle = Date()
        }
    }

    func dropFood(at point: CGPoint, color: Color) {
        foods.append(Food(position: point, color: color))
    }

    /// Called from a recurring task while feeding mode is active. Pulls each
    /// dweller's origin toward the nearest food, eats food on contact.
    func tickFeeding(now: Date) {
        guard subMode == .feeding else { return }
        for i in dwellers.indices {
            let dweller = dwellers[i]
            let pos = dweller.position(at: now)
            guard let nearest = nearestFood(to: pos) else { continue }
            let dx = nearest.position.x - pos.x
            let dy = nearest.position.y - pos.y
            let dist = (dx * dx + dy * dy).squareRoot()
            if dist < dweller.renderRadius * 0.85 {
                // Eat the food: pet color shifts toward food, body grows.
                foods.removeAll { $0.id == nearest.id }
                hearts.append(Heart(center: nearest.position, color: nearest.color))
                dwellers[i].lastTickle = now
                dwellers[i].colorHistory.append(nearest.color)
                if dwellers[i].colorHistory.count > 6 {
                    dwellers[i].colorHistory.removeFirst()
                }
                dwellers[i].mealsEaten += 1
            } else {
                let step: CGFloat = 1.6
                let dxN = dx / max(dist, 0.001)
                let dyN = dy / max(dist, 0.001)
                dwellers[i].origin.x += dxN * step
                dwellers[i].origin.y += dyN * step
                dwellers[i].amplitudeX = max(20, dwellers[i].amplitudeX * 0.995)
                dwellers[i].amplitudeY = max(15, dwellers[i].amplitudeY * 0.995)
            }
        }
        hearts.removeAll { now.timeIntervalSince($0.startTime) > 1.2 }
    }

    func clearFeeding() {
        foods.removeAll()
        hearts.removeAll()
    }

    private func nearestFood(to point: CGPoint) -> Food? {
        var best: Food?
        var bestDist: CGFloat = .infinity
        for f in foods {
            let dx = f.position.x - point.x
            let dy = f.position.y - point.y
            let d = (dx * dx + dy * dy).squareRoot()
            if d < bestDist {
                bestDist = d
                best = f
            }
        }
        return best
    }
}

struct Heart: Identifiable, Equatable {
    let id = UUID()
    var center: CGPoint
    var color: Color
    var startTime: Date = Date()
    var duration: TimeInterval = 1.2
}

struct SanctuaryView: View {
    @Bindable var state: SanctuaryState
    var onHome: () -> Void = {}
    @State private var tickleTrigger: Int = 0
    @State private var feedTrigger: Int = 0
    @State private var shakeTrigger: Int = 0
    @State private var motion = MotionTracker()
    @State private var lastShakeHandled: Date = .distantPast

    private let foodPalette: [Color] = [
        Color(red: 1.00, green: 0.85, blue: 0.30),
        Color(red: 1.00, green: 0.58, blue: 0.24),
        Color(red: 0.45, green: 0.85, blue: 0.50),
        Color(red: 0.30, green: 0.85, blue: 0.80)
    ]

    @State private var selectedFood: Color = Color(red: 1.00, green: 0.85, blue: 0.30)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.82, green: 0.90, blue: 1.00),
                    Color(red: 0.74, green: 0.83, blue: 0.99),
                    Color(red: 0.90, green: 0.82, blue: 1.00)
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            // Faint sparkle constellation in background
            TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: false)) { timeline in
                Canvas { context, size in
                    let now = timeline.date
                    drawAmbientSparkles(in: &context, size: size, now: now)
                    for food in state.foods {
                        drawFood(food, in: &context, now: now)
                    }
                    for d in state.dwellers {
                        drawDweller(d, in: &context, now: now)
                    }
                    for heart in state.hearts {
                        drawHeart(heart, in: &context, now: now)
                    }
                }
            }
            .contentShape(Rectangle())
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { newSize in
                state.canvasSize = newSize
            }
            .onTapGesture { location in
                let now = Date()
                if state.subMode == .petting {
                    if let hit = state.dwellers.reversed().first(where: { $0.hits(point: location, at: now) }) {
                        state.tickle(id: hit.id)
                        tickleTrigger &+= 1
                    }
                } else {
                    state.dropFood(at: location, color: selectedFood)
                    feedTrigger &+= 1
                }
            }
            .sensoryFeedback(.success, trigger: tickleTrigger)
            .sensoryFeedback(.impact(weight: .light), trigger: feedTrigger)
            .sensoryFeedback(.impact(weight: .heavy), trigger: shakeTrigger)
            .task(id: state.subMode) {
                guard state.subMode == .feeding else { return }
                while !Task.isCancelled, state.subMode == .feeding {
                    try? await Task.sleep(nanoseconds: 33_000_000)
                    state.tickFeeding(now: Date())
                }
            }
            .task {
                motion.start()
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 33_000_000)
                    applyMotion(now: Date())
                }
            }
            .onDisappear { motion.stop() }

            // Top chrome
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    HomeButton(action: onHome)
                    Spacer()
                    SubModePicker(
                        selection: $state.subMode,
                        options: SanctuarySubMode.allCases,
                        labelFor: { $0.title },
                        accent: GameMode.sanctuary.accent
                    )
                    .onChange(of: state.subMode) { _, newValue in
                        if newValue != .feeding { state.clearFeeding() }
                    }
                    Spacer()
                    Button {
                        state.summonRandom()
                    } label: {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 40, height: 40)
                            .glassEffect(.regular.tint(GameMode.sanctuary.accent.opacity(0.7)).interactive(), in: Circle())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)

                Spacer()

                if state.subMode == .feeding {
                    HStack(spacing: 10) {
                        ForEach(Array(foodPalette.enumerated()), id: \.offset) { _, color in
                            Button {
                                selectedFood = color
                            } label: {
                                Circle()
                                    .fill(color)
                                    .frame(width: 30, height: 30)
                                    .overlay(
                                        Circle().stroke(
                                            selectedFood == color ? Color.white : Color.white.opacity(0.35),
                                            lineWidth: selectedFood == color ? 3 : 1
                                        )
                                    )
                                    .shadow(color: color.opacity(0.5), radius: 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: Capsule())
                    .padding(.bottom, 24)
                }
            }

            if state.dwellers.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "bubbles.and.sparkles.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(.white)
                    Text("Your sanctuary awaits")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Tap the wand to summon a creature,\nor brew one in Cauldron")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.90))
                        .multilineTextAlignment(.center)

                    Button {
                        state.summonRandom()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "wand.and.stars")
                            Text("Summon a creature")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .glassEffect(.regular.tint(GameMode.sanctuary.accent.opacity(0.85)).interactive(), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 28)
                        .fill(.black.opacity(0.18))
                )
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28))
                .padding(.horizontal, 32)
            }
        }
    }

    private func drawAmbientSparkles(in context: inout GraphicsContext, size: CGSize, now: Date) {
        let t = now.timeIntervalSinceReferenceDate
        for i in 0..<24 {
            let phase = Double(i) * 0.91
            let xRatio = (sin(phase * 1.7 + 1) + 1) * 0.5
            let yRatio = (cos(phase * 2.3 + 0.4) + 1) * 0.5
            let twinkle = (sin(t * 1.5 + phase) + 1) * 0.5
            let r: CGFloat = CGFloat(1.5 + twinkle * 2)
            let cx = size.width * CGFloat(xRatio)
            let cy = size.height * CGFloat(yRatio)
            context.fill(
                Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                with: .color(.white.opacity(twinkle * 0.6))
            )
        }
    }

    private func drawFood(_ food: Food, in context: inout GraphicsContext, now: Date) {
        let age = now.timeIntervalSince(food.spawnTime)
        let pulse = CGFloat(sin(age * 6)) * 0.15 + 1.0
        let r: CGFloat = 9 * pulse
        let pos = food.position
        // Outer glow
        CanvasPainter.fillCircle(in: &context, center: pos, radius: r * 2.2,
                                 color: food.color.opacity(0.30))
        // Body
        CanvasPainter.fillCircle(in: &context, center: pos, radius: r,
                                 color: food.color.opacity(0.95))
        // Highlight
        CanvasPainter.fillCircle(in: &context,
                                 center: CGPoint(x: pos.x - r * 0.3, y: pos.y - r * 0.35),
                                 radius: r * 0.35,
                                 color: .white.opacity(0.8))
    }

    private func drawHeart(_ heart: Heart, in context: inout GraphicsContext, now: Date) {
        let age = now.timeIntervalSince(heart.startTime)
        guard age < heart.duration else { return }
        let p = age / heart.duration
        let rise = CGFloat(p) * 40
        let opacity = 1.0 - p
        let pos = CGPoint(x: heart.center.x, y: heart.center.y - rise)
        let s: CGFloat = 14
        var path = Path()
        path.move(to: CGPoint(x: pos.x, y: pos.y + s * 0.5))
        path.addCurve(
            to: CGPoint(x: pos.x - s, y: pos.y - s * 0.2),
            control1: CGPoint(x: pos.x - s * 0.5, y: pos.y + s * 0.4),
            control2: CGPoint(x: pos.x - s, y: pos.y + s * 0.1)
        )
        path.addArc(
            center: CGPoint(x: pos.x - s * 0.5, y: pos.y - s * 0.4),
            radius: s * 0.5,
            startAngle: .radians(.pi),
            endAngle: .radians(0),
            clockwise: false
        )
        path.addArc(
            center: CGPoint(x: pos.x + s * 0.5, y: pos.y - s * 0.4),
            radius: s * 0.5,
            startAngle: .radians(.pi),
            endAngle: .radians(0),
            clockwise: false
        )
        path.addCurve(
            to: CGPoint(x: pos.x, y: pos.y + s * 0.5),
            control1: CGPoint(x: pos.x + s, y: pos.y + s * 0.1),
            control2: CGPoint(x: pos.x + s * 0.5, y: pos.y + s * 0.4)
        )
        context.fill(path, with: .color(heart.color.opacity(opacity)))
    }

    private func drawDweller(_ d: SanctuaryDweller, in context: inout GraphicsContext, now: Date) {
        let pos = d.position(at: now)
        let baseR = d.renderRadius
        let sinceTickle = now.timeIntervalSince(d.lastTickle)
        // Pets bounce up briefly on tap or shake.
        let tickleBoost: CGFloat = sinceTickle < 0.7 ? CGFloat(1 - sinceTickle / 0.7) * 0.22 : 0
        let rr = baseR * (1.0 + tickleBoost * 0.3)
        let bounceLift = -tickleBoost * baseR * 0.55

        let petColor = d.displayColor
        let drawCenter = CGPoint(x: pos.x, y: pos.y + bounceLift)

        // Soft drop shadow (anchored to ground, not lifted with pet)
        let shadowW = rr * 1.5 * (1.0 - tickleBoost * 0.25)
        let shadowH = rr * 0.30 * (1.0 - tickleBoost * 0.3)
        let shadowRect = CGRect(x: pos.x - shadowW / 2,
                                y: pos.y + rr * 0.85 - shadowH / 2,
                                width: shadowW, height: shadowH)
        context.fill(Path(ellipseIn: shadowRect),
                     with: .color(.black.opacity(0.18 * (1.0 - tickleBoost * 0.4))))

        // Pet — drawn directly, no bubble container.
        PetPainter.draw(
            species: d.creature.species,
            color: petColor,
            variant: d.variant,
            personality: d.creature.personality,
            at: drawCenter,
            radius: rr,
            in: &context,
            now: now,
            spawnTime: d.spawnTime
        )

        // Growth ring — subtle glow tied to meals eaten
        if d.mealsEaten > 0 {
            let glowR = rr * (1.10 + 0.02 * min(CGFloat(d.mealsEaten), 8))
            let glowRect = CGRect(x: drawCenter.x - glowR, y: drawCenter.y - glowR,
                                  width: glowR * 2, height: glowR * 2)
            context.stroke(Path(ellipseIn: glowRect),
                           with: .color(petColor.opacity(0.30)),
                           style: StrokeStyle(lineWidth: 1.8))
        }

        // Sparkles after tickling
        if sinceTickle < 0.8 {
            let p = sinceTickle / 0.8
            let radius = CGFloat(p) * rr * 1.35
            let opacity = (1 - p) * 0.7
            for i in 0..<6 {
                let angle = Double(i) * (.pi / 3) + d.spawnTime.timeIntervalSinceReferenceDate
                let sx = drawCenter.x + CGFloat(cos(angle)) * radius
                let sy = drawCenter.y + CGFloat(sin(angle)) * radius
                CanvasPainter.fillCircle(in: &context, center: CGPoint(x: sx, y: sy),
                                         radius: 3, color: .white.opacity(opacity))
            }
        }
    }

    /// Called ~30Hz from a recurring Task. Pulls dwellers in the direction
    /// the phone is tilted, and bounces them all on a shake.
    private func applyMotion(now: Date) {
        let tilt = motion.tilt
        let strength: CGFloat = 1.8
        let canvas = state.canvasSize
        guard canvas.width > 0, canvas.height > 0 else { return }

        for i in state.dwellers.indices {
            let r = state.dwellers[i].renderRadius
            state.dwellers[i].origin.x += tilt.width * strength
            state.dwellers[i].origin.y += tilt.height * strength
            state.dwellers[i].origin.x = max(r + 20, min(canvas.width - r - 20, state.dwellers[i].origin.x))
            state.dwellers[i].origin.y = max(r + 100, min(canvas.height - r - 90, state.dwellers[i].origin.y))
        }

        if motion.lastShake > lastShakeHandled {
            lastShakeHandled = motion.lastShake
            for i in state.dwellers.indices {
                state.dwellers[i].lastTickle = now
            }
            shakeTrigger &+= 1
        }
    }
}
