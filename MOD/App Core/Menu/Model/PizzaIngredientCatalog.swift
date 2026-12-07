//
//  PizzaIngredientCatalog.swift
//  MOD
//

import CoreGraphics
import SwiftUI

// MARK: - Layer Order (Bottom to Top)

enum PizzaLayer: Int, CaseIterable, Comparable, Identifiable, Sendable {
    case crust = 0
    case sauce = 1
    case cheese = 2
    case meats = 3
    case veggies = 4
    case herbsAndSpices = 5
    case finishers = 6

    var id: Int { rawValue }

    var displayTitle: String {
        switch self {
        case .crust: return "Crust"
        case .sauce: return "Sauce"
        case .cheese: return "Cheese"
        case .meats: return "Meats"
        case .veggies: return "Veggies"
        case .herbsAndSpices: return "Herbs & Spices"
        case .finishers: return "Finishers"
        }
    }

    static func < (lhs: PizzaLayer, rhs: PizzaLayer) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

// MARK: - Rendering Style & Custom Vector Artwork

enum PizzaDrawStyle: String, Sendable, Equatable {
    case crust
    case baseSauce
    case shreddedCheese
    case wholePiece
    case tinyBits
    case finishingSauce
}

enum PizzaVectorArtwork: String, Sendable, Equatable {
    // Crust
    case classicCrust
    case thickCrust
    case glutenFreeCrust
    case cauliflowerCrust

    // Base Sauces
    case redSauce
    case spicyRedSauce
    case whiteAlfredo
    case bbqSauce
    case buffaloSauce
    case pestoSauce
    case garlicRub
    case oliveOil

    // Cheeses
    case mozzarellaMelt
    case cheddarMelt
    case asiagoMelt
    case parmesanMelt
    case dairyFreeMelt
    case fetaCrumble
    case gorgonzolaCrumble
    case ricottaDollop

    // Meats
    case pepperoni
    case italianSausage
    case chickenSausage
    case bacon
    case canadianBacon
    case grilledChicken
    case salami
    case plantSausage

    // Veggies
    case mushroom
    case redOnion
    case blackOlive
    case greenBellPepper
    case roastedRedPepper
    case jalapeno
    case tomatoSlice
    case tomatoDice
    case pineapple
    case spinach
    case broccoli
    case artichoke
    case mamaLils
    case arugula

    // Tiny Bits
    case herbLeafFleck
    case garlicBit
    case roastedCornBit
    case chiliFlake
    case saltPepperSpeck

    // Drizzles
    case drizzleRibbon

    // Fallback
    case genericRound
}

// MARK: - Ingredient Definition

struct PizzaRGBAColor: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init(hex: UInt32, alpha: Double = 1.0) {
        self.red = Double((hex >> 16) & 0xFF) / 255.0
        self.green = Double((hex >> 8) & 0xFF) / 255.0
        self.blue = Double(hex & 0xFF) / 255.0
        self.alpha = alpha
    }

    var swiftUIColor: Color {
        Color(red: red, green: green, blue: blue, opacity: alpha)
    }

    var cgColor: CGColor {
        CGColor(red: red, green: green, blue: blue, alpha: alpha)
    }
}

struct PizzaIngredient: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let layer: PizzaLayer
    let drawStyle: PizzaDrawStyle
    let artwork: PizzaVectorArtwork
    let primaryColor: PizzaRGBAColor
    let secondaryColor: PizzaRGBAColor
    let accentColor: PizzaRGBAColor
    let isWetSauce: Bool
    let pieceDiameterFraction: CGFloat
    let regularBaseCount: Int
    let keywords: [String]
    let chainOptionIDs: [Int64]

    init(
        id: String,
        name: String,
        layer: PizzaLayer,
        drawStyle: PizzaDrawStyle,
        artwork: PizzaVectorArtwork,
        primaryColor: PizzaRGBAColor,
        secondaryColor: PizzaRGBAColor? = nil,
        accentColor: PizzaRGBAColor? = nil,
        isWetSauce: Bool = false,
        pieceDiameterFraction: CGFloat = PizzaBuilderConfig.PieceSizing.defaultWholePieceDiameterFraction,
        regularBaseCount: Int = PizzaBuilderConfig.PieceCounts.wholePieceRegularBase,
        keywords: [String] = [],
        chainOptionIDs: [Int64] = []
    ) {
        self.id = id
        self.name = name
        self.layer = layer
        self.drawStyle = drawStyle
        self.artwork = artwork
        self.primaryColor = primaryColor
        self.secondaryColor = secondaryColor ?? primaryColor
        self.accentColor = accentColor ?? primaryColor
        self.isWetSauce = isWetSauce
        self.pieceDiameterFraction = pieceDiameterFraction
        self.regularBaseCount = regularBaseCount
        self.keywords = keywords.isEmpty ? [name.lowercased()] : keywords.map { $0.lowercased() }
        self.chainOptionIDs = chainOptionIDs
    }

    /// Top-down cutout naming convention (`top_<id>_1`, `top_<id>_2`, `top_<id>_3`).
    func cutoutAssetName(variant: Int) -> String {
        let clampedVariant = max(1, min(PizzaBuilderConfig.Scatter.variantCount, variant))
        return "top_\(id)_\(clampedVariant)"
    }
}

// MARK: - Single Source of Truth Catalog

enum PizzaIngredientCatalog {
    static let allIngredients: [PizzaIngredient] = crusts + sauces + cheeses + meats + veggies + herbsAndSpices + finishers

    static let byID: [String: PizzaIngredient] = Dictionary(
        uniqueKeysWithValues: allIngredients.map { ($0.id, $0) }
    )

    static func ingredient(for id: String) -> PizzaIngredient? {
        byID[id]
    }

    static func ingredients(in layer: PizzaLayer) -> [PizzaIngredient] {
        allIngredients.filter { $0.layer == layer }
    }

    // MARK: - API Modifier Resolution (ProductModifiersResponse)

    static func resolve(option: ModifierOption, in group: ModifierOptionGroup) -> PizzaIngredient? {
        let optionName = (option.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !optionName.isEmpty else { return nil }
        let lowerName = optionName.lowercased()
        let lowerGroup = (group.description ?? "").lowercased()

        if lowerName.contains("no sauce") || lowerName.contains("none") {
            return nil
        }

        if let chainID = option.chainOptionID,
           let matchedByChainID = allIngredients.first(where: { $0.chainOptionIDs.contains(chainID) }) {
            return matchedByChainID
        }

        let inferredLayer = inferLayer(groupDescription: lowerGroup, optionName: lowerName)
        let scopedCandidates = inferredLayer.map { ingredients(in: $0) } ?? allIngredients

        if let exactOrKeywordMatch = bestKeywordMatch(for: lowerName, in: scopedCandidates)
            ?? bestKeywordMatch(for: lowerName, in: allIngredients) {
            return exactOrKeywordMatch
        }

        let fallbackLayer = inferredLayer ?? .veggies
        return fallbackIngredient(id: "api_\(option.id ?? Int64(abs(lowerName.hashValue)))", name: optionName, layer: fallbackLayer)
    }

    private static func inferLayer(groupDescription: String, optionName: String) -> PizzaLayer? {
        if groupDescription.contains("crust") || groupDescription.contains("dough") {
            return .crust
        }
        if groupDescription.contains("finish") || groupDescription.contains("drizzle") || groupDescription.contains("after bake") {
            if optionName.contains("oregano") || optionName.contains("salt") || optionName.contains("pepper flakes") || optionName.contains("rosemary") {
                return .herbsAndSpices
            }
            return .finishers
        }
        if groupDescription.contains("sauce") {
            return .sauce
        }
        if groupDescription.contains("cheese") {
            return .cheese
        }
        if groupDescription.contains("meat") || groupDescription.contains("protein") {
            return .meats
        }
        if groupDescription.contains("herb") || groupDescription.contains("spice") || groupDescription.contains("season") {
            return .herbsAndSpices
        }
        if groupDescription.contains("veggie") || groupDescription.contains("vegetable") || groupDescription.contains("topping") {
            if optionName.contains("arugula") { return .finishers }
            if optionName.contains("basil") || optionName.contains("cilantro") || optionName.contains("corn") || optionName.contains("chopped garlic") {
                return .herbsAndSpices
            }
            return .veggies
        }
        return nil
    }

    private static func bestKeywordMatch(for lowerName: String, in candidates: [PizzaIngredient]) -> PizzaIngredient? {
        var bestMatch: (ingredient: PizzaIngredient, score: Int)?
        for ingredient in candidates {
            for keyword in ingredient.keywords {
                if lowerName == keyword {
                    return ingredient
                }
                if lowerName.contains(keyword) {
                    let score = keyword.count
                    if bestMatch.map({ score > $0.score }) ?? true {
                        bestMatch = (ingredient, score)
                    }
                }
            }
        }
        return bestMatch?.ingredient
    }

    private static func fallbackIngredient(id: String, name: String, layer: PizzaLayer) -> PizzaIngredient {
        switch layer {
        case .crust:
            return PizzaIngredient(id: id, name: name, layer: .crust, drawStyle: .crust, artwork: .classicCrust, primaryColor: PizzaRGBAColor(hex: 0xDE9E58), secondaryColor: PizzaRGBAColor(hex: 0xB87335), accentColor: PizzaRGBAColor(hex: 0xF3E8D0))
        case .sauce:
            return PizzaIngredient(id: id, name: name, layer: .sauce, drawStyle: .baseSauce, artwork: .redSauce, primaryColor: PizzaRGBAColor(hex: 0xC83328), isWetSauce: true)
        case .cheese:
            return PizzaIngredient(id: id, name: name, layer: .cheese, drawStyle: .shreddedCheese, artwork: .mozzarellaMelt, primaryColor: PizzaRGBAColor(hex: 0xFDF6E3), secondaryColor: PizzaRGBAColor(hex: 0xF4E4BC), regularBaseCount: PizzaBuilderConfig.PieceCounts.cheeseStrandsRegularBase)
        case .meats:
            return PizzaIngredient(id: id, name: name, layer: .meats, drawStyle: .wholePiece, artwork: .genericRound, primaryColor: PizzaRGBAColor(hex: 0xA83A2A), secondaryColor: PizzaRGBAColor(hex: 0x7E251A))
        case .veggies:
            return PizzaIngredient(id: id, name: name, layer: .veggies, drawStyle: .wholePiece, artwork: .genericRound, primaryColor: PizzaRGBAColor(hex: 0x4E8A3E), secondaryColor: PizzaRGBAColor(hex: 0x2F5E24))
        case .herbsAndSpices:
            return PizzaIngredient(id: id, name: name, layer: .herbsAndSpices, drawStyle: .tinyBits, artwork: .herbLeafFleck, primaryColor: PizzaRGBAColor(hex: 0x4B7732), secondaryColor: PizzaRGBAColor(hex: 0x355822), pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.tinyBitDiameterFraction, regularBaseCount: PizzaBuilderConfig.PieceCounts.tinyBitsRegularBase)
        case .finishers:
            return PizzaIngredient(id: id, name: name, layer: .finishers, drawStyle: .finishingSauce, artwork: .drizzleRibbon, primaryColor: PizzaRGBAColor(hex: 0xE89D34), isWetSauce: true)
        }
    }

    // MARK: - 1. Crusts

    static let crusts: [PizzaIngredient] = [
        PizzaIngredient(
            id: "crust_classic",
            name: "Classic Crust",
            layer: .crust,
            drawStyle: .crust,
            artwork: .classicCrust,
            primaryColor: PizzaRGBAColor(hex: 0xDE9E58),
            secondaryColor: PizzaRGBAColor(hex: 0xB87335),
            accentColor: PizzaRGBAColor(hex: 0xF3E8D0),
            keywords: ["classic", "original", "mod", "mini", "thin"]
        ),
        PizzaIngredient(
            id: "crust_mega",
            name: "Mega Dough",
            layer: .crust,
            drawStyle: .crust,
            artwork: .thickCrust,
            primaryColor: PizzaRGBAColor(hex: 0xD69148),
            secondaryColor: PizzaRGBAColor(hex: 0x9F5E25),
            accentColor: PizzaRGBAColor(hex: 0xF0DFC2),
            keywords: ["mega", "thick", "double"]
        ),
        PizzaIngredient(
            id: "crust_gluten_friendly",
            name: "Gluten-Friendly Crust",
            layer: .crust,
            drawStyle: .crust,
            artwork: .glutenFreeCrust,
            primaryColor: PizzaRGBAColor(hex: 0xE6B575),
            secondaryColor: PizzaRGBAColor(hex: 0xC48A49),
            accentColor: PizzaRGBAColor(hex: 0xF6ECD8),
            keywords: ["gluten"]
        ),
        PizzaIngredient(
            id: "crust_cauliflower",
            name: "Cauliflower Crust",
            layer: .crust,
            drawStyle: .crust,
            artwork: .cauliflowerCrust,
            primaryColor: PizzaRGBAColor(hex: 0xE5C185),
            secondaryColor: PizzaRGBAColor(hex: 0xC69A5B),
            accentColor: PizzaRGBAColor(hex: 0xF7EFE0),
            keywords: ["cauliflower"]
        )
    ]

    // MARK: - 2. Base Sauces

    static let sauces: [PizzaIngredient] = [
        PizzaIngredient(
            id: "s_tomato",
            name: "Red Sauce",
            layer: .sauce,
            drawStyle: .baseSauce,
            artwork: .redSauce,
            primaryColor: PizzaRGBAColor(hex: 0xD43328),
            secondaryColor: PizzaRGBAColor(hex: 0xA82118),
            accentColor: PizzaRGBAColor(hex: 0xF06A5B),
            isWetSauce: true,
            keywords: ["red sauce", "tomato", "marinara"]
        ),
        PizzaIngredient(
            id: "s_spicy_tomato",
            name: "Spicy Red Sauce",
            layer: .sauce,
            drawStyle: .baseSauce,
            artwork: .spicyRedSauce,
            primaryColor: PizzaRGBAColor(hex: 0x9E201A),
            secondaryColor: PizzaRGBAColor(hex: 0x72120E),
            accentColor: PizzaRGBAColor(hex: 0xD64B3A),
            isWetSauce: true,
            keywords: ["spicy red", "spicy tomato", "diavolo"]
        ),
        PizzaIngredient(
            id: "s_creamy_alfredo",
            name: "White Sauce",
            layer: .sauce,
            drawStyle: .baseSauce,
            artwork: .whiteAlfredo,
            primaryColor: PizzaRGBAColor(hex: 0xF5ECD0),
            secondaryColor: PizzaRGBAColor(hex: 0xE3D5AF),
            accentColor: PizzaRGBAColor(hex: 0xFFFDF5),
            isWetSauce: true,
            keywords: ["white sauce", "alfredo", "garlic cream"]
        ),
        PizzaIngredient(
            id: "s_bbq",
            name: "BBQ Sauce",
            layer: .sauce,
            drawStyle: .baseSauce,
            artwork: .bbqSauce,
            primaryColor: PizzaRGBAColor(hex: 0x732B1A),
            secondaryColor: PizzaRGBAColor(hex: 0x4E1B0F),
            accentColor: PizzaRGBAColor(hex: 0xA64B32),
            isWetSauce: true,
            keywords: ["bbq"]
        ),
        PizzaIngredient(
            id: "s_buffalo",
            name: "Buffalo Sauce",
            layer: .sauce,
            drawStyle: .baseSauce,
            artwork: .buffaloSauce,
            primaryColor: PizzaRGBAColor(hex: 0xEA581E),
            secondaryColor: PizzaRGBAColor(hex: 0xBD3E0E),
            accentColor: PizzaRGBAColor(hex: 0xFF8A4C),
            isWetSauce: true,
            keywords: ["buffalo"]
        ),
        PizzaIngredient(
            id: "s_pesto",
            name: "Pesto Sauce",
            layer: .sauce,
            drawStyle: .baseSauce,
            artwork: .pestoSauce,
            primaryColor: PizzaRGBAColor(hex: 0x588832),
            secondaryColor: PizzaRGBAColor(hex: 0x3D6420),
            accentColor: PizzaRGBAColor(hex: 0x82B254),
            isWetSauce: true,
            keywords: ["pesto"]
        ),
        PizzaIngredient(
            id: "s_garlic_rub",
            name: "Garlic Rub",
            layer: .sauce,
            drawStyle: .baseSauce,
            artwork: .garlicRub,
            primaryColor: PizzaRGBAColor(hex: 0xEED894),
            secondaryColor: PizzaRGBAColor(hex: 0xD4BA6D),
            isWetSauce: false,
            keywords: ["garlic rub"]
        ),
        PizzaIngredient(
            id: "s_olive_oil",
            name: "Olive Oil",
            layer: .sauce,
            drawStyle: .baseSauce,
            artwork: .oliveOil,
            primaryColor: PizzaRGBAColor(hex: 0xD8C566),
            secondaryColor: PizzaRGBAColor(hex: 0xB8A342),
            accentColor: PizzaRGBAColor(hex: 0xF5E79E),
            isWetSauce: true,
            keywords: ["olive oil"]
        )
    ]

    // MARK: - 3. Cheeses

    static let cheeses: [PizzaIngredient] = [
        PizzaIngredient(
            id: "c_mozzarella",
            name: "Mozzarella",
            layer: .cheese,
            drawStyle: .shreddedCheese,
            artwork: .mozzarellaMelt,
            primaryColor: PizzaRGBAColor(hex: 0xFDF6E3),
            secondaryColor: PizzaRGBAColor(hex: 0xF3E4BC),
            accentColor: PizzaRGBAColor(hex: 0xFFFDF7),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.cheeseStrandWidthFraction,
            regularBaseCount: PizzaBuilderConfig.PieceCounts.cheeseStrandsRegularBase,
            keywords: ["mozzarella"]
        ),
        PizzaIngredient(
            id: "c_asiago",
            name: "Asiago",
            layer: .cheese,
            drawStyle: .shreddedCheese,
            artwork: .asiagoMelt,
            primaryColor: PizzaRGBAColor(hex: 0xF3EACA),
            secondaryColor: PizzaRGBAColor(hex: 0xDFD0A2),
            accentColor: PizzaRGBAColor(hex: 0xFAF4DF),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.cheeseStrandWidthFraction,
            regularBaseCount: 74,
            keywords: ["asiago"]
        ),
        PizzaIngredient(
            id: "c_parmesan",
            name: "Parmesan",
            layer: .cheese,
            drawStyle: .shreddedCheese,
            artwork: .parmesanMelt,
            primaryColor: PizzaRGBAColor(hex: 0xF7EED0),
            secondaryColor: PizzaRGBAColor(hex: 0xE3D3A0),
            accentColor: PizzaRGBAColor(hex: 0xFFF9E6),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.cheeseStrandWidthFraction,
            regularBaseCount: 72,
            keywords: ["parmesan"]
        ),
        PizzaIngredient(
            id: "c_cheddar",
            name: "Cheddar",
            layer: .cheese,
            drawStyle: .shreddedCheese,
            artwork: .cheddarMelt,
            primaryColor: PizzaRGBAColor(hex: 0xF59E32),
            secondaryColor: PizzaRGBAColor(hex: 0xD97D16),
            accentColor: PizzaRGBAColor(hex: 0xFFC066),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.cheeseStrandWidthFraction,
            regularBaseCount: 78,
            keywords: ["cheddar"]
        ),
        PizzaIngredient(
            id: "c_dairy_free",
            name: "Dairy-Free Cheese",
            layer: .cheese,
            drawStyle: .shreddedCheese,
            artwork: .dairyFreeMelt,
            primaryColor: PizzaRGBAColor(hex: 0xFBF2D8),
            secondaryColor: PizzaRGBAColor(hex: 0xE8D8B0),
            accentColor: PizzaRGBAColor(hex: 0xFFFBF0),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.cheeseStrandWidthFraction,
            regularBaseCount: 80,
            keywords: ["dairy-free", "dairy free", "plant-based cheese", "vegan cheese"]
        ),
        PizzaIngredient(
            id: "c_feta",
            name: "Feta",
            layer: .cheese,
            drawStyle: .wholePiece,
            artwork: .fetaCrumble,
            primaryColor: PizzaRGBAColor(hex: 0xFAF8F2),
            secondaryColor: PizzaRGBAColor(hex: 0xE4DFD3),
            accentColor: PizzaRGBAColor(hex: 0xFFFFFF),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: PizzaBuilderConfig.PieceCounts.smallPieceRegularBase,
            keywords: ["feta"]
        ),
        PizzaIngredient(
            id: "c_gorgonzola",
            name: "Gorgonzola",
            layer: .cheese,
            drawStyle: .wholePiece,
            artwork: .gorgonzolaCrumble,
            primaryColor: PizzaRGBAColor(hex: 0xECE9DF),
            secondaryColor: PizzaRGBAColor(hex: 0x6F887A),
            accentColor: PizzaRGBAColor(hex: 0x99AEA2),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: PizzaBuilderConfig.PieceCounts.smallPieceRegularBase,
            keywords: ["gorgonzola", "blue cheese"]
        ),
        PizzaIngredient(
            id: "c_ricotta",
            name: "Ricotta",
            layer: .cheese,
            drawStyle: .wholePiece,
            artwork: .ricottaDollop,
            primaryColor: PizzaRGBAColor(hex: 0xFCFBF7),
            secondaryColor: PizzaRGBAColor(hex: 0xEAE4D6),
            accentColor: PizzaRGBAColor(hex: 0xFFFFFF),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 10,
            keywords: ["ricotta"]
        )
    ]

    // MARK: - 4. Meats

    static let meats: [PizzaIngredient] = [
        PizzaIngredient(
            id: "m_pepperoni",
            name: "Pepperoni",
            layer: .meats,
            drawStyle: .wholePiece,
            artwork: .pepperoni,
            primaryColor: PizzaRGBAColor(hex: 0xBA2A26),
            secondaryColor: PizzaRGBAColor(hex: 0x7A1713),
            accentColor: PizzaRGBAColor(hex: 0xE79E88),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.largeWholePieceDiameterFraction,
            regularBaseCount: 14,
            keywords: ["pepperoni"]
        ),
        PizzaIngredient(
            id: "m_italian_sausage",
            name: "Italian Sausage",
            layer: .meats,
            drawStyle: .wholePiece,
            artwork: .italianSausage,
            primaryColor: PizzaRGBAColor(hex: 0x7E391C),
            secondaryColor: PizzaRGBAColor(hex: 0x54220E),
            accentColor: PizzaRGBAColor(hex: 0xAD6A44),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 18,
            keywords: ["italian sausage", "mild sausage", "spicy sausage"]
        ),
        PizzaIngredient(
            id: "m_chicken_sausage",
            name: "Chicken Sausage",
            layer: .meats,
            drawStyle: .wholePiece,
            artwork: .chickenSausage,
            primaryColor: PizzaRGBAColor(hex: 0xB87B4B),
            secondaryColor: PizzaRGBAColor(hex: 0x875229),
            accentColor: PizzaRGBAColor(hex: 0xD9A97E),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 16,
            keywords: ["chicken sausage"]
        ),
        PizzaIngredient(
            id: "m_plant_sausage",
            name: "Plant-Based Sausage",
            layer: .meats,
            drawStyle: .wholePiece,
            artwork: .plantSausage,
            primaryColor: PizzaRGBAColor(hex: 0x8D4B2B),
            secondaryColor: PizzaRGBAColor(hex: 0x5E2E17),
            accentColor: PizzaRGBAColor(hex: 0xBA7953),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 16,
            keywords: ["plant-based sausage", "plant sausage", "vegan sausage"]
        ),
        PizzaIngredient(
            id: "m_bacon",
            name: "Bacon",
            layer: .meats,
            drawStyle: .wholePiece,
            artwork: .bacon,
            primaryColor: PizzaRGBAColor(hex: 0x992C22),
            secondaryColor: PizzaRGBAColor(hex: 0x5B1510),
            accentColor: PizzaRGBAColor(hex: 0xE8B4A0),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 14,
            keywords: ["bacon"]
        ),
        PizzaIngredient(
            id: "m_canadian_bacon",
            name: "Canadian Bacon",
            layer: .meats,
            drawStyle: .wholePiece,
            artwork: .canadianBacon,
            primaryColor: PizzaRGBAColor(hex: 0xD97D78),
            secondaryColor: PizzaRGBAColor(hex: 0xAA4E4A),
            accentColor: PizzaRGBAColor(hex: 0xF0B2AD),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.largeWholePieceDiameterFraction,
            regularBaseCount: 12,
            keywords: ["canadian bacon", "ham"]
        ),
        PizzaIngredient(
            id: "m_grilled_chicken",
            name: "Grilled Chicken",
            layer: .meats,
            drawStyle: .wholePiece,
            artwork: .grilledChicken,
            primaryColor: PizzaRGBAColor(hex: 0xDFBD8D),
            secondaryColor: PizzaRGBAColor(hex: 0x9E713D),
            accentColor: PizzaRGBAColor(hex: 0xF4DEC0),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 13,
            keywords: ["grilled chicken", "chicken"]
        ),
        PizzaIngredient(
            id: "m_salami",
            name: "Salami",
            layer: .meats,
            drawStyle: .wholePiece,
            artwork: .salami,
            primaryColor: PizzaRGBAColor(hex: 0x9E272A),
            secondaryColor: PizzaRGBAColor(hex: 0x6B1618),
            accentColor: PizzaRGBAColor(hex: 0xE6B8B0),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.largeWholePieceDiameterFraction,
            regularBaseCount: 12,
            keywords: ["salami"]
        )
    ]

    // MARK: - 5. Veggies

    static let veggies: [PizzaIngredient] = [
        PizzaIngredient(
            id: "v_mushroom",
            name: "Mushrooms",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .mushroom,
            primaryColor: PizzaRGBAColor(hex: 0xB39A84),
            secondaryColor: PizzaRGBAColor(hex: 0x6E5643),
            accentColor: PizzaRGBAColor(hex: 0xDFCBB9),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 14,
            keywords: ["mushroom"]
        ),
        PizzaIngredient(
            id: "v_red_onion",
            name: "Red Onion",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .redOnion,
            primaryColor: PizzaRGBAColor(hex: 0x8E2E62),
            secondaryColor: PizzaRGBAColor(hex: 0x5B183C),
            accentColor: PizzaRGBAColor(hex: 0xF4DCE8),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 14,
            keywords: ["red onion", "onion"]
        ),
        PizzaIngredient(
            id: "v_black_olive",
            name: "Black Olives",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .blackOlive,
            primaryColor: PizzaRGBAColor(hex: 0x242428),
            secondaryColor: PizzaRGBAColor(hex: 0x0F0F12),
            accentColor: PizzaRGBAColor(hex: 0x6E6E78),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 16,
            keywords: ["black olive", "olive"]
        ),
        PizzaIngredient(
            id: "v_kalamata_olive",
            name: "Kalamata Olives",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .blackOlive,
            primaryColor: PizzaRGBAColor(hex: 0x4B2638),
            secondaryColor: PizzaRGBAColor(hex: 0x2E1421),
            accentColor: PizzaRGBAColor(hex: 0x8A556E),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 15,
            keywords: ["kalamata"]
        ),
        PizzaIngredient(
            id: "v_green_pepper",
            name: "Green Bell Peppers",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .greenBellPepper,
            primaryColor: PizzaRGBAColor(hex: 0x2E7D32),
            secondaryColor: PizzaRGBAColor(hex: 0x1B541E),
            accentColor: PizzaRGBAColor(hex: 0x60AD5E),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 14,
            keywords: ["green bell pepper", "green pepper"]
        ),
        PizzaIngredient(
            id: "v_roasted_red_pepper",
            name: "Roasted Red Peppers",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .roastedRedPepper,
            primaryColor: PizzaRGBAColor(hex: 0xC93424),
            secondaryColor: PizzaRGBAColor(hex: 0x7A1C12),
            accentColor: PizzaRGBAColor(hex: 0xEA6452),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 13,
            keywords: ["roasted red pepper", "red pepper"]
        ),
        PizzaIngredient(
            id: "v_jalapeno",
            name: "Jalapeños",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .jalapeno,
            primaryColor: PizzaRGBAColor(hex: 0x3C7D2C),
            secondaryColor: PizzaRGBAColor(hex: 0x224F17),
            accentColor: PizzaRGBAColor(hex: 0xDDE5B0),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 15,
            keywords: ["jalape", "jalapeno"]
        ),
        PizzaIngredient(
            id: "v_tomato_sliced",
            name: "Sliced Tomatoes",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .tomatoSlice,
            primaryColor: PizzaRGBAColor(hex: 0xD93829),
            secondaryColor: PizzaRGBAColor(hex: 0x991F14),
            accentColor: PizzaRGBAColor(hex: 0xF5B562),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.largeWholePieceDiameterFraction,
            regularBaseCount: 10,
            keywords: ["sliced tomato", "roma tomato", "tomato"]
        ),
        PizzaIngredient(
            id: "v_tomato_diced",
            name: "Diced Tomatoes",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .tomatoDice,
            primaryColor: PizzaRGBAColor(hex: 0xDC3C2B),
            secondaryColor: PizzaRGBAColor(hex: 0xA12316),
            accentColor: PizzaRGBAColor(hex: 0xF28477),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 16,
            keywords: ["diced tomato"]
        ),
        PizzaIngredient(
            id: "v_pineapple",
            name: "Pineapple",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .pineapple,
            primaryColor: PizzaRGBAColor(hex: 0xF4C73C),
            secondaryColor: PizzaRGBAColor(hex: 0xCF9D18),
            accentColor: PizzaRGBAColor(hex: 0xFCE28B),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 15,
            keywords: ["pineapple"]
        ),
        PizzaIngredient(
            id: "v_spinach",
            name: "Spinach",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .spinach,
            primaryColor: PizzaRGBAColor(hex: 0x2F662B),
            secondaryColor: PizzaRGBAColor(hex: 0x1D451A),
            accentColor: PizzaRGBAColor(hex: 0x528E4C),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 14,
            keywords: ["spinach"]
        ),
        PizzaIngredient(
            id: "v_broccoli",
            name: "Broccoli",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .broccoli,
            primaryColor: PizzaRGBAColor(hex: 0x3A7A33),
            secondaryColor: PizzaRGBAColor(hex: 0x224F1D),
            accentColor: PizzaRGBAColor(hex: 0x73AD61),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 12,
            keywords: ["broccoli"]
        ),
        PizzaIngredient(
            id: "v_artichoke",
            name: "Artichokes",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .artichoke,
            primaryColor: PizzaRGBAColor(hex: 0xB8C480),
            secondaryColor: PizzaRGBAColor(hex: 0x7F8D4C),
            accentColor: PizzaRGBAColor(hex: 0xDDE4B6),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.mediumWholePieceDiameterFraction,
            regularBaseCount: 11,
            keywords: ["artichoke"]
        ),
        PizzaIngredient(
            id: "v_roasted_garlic",
            name: "Roasted Garlic",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .garlicBit,
            primaryColor: PizzaRGBAColor(hex: 0xEAD49C),
            secondaryColor: PizzaRGBAColor(hex: 0xB9934F),
            accentColor: PizzaRGBAColor(hex: 0xFBF0CF),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 16,
            keywords: ["roasted garlic", "whole garlic"]
        ),
        PizzaIngredient(
            id: "v_mama_lils",
            name: "Mama Lil's Sweet Hot Peppas",
            layer: .veggies,
            drawStyle: .wholePiece,
            artwork: .mamaLils,
            primaryColor: PizzaRGBAColor(hex: 0xD94526),
            secondaryColor: PizzaRGBAColor(hex: 0x9C2812),
            accentColor: PizzaRGBAColor(hex: 0xF49A42),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.smallWholePieceDiameterFraction,
            regularBaseCount: 14,
            keywords: ["mama lil"]
        )
    ]

    // MARK: - 6. Herbs & Spices (Tiny Bits)

    static let herbsAndSpices: [PizzaIngredient] = [
        PizzaIngredient(
            id: "h_oregano",
            name: "Oregano",
            layer: .herbsAndSpices,
            drawStyle: .tinyBits,
            artwork: .herbLeafFleck,
            primaryColor: PizzaRGBAColor(hex: 0x4B7532),
            secondaryColor: PizzaRGBAColor(hex: 0x2F4F1C),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.tinyBitDiameterFraction,
            regularBaseCount: 78,
            keywords: ["oregano"]
        ),
        PizzaIngredient(
            id: "h_rosemary",
            name: "Rosemary",
            layer: .herbsAndSpices,
            drawStyle: .tinyBits,
            artwork: .herbLeafFleck,
            primaryColor: PizzaRGBAColor(hex: 0x3D6A35),
            secondaryColor: PizzaRGBAColor(hex: 0x264820),
            pieceDiameterFraction: 0.028,
            regularBaseCount: 64,
            keywords: ["rosemary"]
        ),
        PizzaIngredient(
            id: "h_basil",
            name: "Basil",
            layer: .herbsAndSpices,
            drawStyle: .tinyBits,
            artwork: .herbLeafFleck,
            primaryColor: PizzaRGBAColor(hex: 0x388234),
            secondaryColor: PizzaRGBAColor(hex: 0x21581E),
            pieceDiameterFraction: 0.032,
            regularBaseCount: 54,
            keywords: ["basil"]
        ),
        PizzaIngredient(
            id: "h_cilantro",
            name: "Cilantro",
            layer: .herbsAndSpices,
            drawStyle: .tinyBits,
            artwork: .herbLeafFleck,
            primaryColor: PizzaRGBAColor(hex: 0x4CA146),
            secondaryColor: PizzaRGBAColor(hex: 0x2D7028),
            pieceDiameterFraction: 0.030,
            regularBaseCount: 58,
            keywords: ["cilantro"]
        ),
        PizzaIngredient(
            id: "h_chopped_garlic",
            name: "Chopped Garlic",
            layer: .herbsAndSpices,
            drawStyle: .tinyBits,
            artwork: .garlicBit,
            primaryColor: PizzaRGBAColor(hex: 0xF5E9C4),
            secondaryColor: PizzaRGBAColor(hex: 0xD6C08A),
            pieceDiameterFraction: 0.026,
            regularBaseCount: 62,
            keywords: ["chopped garlic", "garlic"]
        ),
        PizzaIngredient(
            id: "h_roasted_corn",
            name: "Roasted Corn",
            layer: .herbsAndSpices,
            drawStyle: .tinyBits,
            artwork: .roastedCornBit,
            primaryColor: PizzaRGBAColor(hex: 0xF4C430),
            secondaryColor: PizzaRGBAColor(hex: 0x8F5B14),
            pieceDiameterFraction: 0.038,
            regularBaseCount: 44,
            keywords: ["roasted corn", "corn"]
        ),
        PizzaIngredient(
            id: "h_salt_pepper",
            name: "Salt & Pepper",
            layer: .herbsAndSpices,
            drawStyle: .tinyBits,
            artwork: .saltPepperSpeck,
            primaryColor: PizzaRGBAColor(hex: 0x2A2A2A),
            secondaryColor: PizzaRGBAColor(hex: 0xF7F7F5),
            pieceDiameterFraction: 0.018,
            regularBaseCount: 95,
            keywords: ["salt", "sea salt"]
        ),
        PizzaIngredient(
            id: "h_chili_flakes",
            name: "Crushed Red Pepper Flakes",
            layer: .herbsAndSpices,
            drawStyle: .tinyBits,
            artwork: .chiliFlake,
            primaryColor: PizzaRGBAColor(hex: 0xB82218),
            secondaryColor: PizzaRGBAColor(hex: 0xE6B84D),
            pieceDiameterFraction: 0.024,
            regularBaseCount: 70,
            keywords: ["pepper flakes", "crushed red pepper", "chili flakes"]
        )
    ]

    // MARK: - 7. Finishers (Drizzles & Fresh Arugula)

    static let finishers: [PizzaIngredient] = [
        PizzaIngredient(
            id: "f_ranch",
            name: "Ranch Drizzle",
            layer: .finishers,
            drawStyle: .finishingSauce,
            artwork: .drizzleRibbon,
            primaryColor: PizzaRGBAColor(hex: 0xF9F6EE),
            secondaryColor: PizzaRGBAColor(hex: 0xE2DCCE),
            isWetSauce: true,
            keywords: ["ranch"]
        ),
        PizzaIngredient(
            id: "f_hot_honey",
            name: "Mike's Hot Honey",
            layer: .finishers,
            drawStyle: .finishingSauce,
            artwork: .drizzleRibbon,
            primaryColor: PizzaRGBAColor(hex: 0xDF8C28),
            secondaryColor: PizzaRGBAColor(hex: 0xB36514),
            isWetSauce: true,
            keywords: ["hot honey", "honey"]
        ),
        PizzaIngredient(
            id: "f_balsamic",
            name: "Balsamic Fig Glaze",
            layer: .finishers,
            drawStyle: .finishingSauce,
            artwork: .drizzleRibbon,
            primaryColor: PizzaRGBAColor(hex: 0x48221A),
            secondaryColor: PizzaRGBAColor(hex: 0x2B110B),
            isWetSauce: true,
            keywords: ["balsamic"]
        ),
        PizzaIngredient(
            id: "f_bbq_drizzle",
            name: "BBQ Drizzle",
            layer: .finishers,
            drawStyle: .finishingSauce,
            artwork: .drizzleRibbon,
            primaryColor: PizzaRGBAColor(hex: 0x6E2B1A),
            secondaryColor: PizzaRGBAColor(hex: 0x47180C),
            isWetSauce: true,
            keywords: ["bbq"]
        ),
        PizzaIngredient(
            id: "f_buffalo_drizzle",
            name: "Buffalo Drizzle",
            layer: .finishers,
            drawStyle: .finishingSauce,
            artwork: .drizzleRibbon,
            primaryColor: PizzaRGBAColor(hex: 0xEA581E),
            secondaryColor: PizzaRGBAColor(hex: 0xB83C0C),
            isWetSauce: true,
            keywords: ["buffalo"]
        ),
        PizzaIngredient(
            id: "f_pesto_drizzle",
            name: "Pesto Drizzle",
            layer: .finishers,
            drawStyle: .finishingSauce,
            artwork: .drizzleRibbon,
            primaryColor: PizzaRGBAColor(hex: 0x588832),
            secondaryColor: PizzaRGBAColor(hex: 0x3C611E),
            isWetSauce: true,
            keywords: ["pesto"]
        ),
        PizzaIngredient(
            id: "f_sriracha",
            name: "Sri-Rancha / Sriracha",
            layer: .finishers,
            drawStyle: .finishingSauce,
            artwork: .drizzleRibbon,
            primaryColor: PizzaRGBAColor(hex: 0xD63222),
            secondaryColor: PizzaRGBAColor(hex: 0x9C1C10),
            isWetSauce: true,
            keywords: ["sriracha", "sri-rancha"]
        ),
        PizzaIngredient(
            id: "f_arugula",
            name: "Fresh Arugula",
            layer: .finishers,
            drawStyle: .wholePiece,
            artwork: .arugula,
            primaryColor: PizzaRGBAColor(hex: 0x3D7E30),
            secondaryColor: PizzaRGBAColor(hex: 0x27591D),
            accentColor: PizzaRGBAColor(hex: 0x6AA859),
            pieceDiameterFraction: PizzaBuilderConfig.PieceSizing.largeWholePieceDiameterFraction,
            regularBaseCount: 12,
            keywords: ["arugula"]
        )
    ]
}
