//
//  PizzaBuilderViewModel.swift
//  MOD
//

import Combine
import CoreGraphics
import Foundation

// MARK: - Selection State

struct IngredientSelection: Identifiable, Hashable, Sendable {
    let ingredient: PizzaIngredient
    var amount: IngredientAmount
    var placement: IngredientPlacement

    var id: String { ingredient.id }
}

// MARK: - Render Snapshot Entry

struct RenderedIngredientLayer: Identifiable, Sendable {
    let selection: IngredientSelection
    let pieces: [PlacedToppingPiece]
    let normalizedPieceDiameter: CGFloat

    var id: String { selection.id }
}

// MARK: - ViewModel

@MainActor
final class PizzaBuilderViewModel: ObservableObject {
    @Published var pizzaSize: PizzaBuilderSize {
        didSet {
            guard oldValue != pizzaSize else { return }
            rebuildRenderedLayers()
        }
    }

    @Published private(set) var selectionsByID: [String: IngredientSelection] = [:]
    @Published var selectionRules: PizzaSelectionRules
    @Published private(set) var renderedLayers: [RenderedIngredientLayer] = []
    @Published private(set) var totalPieceCount: Int = 0

    private struct ScatterCacheKey: Hashable {
        let ingredientID: String
        let pizzaSize: PizzaBuilderSize
    }

    /// Cached full-pizza Extra-density Poisson sequences so amount/placement edits never reshuffle existing pieces.
    private var scatterCache: [ScatterCacheKey: [PlacedToppingPiece]] = [:]

    init(
        pizzaSize: PizzaBuilderSize = .medium,
        selectionRules: PizzaSelectionRules? = nil,
        initialSelections: [IngredientSelection] = []
    ) {
        self.pizzaSize = pizzaSize
        self.selectionRules = selectionRules ?? .default
        for selection in initialSelections {
            selectionsByID[selection.id] = selection
        }
        rebuildRenderedLayers()
    }

    // MARK: - Selection Queries

    var orderedSelections: [IngredientSelection] {
        selectionsByID.values.sorted { lhs, rhs in
            if lhs.ingredient.layer != rhs.ingredient.layer {
                return lhs.ingredient.layer < rhs.ingredient.layer
            }
            return lhs.ingredient.name < rhs.ingredient.name
        }
    }

    var activeCrust: IngredientSelection? {
        orderedSelections.first { $0.ingredient.layer == .crust }
    }

    var shouldUseCanvasRendering: Bool {
        totalPieceCount > PizzaBuilderConfig.Performance.canvasRenderingThreshold
    }

    var hasAnyHalfPlacement: Bool {
        orderedSelections.contains { $0.placement != .whole }
    }

    func isSelected(_ ingredientID: String) -> Bool {
        selectionsByID[ingredientID] != nil
    }

    func selection(for ingredientID: String) -> IngredientSelection? {
        selectionsByID[ingredientID]
    }

    func pieces(for ingredientID: String) -> [PlacedToppingPiece] {
        renderedLayers.first(where: { $0.id == ingredientID })?.pieces ?? []
    }

    // MARK: - Mutations

    func toggleIngredient(
        _ ingredient: PizzaIngredient,
        defaultAmount: IngredientAmount = .regular,
        defaultPlacement: IngredientPlacement = .whole
    ) {
        if selectionsByID[ingredient.id] != nil {
            selectionsByID.removeValue(forKey: ingredient.id)
            rebuildRenderedLayers()
            return
        }

        applySelectionLimitIfNeeded(for: ingredient.layer)
        selectionsByID[ingredient.id] = IngredientSelection(
            ingredient: ingredient,
            amount: defaultAmount,
            placement: defaultPlacement
        )
        rebuildRenderedLayers()
    }

    func selectIngredient(
        _ ingredient: PizzaIngredient,
        amount: IngredientAmount = .regular,
        placement: IngredientPlacement = .whole
    ) {
        if let existing = selectionsByID[ingredient.id] {
            var updated = existing
            updated.amount = amount
            updated.placement = placement
            selectionsByID[ingredient.id] = updated
        } else {
            applySelectionLimitIfNeeded(for: ingredient.layer)
            selectionsByID[ingredient.id] = IngredientSelection(
                ingredient: ingredient,
                amount: amount,
                placement: placement
            )
        }
        rebuildRenderedLayers()
    }

    func removeIngredient(_ ingredientID: String) {
        guard selectionsByID.removeValue(forKey: ingredientID) != nil else { return }
        rebuildRenderedLayers()
    }

    func setAmount(_ amount: IngredientAmount, for ingredientID: String) {
        guard var current = selectionsByID[ingredientID], current.amount != amount else { return }
        current.amount = amount
        selectionsByID[ingredientID] = current
        rebuildRenderedLayers()
    }

    func setPlacement(_ placement: IngredientPlacement, for ingredientID: String) {
        guard var current = selectionsByID[ingredientID], current.placement != placement else { return }
        current.placement = placement
        selectionsByID[ingredientID] = current
        rebuildRenderedLayers()
    }

    func clearToppings(keepingCrustAndSauce: Bool = false) {
        if keepingCrustAndSauce {
            selectionsByID = selectionsByID.filter {
                $0.value.ingredient.layer == .crust || $0.value.ingredient.layer == .sauce
            }
        } else {
            selectionsByID.removeAll()
        }
        rebuildRenderedLayers()
    }

    /// Syncs the builder view model from a `ProductModifiersResponse` selection state.
    func syncFromAPIModifierSelections(
        selectedOptions: [(group: ModifierOptionGroup, option: ModifierOption, amount: IngredientAmount, placement: IngredientPlacement)]
    ) {
        var nextSelections: [String: IngredientSelection] = [:]
        for item in selectedOptions {
            guard let ingredient = PizzaIngredientCatalog.resolve(option: item.option, in: item.group) else {
                continue
            }
            nextSelections[ingredient.id] = IngredientSelection(
                ingredient: ingredient,
                amount: item.amount,
                placement: item.placement
            )
        }
        selectionsByID = nextSelections
        rebuildRenderedLayers()
    }

    // MARK: - Rules Enforcement

    private func applySelectionLimitIfNeeded(for layer: PizzaLayer) {
        guard let maxLimit = selectionRules.maxSelections(for: layer), maxLimit > 0 else {
            return
        }

        let currentInLayer = orderedSelections.filter { $0.ingredient.layer == layer }
        guard currentInLayer.count >= maxLimit else { return }

        let excessCount = (currentInLayer.count - maxLimit) + 1
        for item in currentInLayer.prefix(excessCount) {
            selectionsByID.removeValue(forKey: item.id)
        }
    }

    // MARK: - Scatter Computation & Caching

    private func rebuildRenderedLayers() {
        var nextLayers: [RenderedIngredientLayer] = []
        var pieceSum = 0

        for selection in orderedSelections {
            let ingredient = selection.ingredient
            let normalizedDiameter = normalizedPieceDiameter(for: ingredient)

            switch ingredient.drawStyle {
            case .crust, .baseSauce, .finishingSauce:
                nextLayers.append(
                    RenderedIngredientLayer(
                        selection: selection,
                        pieces: [],
                        normalizedPieceDiameter: normalizedDiameter
                    )
                )

            case .shreddedCheese, .wholePiece, .tinyBits:
                let fullSequence = cachedFullDiskPieces(for: ingredient, normalizedDiameter: normalizedDiameter)
                let visibleCount = targetVisibleCount(for: selection)
                let filtered = fullSequence.filter { selection.placement.contains(normalizedX: $0.normalizedX) }
                let sliced = Array(filtered.prefix(visibleCount))
                pieceSum += sliced.count
                nextLayers.append(
                    RenderedIngredientLayer(
                        selection: selection,
                        pieces: sliced,
                        normalizedPieceDiameter: normalizedDiameter
                    )
                )
            }
        }

        renderedLayers = nextLayers
        totalPieceCount = pieceSum
    }

    private func cachedFullDiskPieces(
        for ingredient: PizzaIngredient,
        normalizedDiameter: CGFloat
    ) -> [PlacedToppingPiece] {
        let key = ScatterCacheKey(ingredientID: ingredient.id, pizzaSize: pizzaSize)
        if let cached = scatterCache[key] {
            return cached
        }

        let maxExtraWholeCount = max(
            1,
            Int(round(Double(ingredient.regularBaseCount) * pizzaSize.areaMultiplier * IngredientAmount.extra.countMultiplier))
        )
        // Oversample slightly so left-half / right-half Extra slices have enough candidates without reshuffling.
        let cacheCapacityCount = Int(ceil(Double(maxExtraWholeCount) * PizzaBuilderConfig.Scatter.halfCacheOversamplingFactor))

        let pieceRadius = normalizedDiameter * 0.5
        let maxRadius = max(
            0.05,
            1.0 - pieceRadius - PizzaBuilderConfig.Scatter.crustEdgeInsetNormalized
        )

        let minDistanceMultiplier: CGFloat
        switch ingredient.drawStyle {
        case .wholePiece:
            minDistanceMultiplier = PizzaBuilderConfig.Scatter.wholePieceMinDistanceMultiplier
        case .tinyBits:
            minDistanceMultiplier = PizzaBuilderConfig.Scatter.tinyBitMinDistanceMultiplier
        case .shreddedCheese:
            minDistanceMultiplier = PizzaBuilderConfig.Scatter.cheeseStrandMinDistanceMultiplier
        case .crust, .baseSauce, .finishingSauce:
            minDistanceMultiplier = 1.0
        }

        let minDistance = max(0.015, pieceRadius * minDistanceMultiplier)

        let request = ScatterRequest(
            seed: "mod.pizza.\(ingredient.id).\(pizzaSize.rawValue)",
            targetCount: cacheCapacityCount,
            minDistance: minDistance,
            maxRadius: maxRadius
        )
        let generated = PizzaScatterGenerator.generate(request: request)
        scatterCache[key] = generated
        return generated
    }

    private func targetVisibleCount(for selection: IngredientSelection) -> Int {
        let raw = Double(selection.ingredient.regularBaseCount)
            * pizzaSize.areaMultiplier
            * selection.amount.countMultiplier
            * selection.placement.areaFraction
        return max(1, Int(round(raw)))
    }

    private func normalizedPieceDiameter(for ingredient: PizzaIngredient) -> CGFloat {
        ingredient.pieceDiameterFraction / PizzaBuilderConfig.Layout.sauceAreaRatio
    }
}
