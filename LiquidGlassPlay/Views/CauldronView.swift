import SwiftUI
import UIKit

@Observable
final class CauldronState {
    var ingredients: [Color] = []
    var droplets: [FallingDroplet] = []
    var ripples: [Ripple] = []
    var brewedColor: Color?
    var isBrewing: Bool = false
    var brewStart: Date = .distantPast

    var onBrew: (Color) -> Void = { _ in }

    // Recipe Match sub-mode state
    var subMode: CauldronSubMode = .freeBrew
    var recipeTarget: Color?
    var recipeLastSimilarity: Double?    // 0..1
    var recipeStars: Int = 0
    var recipeAttempts: Int = 0

    var liquidColor: Color {
        guard !ingredients.isEmpty else {
            return Color(red: 0.15, green: 0.10, blue: 0.22)
        }
        var r: Double = 0, g: Double = 0, b: Double = 0
        for c in ingredients {
            let u = UIColor(c)
            var rr: CGFloat = 0, gg: CGFloat = 0, bb: CGFloat = 0, aa: CGFloat = 0
            u.getRed(&rr, green: &gg, blue: &bb, alpha: &aa)
            r += Double(rr); g += Double(gg); b += Double(bb)
        }
        let n = Double(ingredients.count)
        return Color(red: r / n, green: g / n, blue: b / n)
    }

    var liquidLevel: Double {
        min(1.0, 0.22 + Double(ingredients.count) * 0.12)
    }

    func addIngredient(_ color: Color, dropStartY: CGFloat, surfaceY: CGFloat, cauldronCenter: CGPoint) {
        guard !isBrewing, brewedColor == nil else { return }
        ingredients.append(color)
        let jitter = CGFloat.random(in: -10...10)
        let dropX = cauldronCenter.x + jitter
        droplets.append(FallingDroplet(
            startX: dropX,
            startY: dropStartY,
            endY: surfaceY,
            color: color
        ))
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            ripples.append(Ripple(
                center: CGPoint(x: dropX, y: surfaceY),
                color: color,
                maxRadius: 70
            ))
        }
    }

    func cull(now: Date) {
        droplets.removeAll { now.timeIntervalSince($0.startTime) > $0.duration }
        ripples.removeAll { now.timeIntervalSince($0.startTime) > $0.duration }
    }

    func brew() {
        guard ingredients.count >= 2, !isBrewing, brewedColor == nil else { return }
        isBrewing = true
        brewStart = Date()
        let mixed = liquidColor
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            brewedColor = mixed
            isBrewing = false
            ingredients.removeAll()
        }
    }

    func collectBrew() {
        guard let color = brewedColor else { return }
        brewedColor = nil
        if subMode == .recipeMatch {
            evaluateRecipe(brew: color)
        } else {
            onBrew(color)
        }
    }

    // MARK: - Recipe Match

    func newRecipe() {
        recipeTarget = Color(
            red: Double.random(in: 0.25...1.0),
            green: Double.random(in: 0.25...1.0),
            blue: Double.random(in: 0.25...1.0)
        )
        recipeLastSimilarity = nil
        ingredients.removeAll()
        droplets.removeAll()
        ripples.removeAll()
        brewedColor = nil
    }

    private func evaluateRecipe(brew: Color) {
        guard let target = recipeTarget else { return }
        let dist = cauldronColorDistance(brew, target)
        let similarity = max(0, 1 - dist / 1.732)
        recipeLastSimilarity = similarity
        recipeAttempts += 1
        let stars: Int
        switch similarity {
        case 0.92...: stars = 3
        case 0.78..<0.92: stars = 2
        case 0.55..<0.78: stars = 1
        default: stars = 0
        }
        if stars > 0 {
            // Reward: also send the brewed creature to sanctuary
            onBrew(brew)
        }
        recipeStars += stars
    }
}

private func cauldronColorDistance(_ a: Color, _ b: Color) -> Double {
    let ua = UIColor(a), ub = UIColor(b)
    var ra: CGFloat = 0, ga: CGFloat = 0, ba: CGFloat = 0, aa: CGFloat = 0
    var rb: CGFloat = 0, gb: CGFloat = 0, bb: CGFloat = 0, ab: CGFloat = 0
    ua.getRed(&ra, green: &ga, blue: &ba, alpha: &aa)
    ub.getRed(&rb, green: &gb, blue: &bb, alpha: &ab)
    let dr = Double(ra - rb), dg = Double(ga - gb), db = Double(ba - bb)
    return (dr * dr + dg * dg + db * db).squareRoot()
}

struct CauldronView: View {
    @Bindable var state: CauldronState
    var onHome: () -> Void = {}

    @State private var brewTrigger: Int = 0
    @State private var viewSize: CGSize = .zero

    private let palette: [Color] = [
        Color(red: 1.00, green: 0.42, blue: 0.62),
        Color(red: 0.98, green: 0.27, blue: 0.27),
        Color(red: 1.00, green: 0.58, blue: 0.24),
        Color(red: 1.00, green: 0.85, blue: 0.30),
        Color(red: 0.45, green: 0.85, blue: 0.50),
        Color(red: 0.30, green: 0.85, blue: 0.80),
        Color(red: 0.36, green: 0.66, blue: 0.98),
        Color(red: 0.68, green: 0.42, blue: 0.95)
    ]

    private func cauldronCenter(for size: CGSize) -> CGPoint {
        CGPoint(x: size.width / 2, y: size.height * 0.42)
    }
    private func cauldronSize(for size: CGSize) -> CGSize {
        CGSize(width: min(size.width * 0.82, 360), height: 210)
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.04, blue: 0.12),
                    Color(red: 0.14, green: 0.08, blue: 0.24)
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    let center = cauldronCenter(for: size)
                    let bowl = cauldronSize(for: size)
                    drawScene(in: &context, center: center, bowlSize: bowl, now: timeline.date)
                }
            }
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { newSize in
                viewSize = newSize
            }

            // Top chrome
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    HomeButton(action: onHome)
                    Spacer()
                    SubModePicker(
                        selection: $state.subMode,
                        options: CauldronSubMode.allCases,
                        labelFor: { $0.title },
                        accent: GameMode.cauldron.accent
                    )
                    .onChange(of: state.subMode) { _, newValue in
                        if newValue == .recipeMatch && state.recipeTarget == nil {
                            state.newRecipe()
                        }
                    }
                    Spacer().frame(width: 40)
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)

                if state.subMode == .recipeMatch {
                    RecipeHUD(state: state)
                        .padding(.horizontal, 18)
                }

                Spacer()
            }

            VStack {
                Spacer()
                if state.brewedColor != nil {
                    Text(state.subMode == .recipeMatch ? "Tap to evaluate your brew" : "Tap your potion to save the creature")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.bottom, 100)
                } else {
                    VStack(spacing: 12) {
                        Text(ingredientStatusText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))

                        if state.ingredients.count >= 2 && !state.isBrewing {
                            BrewButton(tint: state.liquidColor) {
                                state.brew()
                                brewTrigger &+= 1
                            }
                        }

                        ingredientStrip
                    }
                    .padding(.bottom, 100)
                }
            }

            // Collectible potion overlay
            if let color = state.brewedColor {
                let center = cauldronCenter(for: viewSize)
                let bowl = cauldronSize(for: viewSize)
                BrewedPotion(color: color) {
                    state.collectBrew()
                }
                .position(x: center.x, y: center.y - bowl.height * 0.7)
                .transition(.scale(scale: 0.2).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.7), value: state.brewedColor)
        .sensoryFeedback(.impact(weight: .medium), trigger: brewTrigger)
    }

    private var ingredientStatusText: String {
        switch state.ingredients.count {
        case 0: return "Tap ingredients to begin brewing"
        case 1: return "Add at least one more ingredient"
        default: return "\(state.ingredients.count) ingredients ready"
        }
    }

    private var ingredientStrip: some View {
        HStack(spacing: 8) {
            ForEach(Array(palette.enumerated()), id: \.offset) { _, color in
                Button {
                    let center = cauldronCenter(for: viewSize)
                    let bowl = cauldronSize(for: viewSize)
                    let surfaceY = center.y - bowl.height * 0.42
                    let startY = surfaceY - 220
                    state.addIngredient(color, dropStartY: startY, surfaceY: surfaceY, cauldronCenter: center)
                } label: {
                    Circle()
                        .fill(color)
                        .frame(width: 30, height: 30)
                        .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 1))
                        .shadow(color: color.opacity(0.5), radius: 4)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: Capsule())
    }

    private func drawScene(in context: inout GraphicsContext, center cauldronCenter: CGPoint, bowlSize cauldronSize: CGSize, now: Date) {
        state.cull(now: now)

        let bowlW = cauldronSize.width
        let bowlH = cauldronSize.height
        let bowlRect = CGRect(
            x: cauldronCenter.x - bowlW / 2,
            y: cauldronCenter.y - bowlH / 2,
            width: bowlW, height: bowlH
        )
        let bowlPath = Path(ellipseIn: bowlRect)

        // Ground shadow
        let shadow = CGRect(
            x: cauldronCenter.x - bowlW * 0.55,
            y: cauldronCenter.y + bowlH * 0.42,
            width: bowlW * 1.1, height: bowlH * 0.22
        )
        context.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.45)))

        // Brewing shake offset
        let brewShake: CGFloat = state.isBrewing
            ? CGFloat(sin(now.timeIntervalSince(state.brewStart) * 30)) * 2.5
            : 0

        // Translated bowl
        context.translateBy(x: brewShake, y: 0)

        // Bowl body — dark glass
        context.fill(bowlPath, with: .color(Color(red: 0.08, green: 0.06, blue: 0.15).opacity(0.92)))
        // Outer rim highlight
        context.stroke(bowlPath, with: .color(.white.opacity(0.18)),
                       style: StrokeStyle(lineWidth: 1.5))

        // Liquid layer (clipped to bowl)
        context.drawLayer { layer in
            layer.clip(to: bowlPath)
            let level = state.liquidLevel
            let liquidH = bowlH * 0.78 * level
            let liquidY = cauldronCenter.y + bowlH * 0.4 - liquidH

            // Body
            let bodyRect = CGRect(
                x: bowlRect.minX,
                y: liquidY,
                width: bowlW,
                height: cauldronCenter.y + bowlH * 0.5 - liquidY
            )
            layer.fill(Path(bodyRect), with: .color(state.liquidColor.opacity(0.95)))

            // Surface ellipse
            let surfaceRect = CGRect(
                x: bowlRect.minX + bowlW * 0.03,
                y: liquidY - 10,
                width: bowlW * 0.94,
                height: 20
            )
            layer.fill(Path(ellipseIn: surfaceRect),
                       with: .color(state.liquidColor.opacity(1.0)))
            let surfaceHL = CGRect(
                x: surfaceRect.minX + surfaceRect.width * 0.15,
                y: surfaceRect.minY,
                width: surfaceRect.width * 0.7,
                height: surfaceRect.height * 0.4
            )
            layer.fill(Path(ellipseIn: surfaceHL), with: .color(.white.opacity(0.45)))

            // Ripples on the surface
            for ripple in state.ripples {
                let p = ripple.progress(at: now)
                let r = ripple.maxRadius * CGFloat(p)
                let rrect = CGRect(
                    x: ripple.center.x - r,
                    y: liquidY - r * 0.22,
                    width: r * 2,
                    height: r * 0.44
                )
                layer.stroke(
                    Path(ellipseIn: rrect),
                    with: .color(.white.opacity((1 - p) * 0.7)),
                    style: StrokeStyle(lineWidth: 1.5)
                )
            }

            // Brewing turbulence — circular swirls
            if state.isBrewing {
                let t = now.timeIntervalSince(state.brewStart)
                for i in 0..<4 {
                    let phase = Double(i) * 0.5 + t * 4
                    let cx = cauldronCenter.x + CGFloat(sin(phase)) * bowlW * 0.2
                    let cy = liquidY + CGFloat(cos(phase * 1.3)) * 15 + bowlH * 0.1
                    let rr = bowlW * 0.04 * CGFloat(1 + sin(phase * 2))
                    layer.fill(
                        Path(ellipseIn: CGRect(x: cx - rr, y: cy - rr, width: rr * 2, height: rr * 2)),
                        with: .color(.white.opacity(0.4))
                    )
                }
            }
        }

        // Glass rim — top arc with highlight
        let rimTop = CGRect(
            x: bowlRect.minX,
            y: bowlRect.minY - 6,
            width: bowlRect.width,
            height: 18
        )
        context.fill(Path(ellipseIn: rimTop),
                     with: .color(Color(red: 0.12, green: 0.10, blue: 0.20).opacity(0.92)))
        let rimHL = CGRect(
            x: rimTop.minX + rimTop.width * 0.18,
            y: rimTop.minY + 1,
            width: rimTop.width * 0.64,
            height: 5
        )
        context.fill(Path(ellipseIn: rimHL), with: .color(.white.opacity(0.45)))

        // Reset translation
        context.translateBy(x: -brewShake, y: 0)

        // Falling droplets (unclipped, above the bowl)
        for droplet in state.droplets {
            let p = droplet.progress(at: now)
            let y = droplet.startY + (droplet.endY - droplet.startY) * CGFloat(p)
            // Squish vertically as it falls (elongates)
            let stretch: CGFloat = 1.0 + CGFloat(p) * 0.6
            let r: CGFloat = 9
            let rect = CGRect(
                x: droplet.startX - r,
                y: y - r * stretch,
                width: r * 2,
                height: r * 2 * stretch
            )
            context.fill(Path(ellipseIn: rect), with: .color(droplet.color.opacity(0.9)))
            // Small highlight
            let hlRect = CGRect(
                x: droplet.startX - r * 0.4,
                y: y - r * stretch * 0.7,
                width: r * 0.5,
                height: r * 0.4
            )
            context.fill(Path(ellipseIn: hlRect), with: .color(.white.opacity(0.7)))
        }

        // Sparkles during brewing
        if state.isBrewing {
            let t = now.timeIntervalSince(state.brewStart)
            for i in 0..<8 {
                let phase = Double(i) * 0.7 + t * 2.5
                let sparkR: CGFloat = 3
                let sx = cauldronCenter.x + CGFloat(cos(phase)) * bowlW * 0.55
                let sy = cauldronCenter.y - bowlH * 0.3 + CGFloat(sin(phase * 1.5)) * 25
                let opacity = (sin(phase * 3) + 1) * 0.5 * 0.85
                context.fill(
                    Path(ellipseIn: CGRect(x: sx - sparkR, y: sy - sparkR,
                                            width: sparkR * 2, height: sparkR * 2)),
                    with: .color(.white.opacity(opacity))
                )
            }
        }
    }
}

private struct BrewButton: View {
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                Text("Brew")
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .glassEffect(.regular.tint(tint.opacity(0.55)).interactive(), in: Capsule())
            .shadow(color: tint.opacity(0.5), radius: 10)
        }
        .buttonStyle(.plain)
    }
}

private struct RecipeHUD: View {
    @Bindable var state: CauldronState

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Target potion")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    Text("Attempt \(state.recipeAttempts + 1)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                }

                if let target = state.recipeTarget {
                    Circle()
                        .fill(target)
                        .frame(width: 34, height: 34)
                        .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 1.5))
                        .shadow(color: target.opacity(0.6), radius: 6)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("Stars")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill").foregroundStyle(.yellow)
                        Text("\(state.recipeStars)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                    }
                }

                Button {
                    state.newRecipe()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .glassEffect(.regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .glassEffect(.regular, in: Capsule())

            if let sim = state.recipeLastSimilarity {
                Text(feedback(for: sim))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassEffect(.regular.tint(simTint(sim).opacity(0.7)).interactive(), in: Capsule())
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: state.recipeLastSimilarity)
    }

    private func feedback(for sim: Double) -> String {
        switch sim {
        case 0.92...: return "Perfect potion!  ✨"
        case 0.78..<0.92: return "Very close — a touch more"
        case 0.55..<0.78: return "Getting warmer"
        default: return "Way off — try again"
        }
    }

    private func simTint(_ sim: Double) -> Color {
        switch sim {
        case 0.78...: return .green
        case 0.55..<0.78: return .orange
        default: return .red
        }
    }
}

private struct BrewedPotion: View {
    let color: Color
    let onTap: () -> Void

    @State private var pulse: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.22))
                .frame(width: 130, height: 130)

            Circle()
                .stroke(.white.opacity(0.7), lineWidth: 1.5)
                .frame(width: 110, height: 110)

            Circle()
                .fill(color)
                .frame(width: 64, height: 64)
                .overlay(
                    HStack(spacing: 14) {
                        eye
                        eye
                    }
                    .offset(y: -2)
                )
                .overlay(
                    Capsule()
                        .stroke(.black.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 16, height: 6)
                        .offset(y: 12)
                )
                .shadow(color: color.opacity(0.7), radius: 14)
        }
        .scaleEffect(pulse ? 1.05 : 1.0)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .onTapGesture { onTap() }
    }

    private var eye: some View {
        Circle()
            .fill(.white)
            .frame(width: 14, height: 14)
            .overlay(
                Circle().fill(.black.opacity(0.85)).frame(width: 7, height: 7)
            )
    }
}
