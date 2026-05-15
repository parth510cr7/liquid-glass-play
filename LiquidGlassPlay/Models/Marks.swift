import SwiftUI

struct SplatBlob: Equatable {
    var center: CGPoint
    var radius: CGFloat
}

struct Drip: Equatable {
    var startOffset: CGVector
    var length: CGFloat
    var width: CGFloat
    var startDelay: TimeInterval
    var growthDuration: TimeInterval
}

struct Splat: Identifiable, Equatable {
    let id = UUID()
    var center: CGPoint
    var color: Color
    var mainRadius: CGFloat
    var satellites: [SplatBlob]
    var drips: [Drip]
    var createdAt: Date = Date()

    static func make(at point: CGPoint, color: Color, size: CGFloat) -> Splat {
        var rng = SystemRandomNumberGenerator()
        let main = size

        let satelliteCount = Int.random(in: 4...7, using: &rng)
        var satellites: [SplatBlob] = []
        for _ in 0..<satelliteCount {
            let angle = Double.random(in: 0..<(2 * .pi), using: &rng)
            let distance = main * CGFloat.random(in: 0.85...1.7, using: &rng)
            let radius = main * CGFloat.random(in: 0.12...0.34, using: &rng)
            satellites.append(SplatBlob(
                center: CGPoint(
                    x: point.x + CGFloat(cos(angle)) * distance,
                    y: point.y + CGFloat(sin(angle)) * distance
                ),
                radius: radius
            ))
        }

        let dripCount = Int.random(in: 2...4, using: &rng)
        var drips: [Drip] = []
        for i in 0..<dripCount {
            let offsetX = CGFloat.random(in: -main * 0.65...main * 0.65, using: &rng)
            let startDelay = TimeInterval(i) * 0.18 + Double.random(in: 0...0.20, using: &rng)
            drips.append(Drip(
                startOffset: CGVector(dx: offsetX, dy: main * 0.55),
                length: main * CGFloat.random(in: 0.55...1.55, using: &rng),
                width: main * CGFloat.random(in: 0.22...0.40, using: &rng),
                startDelay: startDelay,
                growthDuration: Double.random(in: 0.5...1.1, using: &rng)
            ))
        }

        return Splat(
            center: point,
            color: color,
            mainRadius: main,
            satellites: satellites,
            drips: drips
        )
    }

    var totalAnimationDuration: TimeInterval {
        let popDuration: TimeInterval = 0.45
        let dripMax = drips.map { $0.startDelay + $0.growthDuration }.max() ?? 0
        return max(popDuration, dripMax) + 0.2
    }
}

struct Smear: Identifiable, Equatable {
    let id = UUID()
    var points: [CGPoint]
    var color: Color
    var width: CGFloat
}

enum CanvasItem: Identifiable, Equatable {
    case splat(Splat)
    case smear(Smear)

    var id: UUID {
        switch self {
        case .splat(let s): return s.id
        case .smear(let s): return s.id
        }
    }
}

struct Bubble: Identifiable, Equatable {
    let id = UUID()
    var origin: CGPoint
    var radius: CGFloat
    var color: Color
    var driftPhase: Double
    var driftSpeed: CGFloat   // px/sec upward
    var wobbleAmp: CGFloat    // horizontal wobble amplitude
    var spawnTime: Date = Date()

    func position(at now: Date) -> CGPoint {
        let age = now.timeIntervalSince(spawnTime)
        let dy = CGFloat(age) * driftSpeed
        let wobble = CGFloat(sin((age + driftPhase) * 1.4)) * wobbleAmp
        return CGPoint(x: origin.x + wobble, y: origin.y - dy)
    }

    func hits(point: CGPoint, at now: Date) -> Bool {
        let p = position(at: now)
        let dx = p.x - point.x
        let dy = p.y - point.y
        return (dx * dx + dy * dy) <= (radius * radius)
    }

    static func make(at point: CGPoint, color: Color, radius: CGFloat) -> Bubble {
        var rng = SystemRandomNumberGenerator()
        return Bubble(
            origin: point,
            radius: radius,
            color: color,
            driftPhase: Double.random(in: 0..<(2 * .pi), using: &rng),
            driftSpeed: CGFloat.random(in: 14...26, using: &rng),
            wobbleAmp: CGFloat.random(in: 5...10, using: &rng)
        )
    }
}

enum CreatureSpecies: String, CaseIterable, Hashable {
    case blob, dog, cat, bird

    static func weightedRandom() -> CreatureSpecies {
        let bag: [CreatureSpecies] = [.dog, .dog, .dog, .cat, .cat, .cat, .bird, .bird, .bird, .blob]
        return bag.randomElement() ?? .blob
    }
}

struct Creature: Identifiable, Equatable, Hashable {
    let id = UUID()
    var color: Color
    var species: CreatureSpecies = .blob
    var bornAt: Date = Date()
    var personality: UInt32 = UInt32.random(in: 0..<UInt32.max)

    static func == (lhs: Creature, rhs: Creature) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct Plant: Identifiable, Equatable {
    let id = UUID()
    var root: CGPoint
    var color: Color
    var plantedAt: Date = Date()
    var maxHeight: CGFloat
    var growthDuration: TimeInterval
    var wobblePhase: Double
    var bloomKind: Int   // 0..3
    var leafCount: Int

    static func make(at point: CGPoint, color: Color) -> Plant {
        var rng = SystemRandomNumberGenerator()
        return Plant(
            root: point,
            color: color,
            maxHeight: CGFloat.random(in: 110...180, using: &rng),
            growthDuration: Double.random(in: 4.5...7.0, using: &rng),
            wobblePhase: Double.random(in: 0..<(2 * .pi), using: &rng),
            bloomKind: Int.random(in: 0...3, using: &rng),
            leafCount: Int.random(in: 2...4, using: &rng)
        )
    }

    func currentHeight(at now: Date) -> CGFloat {
        let age = now.timeIntervalSince(plantedAt)
        let p = min(1.0, max(0, age / growthDuration))
        // ease out: 1 - (1-p)^3
        let inv = 1 - p
        let eased = 1 - inv * inv * inv
        return maxHeight * CGFloat(eased)
    }

    func bloomScale(at now: Date) -> CGFloat {
        let age = now.timeIntervalSince(plantedAt)
        guard age > growthDuration * 0.7 else { return 0 }
        let bloomAge = age - growthDuration * 0.7
        let p = min(1.0, bloomAge / (growthDuration * 0.4))
        // easeOutBack
        let c1: CGFloat = 1.70158
        let c3 = c1 + 1
        let pp = CGFloat(p) - 1
        return 1 + c3 * pp * pp * pp + c1 * pp * pp
    }
}

struct SanctuaryDweller: Identifiable, Equatable {
    let id = UUID()
    var creature: Creature
    var origin: CGPoint
    var radius: CGFloat
    var spawnTime: Date = Date()
    var driftPhaseX: Double
    var driftPhaseY: Double
    var driftSpeedX: Double
    var driftSpeedY: Double
    var amplitudeX: CGFloat
    var amplitudeY: CGFloat
    var lastTickle: Date = .distantPast

    // Growth + color memory — body color is the running average of last 3 foods eaten.
    var colorHistory: [Color] = []
    var mealsEaten: Int = 0

    /// Body color: average of the last 3 foods, falling back to the spawn color.
    var displayColor: Color {
        guard !colorHistory.isEmpty else { return creature.color }
        let recent = Array(colorHistory.suffix(3))
        return Color.average(recent)
    }

    /// Grows ~6% per meal, capped at ~1.7×.
    var growthFactor: CGFloat {
        min(1.7, 1.0 + CGFloat(mealsEaten) * 0.06)
    }

    /// Bubble radius factoring in growth.
    var renderRadius: CGFloat {
        radius * growthFactor
    }

    /// Stable variant index — different breeds per species.
    var variant: Int {
        Int(creature.personality % 3)
    }

    static func make(creature: Creature, at point: CGPoint, radius: CGFloat) -> SanctuaryDweller {
        var rng = SystemRandomNumberGenerator()
        return SanctuaryDweller(
            creature: creature,
            origin: point,
            radius: radius,
            driftPhaseX: Double.random(in: 0..<(2 * .pi), using: &rng),
            driftPhaseY: Double.random(in: 0..<(2 * .pi), using: &rng),
            driftSpeedX: Double.random(in: 0.35...0.7, using: &rng),
            driftSpeedY: Double.random(in: 0.3...0.55, using: &rng),
            amplitudeX: CGFloat.random(in: 40...90, using: &rng),
            amplitudeY: CGFloat.random(in: 30...70, using: &rng)
        )
    }

    func position(at now: Date) -> CGPoint {
        let t = now.timeIntervalSince(spawnTime)
        return CGPoint(
            x: origin.x + CGFloat(sin(t * driftSpeedX + driftPhaseX)) * amplitudeX,
            y: origin.y + CGFloat(cos(t * driftSpeedY + driftPhaseY)) * amplitudeY
        )
    }

    func hits(point: CGPoint, at now: Date) -> Bool {
        let p = position(at: now)
        let dx = p.x - point.x
        let dy = p.y - point.y
        let hitR = renderRadius
        return (dx * dx + dy * dy) <= (hitR * hitR)
    }
}

struct Food: Identifiable, Equatable {
    let id = UUID()
    var position: CGPoint
    var color: Color
    var spawnTime: Date = Date()
}

struct FallingDroplet: Identifiable, Equatable {
    let id = UUID()
    var startX: CGFloat
    var startY: CGFloat
    var endY: CGFloat
    var color: Color
    var startTime: Date = Date()
    var duration: TimeInterval = 0.45

    func progress(at now: Date) -> Double {
        min(1.0, max(0, now.timeIntervalSince(startTime) / duration))
    }
}

struct Ripple: Identifiable, Equatable {
    let id = UUID()
    var center: CGPoint
    var color: Color
    var startTime: Date = Date()
    var duration: TimeInterval = 0.8
    var maxRadius: CGFloat = 60

    func progress(at now: Date) -> Double {
        min(1.0, max(0, now.timeIntervalSince(startTime) / duration))
    }
}
