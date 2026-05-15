import SwiftUI

enum Screen: Equatable {
    case home
    case mode(GameMode)
}

enum GameMode: String, CaseIterable, Identifiable {
    case playground, cauldron, sanctuary, garden

    var id: String { rawValue }

    var title: String {
        switch self {
        case .playground: return "Playground"
        case .cauldron:   return "Cauldron"
        case .sanctuary:  return "Sanctuary"
        case .garden:     return "Garden"
        }
    }

    var systemImage: String {
        switch self {
        case .playground: return "paintbrush.pointed.fill"
        case .cauldron:   return "cauldron.fill"
        case .sanctuary:  return "bubbles.and.sparkles.fill"
        case .garden:     return "leaf.fill"
        }
    }

    var tagline: String {
        switch self {
        case .playground: return "Splatter, smear, and birth creatures from color"
        case .cauldron:   return "Brew magical potions in a glass cauldron"
        case .sanctuary:  return "Care for the creatures you've collected"
        case .garden:     return "Grow glass-stem plants from seeds of color"
        }
    }

    var accent: Color {
        switch self {
        case .playground: return Color(red: 1.00, green: 0.42, blue: 0.62)
        case .cauldron:   return Color(red: 0.68, green: 0.42, blue: 0.95)
        case .sanctuary:  return Color(red: 0.36, green: 0.66, blue: 0.98)
        case .garden:     return Color(red: 0.45, green: 0.85, blue: 0.50)
        }
    }
}

enum PlaygroundSubMode: String, CaseIterable, Identifiable {
    case freePaint, colorMatch
    var id: String { rawValue }
    var title: String {
        switch self {
        case .freePaint:  return "Free Paint"
        case .colorMatch: return "Color Match"
        }
    }
}

enum CauldronSubMode: String, CaseIterable, Identifiable {
    case freeBrew, recipeMatch
    var id: String { rawValue }
    var title: String {
        switch self {
        case .freeBrew:    return "Free Brew"
        case .recipeMatch: return "Recipe"
        }
    }
}

enum SanctuarySubMode: String, CaseIterable, Identifiable {
    case petting, feeding
    var id: String { rawValue }
    var title: String {
        switch self {
        case .petting: return "Petting"
        case .feeding: return "Feeding"
        }
    }
}

enum GardenSubMode: String, CaseIterable, Identifiable {
    case freeGarden, bloomRace
    var id: String { rawValue }
    var title: String {
        switch self {
        case .freeGarden: return "Free"
        case .bloomRace:  return "Bloom Race"
        }
    }
}

@Observable
final class AppState {
    var screen: Screen = .home

    var creatures: [Creature] = []

    var playground = DrawingState()
    var cauldron = CauldronState()
    var sanctuary = SanctuaryState()
    var garden = GardenState()

    init() {
        playground.onBubbleEscape = { [weak self] bubble in
            self?.welcomeCreature(color: bubble.color)
        }
        cauldron.onBrew = { [weak self] color in
            self?.welcomeCreature(color: color)
        }
        sanctuary.onSummon = { [weak self] color in
            self?.welcomeCreature(color: color)
        }
    }

    func enter(_ mode: GameMode) { screen = .mode(mode) }
    func goHome() { screen = .home }

    func welcomeCreature(color: Color) {
        let creature = Creature(color: color, species: CreatureSpecies.weightedRandom())
        creatures.append(creature)
        sanctuary.welcome(creature: creature)
    }
}
