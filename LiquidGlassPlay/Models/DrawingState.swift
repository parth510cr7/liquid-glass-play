import SwiftUI
import UIKit

@Observable
final class DrawingState {
    var items: [CanvasItem] = []
    var currentSmear: Smear?
    var bubbles: [Bubble] = []

    var brushWidth: CGFloat = 28
    var colorA: Color = Color(red: 1.00, green: 0.42, blue: 0.62)
    var colorB: Color = Color(red: 0.36, green: 0.66, blue: 0.98)
    var mixAmount: Double = 0.5

    var canvasSize: CGSize = .zero

    var onBubbleEscape: (Bubble) -> Void = { _ in }

    // Color Match sub-mode state
    var subMode: PlaygroundSubMode = .freePaint
    var matchTarget: Color?
    var matchTargetCenter: CGPoint = .zero
    var matchRound: Int = 0
    var matchTotalRounds: Int = 5
    var matchScore: Int = 0
    var matchGameOver: Bool = false
    var matchLastResult: Int?       // stars earned last round (0..3)
    var matchLastEvaluatedAt: Date = .distantPast

    var brushColor: Color { Color.mix(colorA, colorB, t: mixAmount) }

    var isEmpty: Bool { items.isEmpty && currentSmear == nil && bubbles.isEmpty }

    var hasActiveAnimation: Bool {
        let now = Date()
        let freshSplat = items.contains { item in
            if case .splat(let s) = item {
                return now.timeIntervalSince(s.createdAt) < s.totalAnimationDuration
            }
            return false
        }
        return freshSplat || !bubbles.isEmpty
    }

    func dropSplat(at point: CGPoint) {
        let newSplat = Splat.make(at: point, color: brushColor, size: brushWidth * 1.4)
        if subMode == .colorMatch {
            evaluateMatchSplat(color: brushColor, at: point)
        }

        // If this splat lands near a splat of a noticeably different color, birth a bubble.
        for case .splat(let existing) in items {
            let dx = existing.center.x - point.x
            let dy = existing.center.y - point.y
            let dist = (dx * dx + dy * dy).squareRoot()
            let proximity = (existing.mainRadius + newSplat.mainRadius) * 1.4
            if dist < proximity, colorDistance(existing.color, newSplat.color) > 0.35 {
                let mid = CGPoint(x: (existing.center.x + point.x) / 2,
                                  y: (existing.center.y + point.y) / 2)
                let mixed = Color.mix(existing.color, newSplat.color, t: 0.5)
                let bubbleR = min(60, max(28, (existing.mainRadius + newSplat.mainRadius) * 0.7))
                bubbles.append(Bubble.make(at: mid, color: mixed, radius: bubbleR))
                break
            }
        }

        items.append(.splat(newSplat))
        cullOffscreenBubbles()
    }

    func popBubble(_ bubble: Bubble, at point: CGPoint) {
        bubbles.removeAll { $0.id == bubble.id }
        // Burst: a small splat in the bubble's color where it popped.
        items.append(.splat(.make(at: point, color: bubble.color, size: bubble.radius * 0.45)))
    }

    func cullOffscreenBubbles() {
        guard canvasSize.height > 0 else { return }
        let now = Date()
        let escaped = bubbles.filter { $0.position(at: now).y < -$0.radius * 2 }
        if !escaped.isEmpty {
            bubbles.removeAll { b in escaped.contains { $0.id == b.id } }
            for b in escaped { onBubbleEscape(b) }
        }
    }

    func bubbleHit(at point: CGPoint) -> Bubble? {
        let now = Date()
        return bubbles.reversed().first { $0.hits(point: point, at: now) }
    }

    func beginSmear(at point: CGPoint) {
        currentSmear = Smear(points: [point], color: brushColor, width: brushWidth)
    }

    func extendSmear(to point: CGPoint) {
        guard var s = currentSmear else { return }
        s.points.append(point)
        currentSmear = s
    }

    func endSmear() {
        if let s = currentSmear, s.points.count > 1 {
            items.append(.smear(s))
        }
        currentSmear = nil
    }

    func cancelSmear() { currentSmear = nil }

    func undo() {
        guard !items.isEmpty else { return }
        items.removeLast()
    }

    func clear() {
        items.removeAll()
        currentSmear = nil
        bubbles.removeAll()
    }

    // MARK: - Color Match game

    func startColorMatch() {
        matchScore = 0
        matchRound = 0
        matchGameOver = false
        matchLastResult = nil
        items.removeAll()
        bubbles.removeAll()
        currentSmear = nil
        startNextMatchRound()
    }

    func ensureColorMatchStarted() {
        guard subMode == .colorMatch else { return }
        guard !matchGameOver else { return }
        guard matchTarget == nil else { return }
        guard canvasSize.width > 0, canvasSize.height > 0 else { return }
        startNextMatchRound()
    }

    func startNextMatchRound() {
        guard canvasSize.width > 0, canvasSize.height > 0 else { return }
        matchTarget = Color(
            red: Double.random(in: 0.2...1.0),
            green: Double.random(in: 0.2...1.0),
            blue: Double.random(in: 0.2...1.0)
        )
        matchTargetCenter = CGPoint(
            x: CGFloat.random(in: canvasSize.width * 0.20...canvasSize.width * 0.80),
            y: CGFloat.random(in: canvasSize.height * 0.25...canvasSize.height * 0.70)
        )
    }

    private func evaluateMatchSplat(color: Color, at point: CGPoint) {
        guard let target = matchTarget, !matchGameOver else { return }
        let dx = matchTargetCenter.x - point.x
        let dy = matchTargetCenter.y - point.y
        let dist = (dx * dx + dy * dy).squareRoot()
        guard dist < 90 else { return }

        let similarity = max(0, 1 - colorDistance(color, target) / 1.732)
        let stars: Int
        switch similarity {
        case 0.88...: stars = 3
        case 0.70..<0.88: stars = 2
        case 0.45..<0.70: stars = 1
        default: stars = 0
        }
        matchScore += stars
        matchLastResult = stars
        matchLastEvaluatedAt = Date()
        matchRound += 1
        if matchRound >= matchTotalRounds {
            matchGameOver = true
            matchTarget = nil
        } else {
            startNextMatchRound()
        }
    }

    func rainColors() {
        guard canvasSize.width > 0, canvasSize.height > 0 else { return }
        let palette: [Color] = [
            Color(red: 1.00, green: 0.42, blue: 0.62),
            Color(red: 0.98, green: 0.27, blue: 0.27),
            Color(red: 1.00, green: 0.58, blue: 0.24),
            Color(red: 1.00, green: 0.85, blue: 0.30),
            Color(red: 0.45, green: 0.85, blue: 0.50),
            Color(red: 0.30, green: 0.85, blue: 0.80),
            Color(red: 0.36, green: 0.66, blue: 0.98),
            Color(red: 0.68, green: 0.42, blue: 0.95)
        ]
        let size = canvasSize
        Task { @MainActor in
            let count = Int.random(in: 7...10)
            for _ in 0..<count {
                let p = CGPoint(
                    x: CGFloat.random(in: size.width * 0.12...size.width * 0.88),
                    y: CGFloat.random(in: size.height * 0.18...size.height * 0.82)
                )
                let color = palette.randomElement() ?? brushColor
                let radius = CGFloat.random(in: 26...52)
                items.append(.splat(.make(at: p, color: color, size: radius)))
                try? await Task.sleep(nanoseconds: 95_000_000)
            }
        }
    }
}

private func colorDistance(_ a: Color, _ b: Color) -> Double {
    let ua = UIColor(a), ub = UIColor(b)
    var ra: CGFloat = 0, ga: CGFloat = 0, ba: CGFloat = 0, aa: CGFloat = 0
    var rb: CGFloat = 0, gb: CGFloat = 0, bb: CGFloat = 0, ab: CGFloat = 0
    ua.getRed(&ra, green: &ga, blue: &ba, alpha: &aa)
    ub.getRed(&rb, green: &gb, blue: &bb, alpha: &ab)
    let dr = Double(ra - rb), dg = Double(ga - gb), db = Double(ba - bb)
    return (dr * dr + dg * dg + db * db).squareRoot()
}

extension Color {
    static func average(_ colors: [Color]) -> Color {
        guard !colors.isEmpty else { return .gray }
        var r: Double = 0, g: Double = 0, b: Double = 0
        for c in colors {
            let u = UIColor(c)
            var rr: CGFloat = 0, gg: CGFloat = 0, bb: CGFloat = 0, aa: CGFloat = 0
            u.getRed(&rr, green: &gg, blue: &bb, alpha: &aa)
            r += Double(rr); g += Double(gg); b += Double(bb)
        }
        let n = Double(colors.count)
        return Color(red: r / n, green: g / n, blue: b / n)
    }

    static func mix(_ a: Color, _ b: Color, t: Double) -> Color {
        let ua = UIColor(a)
        let ub = UIColor(b)
        var ra: CGFloat = 0, ga: CGFloat = 0, ba: CGFloat = 0, aa: CGFloat = 0
        var rb: CGFloat = 0, gb: CGFloat = 0, bb: CGFloat = 0, ab: CGFloat = 0
        ua.getRed(&ra, green: &ga, blue: &ba, alpha: &aa)
        ub.getRed(&rb, green: &gb, blue: &bb, alpha: &ab)
        let tt = CGFloat(max(0, min(1, t)))
        return Color(
            red: Double(ra + (rb - ra) * tt),
            green: Double(ga + (gb - ga) * tt),
            blue: Double(ba + (bb - ba) * tt),
            opacity: Double(aa + (ab - aa) * tt)
        )
    }
}
