import SwiftUI

enum CanvasPainter {
    static let popDuration: TimeInterval = 0.45

    static func draw(state: DrawingState, in context: inout GraphicsContext, now: Date) {
        for item in state.items {
            switch item {
            case .splat(let s): drawSplat(s, in: &context, now: now)
            case .smear(let s): drawSmear(s, in: &context)
            }
        }
        if let s = state.currentSmear {
            drawSmear(s, in: &context)
        }
        for bubble in state.bubbles {
            drawBubble(bubble, in: &context, now: now)
        }
    }

    static func drawBubble(_ bubble: Bubble, in context: inout GraphicsContext, now: Date) {
        let pos = bubble.position(at: now)
        let r = bubble.radius

        // Spawn pop-in: scale from 0 → 1 in first 0.4s
        let age = now.timeIntervalSince(bubble.spawnTime)
        let popProgress = min(1.0, max(0, age / 0.4))
        let scale = easeOutBack(CGFloat(popProgress))
        let rr = r * scale
        guard rr > 1 else { return }

        // Soft outer glow
        fillCircle(in: &context, center: pos, radius: rr * 1.18, color: bubble.color.opacity(0.18))

        // Translucent body
        fillCircle(in: &context, center: pos, radius: rr, color: bubble.color.opacity(0.16))

        // Rim
        let rimRect = CGRect(x: pos.x - rr, y: pos.y - rr, width: rr * 2, height: rr * 2)
        context.stroke(
            Path(ellipseIn: rimRect),
            with: .color(.white.opacity(0.55)),
            style: StrokeStyle(lineWidth: 1.5)
        )

        // Top-left glossy highlight
        let hlRect = CGRect(x: pos.x - rr * 0.55, y: pos.y - rr * 0.85,
                            width: rr * 0.7, height: rr * 0.4)
        context.fill(Path(ellipseIn: hlRect), with: .color(.white.opacity(0.75)))

        // Bottom-right small highlight
        let hl2Rect = CGRect(x: pos.x + rr * 0.25, y: pos.y + rr * 0.35,
                             width: rr * 0.2, height: rr * 0.1)
        context.fill(Path(ellipseIn: hl2Rect), with: .color(.white.opacity(0.45)))

        // Creature body
        let bodyR = rr * 0.5
        let bodyCenter = CGPoint(x: pos.x, y: pos.y + rr * 0.08)
        fillCircle(in: &context, center: bodyCenter, radius: bodyR * 1.15,
                   color: bubble.color.opacity(0.35))
        fillCircle(in: &context, center: bodyCenter, radius: bodyR,
                   color: bubble.color.opacity(0.95))

        // Subtle body shine
        let bodyHl = CGRect(x: bodyCenter.x - bodyR * 0.45, y: bodyCenter.y - bodyR * 0.7,
                            width: bodyR * 0.7, height: bodyR * 0.4)
        context.fill(Path(ellipseIn: bodyHl), with: .color(.white.opacity(0.45)))

        // Eyes
        let eyeR = rr * 0.11
        let eyeY = bodyCenter.y - rr * 0.05
        let leftEye = CGPoint(x: bodyCenter.x - rr * 0.18, y: eyeY)
        let rightEye = CGPoint(x: bodyCenter.x + rr * 0.18, y: eyeY)
        fillCircle(in: &context, center: leftEye, radius: eyeR, color: .white)
        fillCircle(in: &context, center: rightEye, radius: eyeR, color: .white)

        // Pupils — drift slightly with the wobble so they "look around"
        let pupilOffset = CGFloat(sin((age + bubble.driftPhase) * 0.8)) * (eyeR * 0.35)
        let pupilR = eyeR * 0.55
        fillCircle(in: &context, center: CGPoint(x: leftEye.x + pupilOffset, y: leftEye.y),
                   radius: pupilR, color: .black.opacity(0.85))
        fillCircle(in: &context, center: CGPoint(x: rightEye.x + pupilOffset, y: rightEye.y),
                   radius: pupilR, color: .black.opacity(0.85))

        // Tiny mouth — smile
        var smile = Path()
        let smileY = bodyCenter.y + rr * 0.18
        smile.move(to: CGPoint(x: bodyCenter.x - rr * 0.14, y: smileY))
        smile.addQuadCurve(
            to: CGPoint(x: bodyCenter.x + rr * 0.14, y: smileY),
            control: CGPoint(x: bodyCenter.x, y: smileY + rr * 0.12)
        )
        context.stroke(
            smile,
            with: .color(.black.opacity(0.7)),
            style: StrokeStyle(lineWidth: max(1.5, rr * 0.045), lineCap: .round)
        )
    }

    static func drawSplat(_ splat: Splat, in context: inout GraphicsContext, now: Date) {
        let age = now.timeIntervalSince(splat.createdAt)
        let popProgress = min(1.0, max(0, age / popDuration))
        let scale = easeOutBack(CGFloat(popProgress))
        let mainR = splat.mainRadius * scale

        fillCircle(in: &context, center: splat.center, radius: mainR * 1.4,
                   color: splat.color.opacity(0.22))

        for sat in splat.satellites {
            fillCircle(in: &context, center: sat.center,
                       radius: sat.radius * scale * 1.4,
                       color: splat.color.opacity(0.18))
        }

        for drip in splat.drips {
            let dripAge = age - drip.startDelay
            guard dripAge > 0 else { continue }
            let dripProgress = min(1.0, dripAge / drip.growthDuration)
            let eased = easeOutCubic(CGFloat(dripProgress))
            let dripStart = CGPoint(
                x: splat.center.x + drip.startOffset.dx * scale,
                y: splat.center.y + drip.startOffset.dy * scale
            )
            let length = drip.length * eased
            let path = teardropPath(
                from: dripStart,
                length: length,
                width: drip.width * (0.7 + 0.3 * scale)
            )
            context.fill(path, with: .color(splat.color.opacity(0.88)))

            // Trailing bead
            let beadCenter = CGPoint(x: dripStart.x, y: dripStart.y + length)
            let beadRadius = drip.width * 0.55
            fillCircle(in: &context, center: beadCenter, radius: beadRadius,
                       color: splat.color.opacity(0.92))
            fillCircle(in: &context,
                       center: CGPoint(x: beadCenter.x - beadRadius * 0.3,
                                       y: beadCenter.y - beadRadius * 0.35),
                       radius: beadRadius * 0.32,
                       color: .white.opacity(0.7))
        }

        fillCircle(in: &context, center: splat.center, radius: mainR,
                   color: splat.color.opacity(0.95))

        for sat in splat.satellites {
            fillCircle(in: &context, center: sat.center,
                       radius: sat.radius * scale,
                       color: splat.color.opacity(0.92))
        }

        let hlRect = CGRect(
            x: splat.center.x - mainR * 0.55,
            y: splat.center.y - mainR * 0.82,
            width: mainR * 1.1,
            height: mainR * 0.55
        )
        context.fill(Path(ellipseIn: hlRect), with: .color(.white.opacity(0.5)))

        fillCircle(in: &context,
                   center: CGPoint(x: splat.center.x - mainR * 0.25,
                                   y: splat.center.y - mainR * 0.55),
                   radius: mainR * 0.14,
                   color: .white.opacity(0.9))

        if age < 0.5 {
            let ringProgress = age / 0.5
            let ringRadius = splat.mainRadius * (1.4 + CGFloat(ringProgress) * 1.6)
            let ringOpacity = (1.0 - ringProgress) * 0.55
            let ringRect = CGRect(
                x: splat.center.x - ringRadius,
                y: splat.center.y - ringRadius,
                width: ringRadius * 2,
                height: ringRadius * 2
            )
            context.stroke(
                Path(ellipseIn: ringRect),
                with: .color(splat.color.opacity(ringOpacity)),
                style: StrokeStyle(lineWidth: 2)
            )
        }
    }

    static func drawSmear(_ smear: Smear, in context: inout GraphicsContext) {
        guard !smear.points.isEmpty else { return }
        var path = Path()
        path.move(to: smear.points[0])
        for p in smear.points.dropFirst() {
            path.addLine(to: p)
        }

        context.stroke(path,
                       with: .color(smear.color.opacity(0.30)),
                       style: StrokeStyle(lineWidth: smear.width * 1.45, lineCap: .round, lineJoin: .round))
        context.stroke(path,
                       with: .color(smear.color.opacity(0.88)),
                       style: StrokeStyle(lineWidth: smear.width, lineCap: .round, lineJoin: .round))
        context.stroke(path,
                       with: .color(.white.opacity(0.42)),
                       style: StrokeStyle(lineWidth: smear.width * 0.30, lineCap: .round, lineJoin: .round))
        context.stroke(path,
                       with: .color(.white.opacity(0.70)),
                       style: StrokeStyle(lineWidth: smear.width * 0.10, lineCap: .round, lineJoin: .round))
    }

    // MARK: - Helpers

    static func fillCircle(in context: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        guard radius > 0 else { return }
        let rect = CGRect(x: center.x - radius, y: center.y - radius,
                          width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: rect), with: .color(color))
    }

    static func teardropPath(from start: CGPoint, length: CGFloat, width: CGFloat) -> Path {
        guard length > 0.5 else { return Path() }
        var p = Path()
        let halfW = width / 2
        let tipY = start.y + length
        let bulgeY = start.y + length * 0.4
        p.move(to: CGPoint(x: start.x - halfW, y: start.y))
        p.addQuadCurve(
            to: CGPoint(x: start.x + halfW, y: start.y),
            control: CGPoint(x: start.x, y: start.y - halfW * 0.45)
        )
        p.addQuadCurve(
            to: CGPoint(x: start.x, y: tipY),
            control: CGPoint(x: start.x + halfW * 1.25, y: bulgeY)
        )
        p.addQuadCurve(
            to: CGPoint(x: start.x - halfW, y: start.y),
            control: CGPoint(x: start.x - halfW * 1.25, y: bulgeY)
        )
        p.closeSubpath()
        return p
    }

    static func easeOutBack(_ x: CGFloat) -> CGFloat {
        let c1: CGFloat = 1.70158
        let c3 = c1 + 1
        let p = x - 1
        return 1 + c3 * p * p * p + c1 * p * p
    }

    static func easeOutCubic(_ x: CGFloat) -> CGFloat {
        let p = 1 - x
        return 1 - p * p * p
    }
}
