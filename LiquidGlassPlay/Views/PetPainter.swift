import SwiftUI
import UIKit

/// Per-species rendering for sanctuary dwellers. Pets are drawn glass-style:
/// translucent body with a bright rim and inner highlight. When a matching
/// asset is present in the asset catalog (e.g. "pet-dog-golden") it's drawn
/// in place of the Canvas paths.
enum PetPainter {
    static func draw(species: CreatureSpecies,
                     color: Color,
                     variant: Int,
                     personality: UInt32,
                     at center: CGPoint,
                     radius: CGFloat,
                     in context: inout GraphicsContext,
                     now: Date,
                     spawnTime: Date) {
        // If the user added a glass illustration for this species+variant, use it.
        let assetName = self.assetName(for: species, variant: variant)
        if UIImage(named: assetName) != nil {
            drawAssetImage(named: assetName, at: center, radius: radius, in: &context)
            return
        }
        // Otherwise fall back to procedural Canvas drawing.
        let age = now.timeIntervalSince(spawnTime)
        switch species {
        case .blob: drawBlob(color: color, variant: variant, at: center, radius: radius, age: age, personality: personality, in: &context)
        case .dog:  drawDog(color: color, variant: variant, at: center, radius: radius, age: age, personality: personality, in: &context)
        case .cat:  drawCat(color: color, variant: variant, at: center, radius: radius, age: age, personality: personality, in: &context)
        case .bird: drawBird(color: color, variant: variant, at: center, radius: radius, age: age, personality: personality, in: &context)
        }
    }

    /// Maps a species+variant pair to an asset catalog name. Match this when
    /// adding images to Assets.xcassets.
    static func assetName(for species: CreatureSpecies, variant: Int) -> String {
        let leaf: String
        switch species {
        case .dog:
            switch variant {
            case 0:  leaf = "golden"
            case 1:  leaf = "corgi"
            default: leaf = "dachshund"
            }
        case .cat:
            switch variant {
            case 0:  leaf = "tabby"
            case 1:  leaf = "persian"
            default: leaf = "sphynx"
            }
        case .bird:
            switch variant {
            case 0:  leaf = "owl"
            case 1:  leaf = "hummingbird"
            default: leaf = "cardinal"
            }
        case .blob:
            leaf = "blob\(variant)"
        }
        return "pet-\(species.rawValue)-\(leaf)"
    }

    private static func drawAssetImage(named: String, at center: CGPoint, radius: CGFloat, in context: inout GraphicsContext) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius,
                          width: radius * 2, height: radius * 2)
        context.draw(Image(named), in: rect)
    }

    // MARK: - Glass-fill helpers

    /// Translucent body fill + rim highlight + top glass shine. Used by all species.
    private static func fillGlassShape(_ path: Path, color: Color, in context: inout GraphicsContext) {
        context.fill(path, with: .color(color.opacity(0.72)))
        context.stroke(path, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.3))
    }

    private static func fillGlassEllipse(_ rect: CGRect, color: Color, in context: inout GraphicsContext) {
        let p = Path(ellipseIn: rect)
        context.fill(p, with: .color(color.opacity(0.72)))
        context.stroke(p, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.3))
        // Top shine
        let shineRect = CGRect(
            x: rect.minX + rect.width * 0.18,
            y: rect.minY + rect.height * 0.06,
            width: rect.width * 0.55,
            height: rect.height * 0.30
        )
        context.fill(Path(ellipseIn: shineRect), with: .color(.white.opacity(0.50)))
    }

    // MARK: - Blob

    static func drawBlob(color: Color, variant: Int, at center: CGPoint, radius r: CGFloat, age: TimeInterval, personality: UInt32, in context: inout GraphicsContext) {
        let bodyRect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        fillGlassEllipse(bodyRect, color: color, in: &context)

        // Variant 1 = a small antenna sparkle
        if variant == 1 {
            CanvasPainter.fillCircle(in: &context,
                                     center: CGPoint(x: center.x, y: center.y - r * 1.05),
                                     radius: r * 0.10,
                                     color: .white.opacity(0.85))
        }
        // Variant 2 = two side bumps (ears)
        if variant == 2 {
            for side in [-1.0, 1.0] {
                CanvasPainter.fillCircle(in: &context,
                                         center: CGPoint(x: center.x + CGFloat(side) * r * 0.85, y: center.y - r * 0.55),
                                         radius: r * 0.25,
                                         color: color.opacity(0.7))
            }
        }

        drawEyes(at: center, radius: r, age: age, personality: personality, eyeSpacing: 0.32, eyeY: -0.10, eyeR: 0.18, in: &context)
        drawSmile(at: center, radius: r, smileY: 0.20, halfWidth: 0.22, depth: 0.18, lineW: 0.07, in: &context)
    }

    // MARK: - Dog

    static func drawDog(color: Color, variant: Int, at center: CGPoint, radius r: CGFloat, age: TimeInterval, personality: UInt32, in context: inout GraphicsContext) {
        // Body
        let bodyRect = CGRect(x: center.x - r * 0.85, y: center.y - r * 0.05,
                              width: r * 1.7, height: r * 0.9)
        fillGlassEllipse(bodyRect, color: color, in: &context)

        // Legs
        for legX in [-0.55, -0.20, 0.20, 0.55] {
            let lr = CGRect(x: center.x + r * CGFloat(legX) - r * 0.10,
                            y: center.y + r * 0.65,
                            width: r * 0.2, height: r * 0.35)
            context.fill(Path(ellipseIn: lr), with: .color(color.opacity(0.78)))
        }

        // Tail (wagging) — variant 2 = curly tail, variants 0/1 = wagging straight
        let wagAngle = sin(age * 6) * 0.5
        let tailBase = CGPoint(x: center.x + r * 0.85, y: center.y + r * 0.20)
        if variant == 2 {
            // Curly tail: a small spiral arc
            var curl = Path()
            curl.move(to: tailBase)
            curl.addQuadCurve(
                to: CGPoint(x: tailBase.x + r * 0.30, y: tailBase.y - r * 0.30),
                control: CGPoint(x: tailBase.x + r * 0.55, y: tailBase.y - r * 0.05)
            )
            curl.addQuadCurve(
                to: CGPoint(x: tailBase.x + r * 0.18, y: tailBase.y - r * 0.10),
                control: CGPoint(x: tailBase.x + r * 0.08, y: tailBase.y - r * 0.30)
            )
            context.stroke(curl, with: .color(color.opacity(0.85)),
                           style: StrokeStyle(lineWidth: r * 0.20, lineCap: .round))
        } else {
            let tailTipDx = CGFloat(cos(.pi / 4 + wagAngle)) * r * 0.45
            let tailTipDy = CGFloat(-sin(.pi / 4 + wagAngle)) * r * 0.45
            let tailTip = CGPoint(x: tailBase.x + tailTipDx, y: tailBase.y + tailTipDy)
            var tail = Path()
            tail.move(to: tailBase)
            tail.addQuadCurve(to: tailTip,
                              control: CGPoint(x: tailBase.x + r * 0.30, y: tailBase.y - r * 0.05))
            context.stroke(tail, with: .color(color.opacity(0.85)),
                           style: StrokeStyle(lineWidth: r * 0.20, lineCap: .round))
        }

        // Head
        let headCenter = CGPoint(x: center.x - r * 0.55, y: center.y - r * 0.20)
        let headR: CGFloat = r * 0.50
        let headRect = CGRect(x: headCenter.x - headR, y: headCenter.y - headR,
                              width: headR * 2, height: headR * 2)
        fillGlassEllipse(headRect, color: color, in: &context)

        // Ears: variant 0 = floppy (down), variant 1 = pointy (up), variant 2 = small round (floppy + curly tail)
        switch variant {
        case 0:
            drawFloppyEar(side: -1, headCenter: headCenter, headR: headR, color: color, in: &context)
            drawFloppyEar(side:  1, headCenter: headCenter, headR: headR, color: color, in: &context)
        case 1:
            drawPointyEar(side: -1, headCenter: headCenter, headR: headR, color: color, in: &context)
            drawPointyEar(side:  1, headCenter: headCenter, headR: headR, color: color, in: &context)
        default:
            drawRoundEar(side: -1, headCenter: headCenter, headR: headR, color: color, in: &context)
            drawRoundEar(side:  1, headCenter: headCenter, headR: headR, color: color, in: &context)
        }

        // Snout
        let snoutCenter = CGPoint(x: headCenter.x - headR * 0.55, y: headCenter.y + headR * 0.25)
        let snoutRect = CGRect(x: snoutCenter.x - headR * 0.35, y: snoutCenter.y - headR * 0.22,
                               width: headR * 0.7, height: headR * 0.44)
        context.fill(Path(ellipseIn: snoutRect), with: .color(color.opacity(0.65)))

        // Nose
        let noseR = headR * 0.16
        let noseRect = CGRect(x: snoutCenter.x - headR * 0.40 - noseR, y: snoutCenter.y - noseR * 0.5,
                              width: noseR * 1.4, height: noseR * 1.2)
        context.fill(Path(ellipseIn: noseRect), with: .color(.black.opacity(0.75)))

        // Eyes
        drawSimpleEyes(headCenter: headCenter, headR: headR, age: age, personality: personality,
                       offsets: [-0.10, 0.20], in: &context)
    }

    private static func drawFloppyEar(side: CGFloat, headCenter: CGPoint, headR: CGFloat, color: Color, in context: inout GraphicsContext) {
        let baseX = headCenter.x + side * headR * 0.45
        let baseY = headCenter.y - headR * 0.55
        let tipX = baseX + side * headR * 0.15
        let tipY = baseY + headR * 0.85
        var path = Path()
        path.move(to: CGPoint(x: baseX, y: baseY))
        path.addQuadCurve(to: CGPoint(x: tipX, y: tipY),
                          control: CGPoint(x: baseX + side * headR * 0.55, y: baseY + headR * 0.30))
        path.addQuadCurve(to: CGPoint(x: baseX, y: baseY),
                          control: CGPoint(x: tipX - side * headR * 0.35, y: baseY + headR * 0.20))
        path.closeSubpath()
        context.fill(path, with: .color(color.opacity(0.55)))
    }

    private static func drawPointyEar(side: CGFloat, headCenter: CGPoint, headR: CGFloat, color: Color, in context: inout GraphicsContext) {
        let baseInner = CGPoint(x: headCenter.x + side * headR * 0.20, y: headCenter.y - headR * 0.85)
        let baseOuter = CGPoint(x: headCenter.x + side * headR * 0.70, y: headCenter.y - headR * 0.55)
        let tip = CGPoint(x: headCenter.x + side * headR * 0.50, y: headCenter.y - headR * 1.30)
        var path = Path()
        path.move(to: baseInner)
        path.addLine(to: baseOuter)
        path.addLine(to: tip)
        path.closeSubpath()
        context.fill(path, with: .color(color.opacity(0.78)))
    }

    private static func drawRoundEar(side: CGFloat, headCenter: CGPoint, headR: CGFloat, color: Color, in context: inout GraphicsContext) {
        let cx = headCenter.x + side * headR * 0.55
        let cy = headCenter.y - headR * 0.65
        let er = headR * 0.32
        let rect = CGRect(x: cx - er, y: cy - er, width: er * 2, height: er * 2)
        context.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.78)))
    }

    // MARK: - Cat

    static func drawCat(color: Color, variant: Int, at center: CGPoint, radius r: CGFloat, age: TimeInterval, personality: UInt32, in context: inout GraphicsContext) {
        // Sitting body
        let bodyW = r * 1.05
        let bodyH = r * 1.10
        let bodyRect = CGRect(x: center.x - bodyW / 2, y: center.y - r * 0.10,
                              width: bodyW, height: bodyH)
        fillGlassEllipse(bodyRect, color: color, in: &context)

        // Front legs
        for legX in [-0.30, 0.30] {
            let lr = CGRect(x: center.x + r * CGFloat(legX) - r * 0.15,
                            y: center.y + r * 0.78,
                            width: r * 0.30, height: r * 0.30)
            context.fill(Path(ellipseIn: lr), with: .color(color.opacity(0.78)))
        }

        // Tail variants
        let tailSwing = sin(age * 1.6 + Double(personality % 50) * 0.1) * 0.25
        var tail = Path()
        let tailBase = CGPoint(x: center.x + r * 0.45, y: center.y + r * 0.55)
        if variant == 1 {
            // Short curled tail
            tail.move(to: tailBase)
            tail.addQuadCurve(
                to: CGPoint(x: center.x + r * 0.80, y: center.y + r * 0.20),
                control: CGPoint(x: center.x + r * 1.05, y: center.y + r * 0.55)
            )
        } else {
            let tailCtrl1 = CGPoint(x: center.x + r * (1.05 + CGFloat(tailSwing)), y: center.y + r * 0.50)
            let tailCtrl2 = CGPoint(x: center.x + r * (1.05 + CGFloat(tailSwing)), y: center.y - r * 0.05)
            let tailEnd = CGPoint(x: center.x + r * 0.55, y: center.y - r * 0.25)
            tail.move(to: tailBase)
            tail.addCurve(to: tailEnd, control1: tailCtrl1, control2: tailCtrl2)
        }
        context.stroke(tail, with: .color(color.opacity(0.85)),
                       style: StrokeStyle(lineWidth: r * 0.20, lineCap: .round))

        // Head
        let headCenter = CGPoint(x: center.x, y: center.y - r * 0.42)
        let headR: CGFloat = r * 0.48
        let headRect = CGRect(x: headCenter.x - headR, y: headCenter.y - headR * 0.95,
                              width: headR * 2, height: headR * 1.9)
        fillGlassEllipse(headRect, color: color, in: &context)

        // Ear variants: 0 = pointy triangles, 1 = round folded ears, 2 = pointy with tufts
        for side in [-1.0, 1.0] {
            switch variant {
            case 1:
                drawRoundEar(side: CGFloat(side), headCenter: headCenter, headR: headR, color: color, in: &context)
            default:
                var ear = Path()
                let baseInner = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.30,
                                        y: headCenter.y - headR * 0.70)
                let baseOuter = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.80,
                                        y: headCenter.y - headR * 0.55)
                let tip = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.62,
                                  y: headCenter.y - headR * 1.20)
                ear.move(to: baseInner)
                ear.addLine(to: baseOuter)
                ear.addLine(to: tip)
                ear.closeSubpath()
                context.fill(ear, with: .color(color.opacity(0.85)))

                // Inner ear
                var inner = Path()
                inner.move(to: CGPoint(x: baseInner.x + CGFloat(side) * headR * 0.05, y: baseInner.y - headR * 0.04))
                inner.addLine(to: CGPoint(x: baseOuter.x - CGFloat(side) * headR * 0.12, y: baseOuter.y - headR * 0.08))
                inner.addLine(to: CGPoint(x: tip.x, y: tip.y + headR * 0.30))
                inner.closeSubpath()
                context.fill(inner, with: .color(Color(red: 1.0, green: 0.75, blue: 0.78).opacity(0.55)))

                if variant == 2 {
                    // Tuft of fur on tip
                    var tuft = Path()
                    tuft.move(to: CGPoint(x: tip.x - headR * 0.04, y: tip.y))
                    tuft.addLine(to: CGPoint(x: tip.x, y: tip.y - headR * 0.18))
                    tuft.addLine(to: CGPoint(x: tip.x + headR * 0.04, y: tip.y))
                    context.stroke(tuft, with: .color(color.opacity(0.85)),
                                   style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                }
            }
        }

        // Eyes
        let blinkPhase = (age + Double(personality % 100) * 0.05).truncatingRemainder(dividingBy: 5.0)
        let blinking = blinkPhase < 0.22
        for ex in [-0.28, 0.28] {
            let eyeCenter = CGPoint(x: headCenter.x + headR * CGFloat(ex), y: headCenter.y - headR * 0.08)
            if blinking {
                var line = Path()
                line.move(to: CGPoint(x: eyeCenter.x - headR * 0.15, y: eyeCenter.y))
                line.addLine(to: CGPoint(x: eyeCenter.x + headR * 0.15, y: eyeCenter.y))
                context.stroke(line, with: .color(.black.opacity(0.75)),
                               style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            } else {
                let eyeRect = CGRect(x: eyeCenter.x - headR * 0.16, y: eyeCenter.y - headR * 0.20,
                                     width: headR * 0.32, height: headR * 0.40)
                context.fill(Path(ellipseIn: eyeRect), with: .color(.white.opacity(0.95)))
                let pupilRect = CGRect(x: eyeCenter.x - headR * 0.04, y: eyeCenter.y - headR * 0.16,
                                       width: headR * 0.08, height: headR * 0.32)
                context.fill(Path(ellipseIn: pupilRect), with: .color(.black.opacity(0.9)))
            }
        }

        // Nose
        var nose = Path()
        let noseCenter = CGPoint(x: headCenter.x, y: headCenter.y + headR * 0.20)
        nose.move(to: CGPoint(x: noseCenter.x - headR * 0.10, y: noseCenter.y - headR * 0.05))
        nose.addLine(to: CGPoint(x: noseCenter.x + headR * 0.10, y: noseCenter.y - headR * 0.05))
        nose.addLine(to: CGPoint(x: noseCenter.x, y: noseCenter.y + headR * 0.10))
        nose.closeSubpath()
        context.fill(nose, with: .color(Color(red: 1.0, green: 0.55, blue: 0.6)))

        // Whiskers
        let whiskerColor = Color.white.opacity(0.7)
        for side in [-1.0, 1.0] {
            for whiskerIdx in 0..<3 {
                let yOff = CGFloat(whiskerIdx - 1) * headR * 0.07
                let startX = noseCenter.x + CGFloat(side) * headR * 0.10
                let endX = noseCenter.x + CGFloat(side) * headR * 0.55
                var w = Path()
                w.move(to: CGPoint(x: startX, y: noseCenter.y + yOff))
                w.addLine(to: CGPoint(x: endX, y: noseCenter.y + yOff))
                context.stroke(w, with: .color(whiskerColor), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            }
        }
    }

    // MARK: - Bird

    static func drawBird(color: Color, variant: Int, at center: CGPoint, radius r: CGFloat, age: TimeInterval, personality: UInt32, in context: inout GraphicsContext) {
        // Body shape varies by variant: 0 round, 1 tall (owl-like), 2 small (with crest)
        let bodyR = r * 0.55
        let bodyCenter = CGPoint(x: center.x, y: center.y + r * 0.10)
        let bodyW: CGFloat = variant == 1 ? bodyR * 1.7 : bodyR * 2.0
        let bodyH: CGFloat = variant == 1 ? bodyR * 2.4 : (variant == 2 ? bodyR * 1.8 : bodyR * 2.0)
        let bodyRect = CGRect(x: bodyCenter.x - bodyW / 2,
                              y: bodyCenter.y - bodyH * 0.55,
                              width: bodyW, height: bodyH)
        fillGlassEllipse(bodyRect, color: color, in: &context)

        // Wing (flapping)
        let flap = sin(age * 4) * 0.5 + 0.5
        let wingAngle = CGFloat(0.2 + flap * 0.6)
        let wingCenter = CGPoint(x: bodyCenter.x + bodyR * 0.05, y: bodyCenter.y - bodyR * 0.1)
        var wing = Path()
        let wingTip = CGPoint(
            x: wingCenter.x + cos(wingAngle) * bodyR * 1.05,
            y: wingCenter.y - sin(wingAngle) * bodyR * 1.05
        )
        wing.move(to: wingCenter)
        wing.addQuadCurve(to: wingTip,
                          control: CGPoint(x: wingCenter.x + bodyR * 0.6, y: wingCenter.y - bodyR * 0.5))
        wing.addQuadCurve(to: wingCenter,
                          control: CGPoint(x: wingCenter.x + bodyR * 0.5, y: wingCenter.y + bodyR * 0.1))
        wing.closeSubpath()
        context.fill(wing, with: .color(color.opacity(0.65)))
        let wingShineRect = CGRect(x: wingCenter.x + bodyR * 0.1, y: wingCenter.y - bodyR * 0.4,
                                   width: bodyR * 0.4, height: bodyR * 0.2)
        context.fill(Path(ellipseIn: wingShineRect), with: .color(.white.opacity(0.45)))

        // Tail feathers
        let tailCenter = CGPoint(x: bodyCenter.x - bodyR * 0.95, y: bodyCenter.y + bodyR * 0.2)
        var tail = Path()
        tail.move(to: tailCenter)
        tail.addLine(to: CGPoint(x: tailCenter.x - bodyR * 0.5, y: tailCenter.y - bodyR * 0.10))
        tail.addLine(to: CGPoint(x: tailCenter.x - bodyR * 0.5, y: tailCenter.y + bodyR * 0.20))
        tail.closeSubpath()
        context.fill(tail, with: .color(color.opacity(0.65)))

        // Head
        let headCenter = CGPoint(x: bodyCenter.x + bodyR * 0.45, y: bodyCenter.y - bodyR * 0.80)
        let headR: CGFloat = bodyR * 0.6
        let headRect = CGRect(x: headCenter.x - headR, y: headCenter.y - headR,
                              width: headR * 2, height: headR * 2)
        fillGlassEllipse(headRect, color: color, in: &context)

        // Crest for variant 2 (cardinal-like)
        if variant == 2 {
            var crest = Path()
            crest.move(to: CGPoint(x: headCenter.x - headR * 0.3, y: headCenter.y - headR * 0.85))
            crest.addQuadCurve(to: CGPoint(x: headCenter.x + headR * 0.05, y: headCenter.y - headR * 1.35),
                               control: CGPoint(x: headCenter.x - headR * 0.05, y: headCenter.y - headR * 1.10))
            crest.addQuadCurve(to: CGPoint(x: headCenter.x + headR * 0.15, y: headCenter.y - headR * 0.80),
                               control: CGPoint(x: headCenter.x + headR * 0.25, y: headCenter.y - headR * 1.0))
            crest.closeSubpath()
            context.fill(crest, with: .color(color.opacity(0.85)))
        }

        // Ear-tufts for variant 1 (owl-like)
        if variant == 1 {
            for side in [-1.0, 1.0] {
                var tuft = Path()
                let base = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.55, y: headCenter.y - headR * 0.7)
                let tip = CGPoint(x: headCenter.x + CGFloat(side) * headR * 0.70, y: headCenter.y - headR * 1.10)
                tuft.move(to: base)
                tuft.addLine(to: tip)
                tuft.addLine(to: CGPoint(x: base.x + CGFloat(side) * headR * 0.15, y: base.y))
                tuft.closeSubpath()
                context.fill(tuft, with: .color(color.opacity(0.78)))
            }
        }

        // Beak
        var beak = Path()
        let beakBase1 = CGPoint(x: headCenter.x + headR * 0.50, y: headCenter.y + headR * 0.05)
        let beakBase2 = CGPoint(x: headCenter.x + headR * 0.50, y: headCenter.y + headR * 0.35)
        let beakTip = CGPoint(x: headCenter.x + headR * 1.20, y: headCenter.y + headR * 0.20)
        beak.move(to: beakBase1)
        beak.addLine(to: beakTip)
        beak.addLine(to: beakBase2)
        beak.closeSubpath()
        context.fill(beak, with: .color(Color(red: 1.0, green: 0.65, blue: 0.20)))

        // Eye
        let eyeCenter = CGPoint(x: headCenter.x + headR * 0.15, y: headCenter.y - headR * 0.10)
        let eyeR = headR * 0.22
        CanvasPainter.fillCircle(in: &context, center: eyeCenter, radius: eyeR, color: .white)
        let blinkPhase = (age + Double(personality % 100) * 0.04).truncatingRemainder(dividingBy: 3.5)
        let blinking = blinkPhase < 0.18
        if !blinking {
            CanvasPainter.fillCircle(in: &context, center: eyeCenter, radius: eyeR * 0.6, color: .black.opacity(0.85))
            CanvasPainter.fillCircle(in: &context,
                                     center: CGPoint(x: eyeCenter.x + eyeR * 0.2, y: eyeCenter.y - eyeR * 0.2),
                                     radius: eyeR * 0.25,
                                     color: .white.opacity(0.95))
        } else {
            var line = Path()
            line.move(to: CGPoint(x: eyeCenter.x - eyeR, y: eyeCenter.y))
            line.addLine(to: CGPoint(x: eyeCenter.x + eyeR, y: eyeCenter.y))
            context.stroke(line, with: .color(.black.opacity(0.75)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
    }

    // MARK: - Shared helpers

    private static func drawSimpleEyes(headCenter: CGPoint, headR: CGFloat, age: TimeInterval, personality: UInt32, offsets: [CGFloat], in context: inout GraphicsContext) {
        let blinkPhase = (age + Double(personality % 100) * 0.04).truncatingRemainder(dividingBy: 4.0)
        let blinking = blinkPhase < 0.18
        let eyeR = headR * 0.13
        let eyeY = headCenter.y - headR * 0.05
        for ex in offsets {
            let eyeCenter = CGPoint(x: headCenter.x + headR * ex, y: eyeY)
            if blinking {
                var line = Path()
                line.move(to: CGPoint(x: eyeCenter.x - eyeR, y: eyeCenter.y))
                line.addLine(to: CGPoint(x: eyeCenter.x + eyeR, y: eyeCenter.y))
                context.stroke(line, with: .color(.black.opacity(0.75)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            } else {
                CanvasPainter.fillCircle(in: &context, center: eyeCenter, radius: eyeR, color: .black.opacity(0.85))
                CanvasPainter.fillCircle(in: &context,
                                         center: CGPoint(x: eyeCenter.x + eyeR * 0.25, y: eyeCenter.y - eyeR * 0.25),
                                         radius: eyeR * 0.35,
                                         color: .white.opacity(0.9))
            }
        }
    }

    private static func drawEyes(at center: CGPoint, radius r: CGFloat, age: TimeInterval, personality: UInt32, eyeSpacing: CGFloat, eyeY: CGFloat, eyeR: CGFloat, in context: inout GraphicsContext) {
        let blinkPhase = (age + Double(personality % 100) * 0.04).truncatingRemainder(dividingBy: 4.0)
        let blinking = blinkPhase < 0.18
        for sign in [-1.0, 1.0] {
            let ec = CGPoint(x: center.x + r * eyeSpacing * CGFloat(sign), y: center.y + r * eyeY)
            if blinking {
                var line = Path()
                line.move(to: CGPoint(x: ec.x - r * eyeR, y: ec.y))
                line.addLine(to: CGPoint(x: ec.x + r * eyeR, y: ec.y))
                context.stroke(line, with: .color(.black.opacity(0.75)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            } else {
                CanvasPainter.fillCircle(in: &context, center: ec, radius: r * eyeR, color: .white)
                let pupilOffset = CGFloat(sin((age + Double(personality % 100) * 0.05) * 0.8)) * r * eyeR * 0.35
                CanvasPainter.fillCircle(in: &context, center: CGPoint(x: ec.x + pupilOffset, y: ec.y),
                                         radius: r * eyeR * 0.55, color: .black.opacity(0.85))
            }
        }
    }

    private static func drawSmile(at center: CGPoint, radius r: CGFloat, smileY: CGFloat, halfWidth: CGFloat, depth: CGFloat, lineW: CGFloat, in context: inout GraphicsContext) {
        var smile = Path()
        let sy = center.y + r * smileY
        smile.move(to: CGPoint(x: center.x - r * halfWidth, y: sy))
        smile.addQuadCurve(to: CGPoint(x: center.x + r * halfWidth, y: sy),
                           control: CGPoint(x: center.x, y: sy + r * depth))
        context.stroke(smile, with: .color(.black.opacity(0.7)),
                       style: StrokeStyle(lineWidth: max(1.4, r * lineW), lineCap: .round))
    }
}
