//
//  PizzaBuilderConfig.swift
//  MOD
//

import CoreGraphics
import Foundation

// MARK: - Pizza Size

enum PizzaBuilderSize: String, CaseIterable, Identifiable, Sendable {
    case small = "Small"
    case medium = "Medium"
    case large = "Large"

    var id: String { rawValue }

    var displayLabel: String {
        switch self {
        case .small: return "Mini (6\")"
        case .medium: return "MOD (11\")"
        case .large: return "Large (14\")"
        }
    }

    var diameterMultiplier: CGFloat {
        switch self {
        case .small: return PizzaBuilderConfig.Sizes.smallDiameterMultiplier
        case .medium: return PizzaBuilderConfig.Sizes.mediumDiameterMultiplier
        case .large: return PizzaBuilderConfig.Sizes.largeDiameterMultiplier
        }
    }

    /// Area scales with the square of diameter so visual topping density remains consistent.
    var areaMultiplier: Double {
        let ratio = Double(diameterMultiplier / PizzaBuilderConfig.Sizes.mediumDiameterMultiplier)
        return ratio * ratio
    }
}

// MARK: - Amount & Placement

enum IngredientAmount: String, CaseIterable, Identifiable, Sendable {
    case light = "Light"
    case regular = "Regular"
    case extra = "Extra"

    var id: String { rawValue }

    var countMultiplier: Double {
        switch self {
        case .light: return PizzaBuilderConfig.Amounts.lightMultiplier
        case .regular: return PizzaBuilderConfig.Amounts.regularMultiplier
        case .extra: return PizzaBuilderConfig.Amounts.extraMultiplier
        }
    }

    var sauceOpacity: Double {
        switch self {
        case .light: return PizzaBuilderConfig.Amounts.lightSauceOpacity
        case .regular: return PizzaBuilderConfig.Amounts.regularSauceOpacity
        case .extra: return PizzaBuilderConfig.Amounts.extraSauceOpacity
        }
    }

    var drizzleStrokeScale: CGFloat {
        switch self {
        case .light: return PizzaBuilderConfig.Amounts.lightDrizzleScale
        case .regular: return PizzaBuilderConfig.Amounts.regularDrizzleScale
        case .extra: return PizzaBuilderConfig.Amounts.extraDrizzleScale
        }
    }
}

enum IngredientPlacement: String, CaseIterable, Identifiable, Sendable {
    case whole = "Whole"
    case left = "Left ½"
    case right = "Right ½"

    var id: String { rawValue }

    var areaFraction: Double {
        switch self {
        case .whole: return 1.0
        case .left, .right: return 0.5
        }
    }

    func contains(normalizedX: CGFloat, centerDeadband: CGFloat = PizzaBuilderConfig.Scatter.halfBoundaryInset) -> Bool {
        switch self {
        case .whole: return true
        case .left: return normalizedX <= -centerDeadband
        case .right: return normalizedX >= centerDeadband
        }
    }
}

// MARK: - Configurable Selection Rules

struct PizzaSelectionRules: Sendable, Equatable {
    var maxPerLayer: [PizzaLayer: Int]

    init(
        maxCrusts: Int? = 1,
        maxBaseSauces: Int? = 1,
        maxCheeses: Int? = nil,
        maxMeats: Int? = nil,
        maxVeggies: Int? = nil,
        maxHerbsAndSpices: Int? = nil,
        maxFinishers: Int? = nil
    ) {
        var limits: [PizzaLayer: Int] = [:]
        if let maxCrusts { limits[.crust] = maxCrusts }
        if let maxBaseSauces { limits[.sauce] = maxBaseSauces }
        if let maxCheeses { limits[.cheese] = maxCheeses }
        if let maxMeats { limits[.meats] = maxMeats }
        if let maxVeggies { limits[.veggies] = maxVeggies }
        if let maxHerbsAndSpices { limits[.herbsAndSpices] = maxHerbsAndSpices }
        if let maxFinishers { limits[.finishers] = maxFinishers }
        self.maxPerLayer = limits
    }

    static let `default` = PizzaSelectionRules()

    func maxSelections(for layer: PizzaLayer) -> Int? {
        maxPerLayer[layer]
    }
}

// MARK: - Centralized Tuning Constants

enum PizzaBuilderConfig {
    enum Layout {
        static let defaultCanvasDiameter: CGFloat = 240
        static let sauceAreaRatio: CGFloat = 0.77
        static let sauceEdgeFeatherStart: CGFloat = 0.89
        static let crustRimWidthRatio: CGFloat = 0.115
        static let halfDividerDash: [CGFloat] = [5, 4]
        static let halfDividerLineWidth: CGFloat = 1.5
        static let halfDividerOpacity: Double = 0.85
    }

    enum Sizes {
        static let smallDiameterMultiplier: CGFloat = 0.82
        static let mediumDiameterMultiplier: CGFloat = 1.0
        static let largeDiameterMultiplier: CGFloat = 1.18
    }

    enum Amounts {
        static let lightMultiplier: Double = 0.5
        static let regularMultiplier: Double = 1.0
        static let extraMultiplier: Double = 1.6
        static let lightSauceOpacity: Double = 0.65
        static let regularSauceOpacity: Double = 0.88
        static let extraSauceOpacity: Double = 1.0
        static let lightDrizzleScale: CGFloat = 0.78
        static let regularDrizzleScale: CGFloat = 1.0
        static let extraDrizzleScale: CGFloat = 1.28
    }

    enum Scatter {
        static let crustEdgeInsetNormalized: CGFloat = 0.04
        static let halfBoundaryInset: CGFloat = 0.02
        static let scaleJitterRange: ClosedRange<CGFloat> = 0.9...1.1
        static let rotationRangeDegrees: ClosedRange<Double> = 0.0...360.0
        static let variantCount: Int = 3
        static let poissonMaxAttemptsPerActivePoint: Int = 30
        static let overlapRelaxationFactor: CGFloat = 0.86
        static let maxRelaxationPasses: Int = 5
        static let wholePieceMinDistanceMultiplier: CGFloat = 1.55
        static let tinyBitMinDistanceMultiplier: CGFloat = 1.40
        static let cheeseStrandMinDistanceMultiplier: CGFloat = 1.28
        static let halfCacheOversamplingFactor: Double = 1.35
    }

    enum PieceSizing {
        static let defaultWholePieceDiameterFraction: CGFloat = 0.095
        static let smallWholePieceDiameterFraction: CGFloat = 0.076
        static let mediumWholePieceDiameterFraction: CGFloat = 0.092
        static let largeWholePieceDiameterFraction: CGFloat = 0.105
        static let tinyBitDiameterFraction: CGFloat = 0.024
        static let cheeseStrandWidthFraction: CGFloat = 0.072
        static let cheeseStrandHeightFraction: CGFloat = 0.024
        static let cheeseMeltOpacity: Double = 0.78
    }

    enum PieceCounts {
        static let wholePieceRegularBase: Int = 14
        static let smallPieceRegularBase: Int = 18
        static let tinyBitsRegularBase: Int = 78
        static let cheeseStrandsRegularBase: Int = 88
    }

    enum Shadows {
        static let crustShadowOpacity: Double = 0.24
        static let crustShadowRadius: CGFloat = 10
        static let crustShadowOffsetY: CGFloat = 5
        static let pieceShadowOpacity: Double = 0.30
        static let pieceShadowRadius: CGFloat = 2.2
        static let pieceShadowOffsetY: CGFloat = 1.6
    }

    enum Animation {
        static let pieceSpringResponse: Double = 0.38
        static let pieceSpringDamping: Double = 0.72
        static let pieceEntryScale: CGFloat = 0.25
        static let pieceStaggerStep: Double = 0.012
        static let maxTotalStaggerDelay: Double = 0.26
        static let drizzleDrawDuration: Double = 0.55
        static let sauceTransitionDuration: Double = 0.30
        static let slowRotationDegreesPerSecond: Double = 8.0
    }

    enum Drizzle {
        static let waveCount: Int = 6
        static let amplitudeFraction: CGFloat = 0.11
        static let baseLineWidthFraction: CGFloat = 0.018
        static let horizontalInsetFraction: CGFloat = 0.10
        static let verticalInsetFraction: CGFloat = 0.14
        static let highlightLineWidthRatio: CGFloat = 0.35
        static let highlightOpacity: Double = 0.30
    }

    enum Performance {
        static let canvasRenderingThreshold: Int = 500
    }
}
