//
//  MenuCustomizationView.swift
//  MOD
//
//  Created by Rajpal singh on 17/11/26.
//

import SwiftUI

// MARK: - Recipe Style Enum

enum RecipeStyle: String, CaseIterable, Identifiable {
    case whole = "Whole pizza"
    case halfAndHalf = "Half & half"
    
    var id: String { rawValue }
}

// MARK: - Topping Portion & Amount Enums

enum ToppingPortion: String, CaseIterable, Identifiable, Hashable {
    case left = "Left ½"
    case whole = "Whole"
    case right = "Right ½"
    
    var id: String { rawValue }
    
    var shortTitle: String { rawValue }
    
    var calorieMultiplier: Double {
        switch self {
        case .left, .right: return 0.5
        case .whole: return 1.0
        }
    }
}

enum ToppingAmount: String, CaseIterable, Identifiable, Hashable {
    case light = "Light"
    case regular = "Regular"
    case extra = "Extra"
    
    var id: String { rawValue }
    
    var calorieMultiplier: Double {
        switch self {
        case .light: return 0.5
        case .regular: return 1.0
        case .extra: return 1.5
        }
    }
}

// MARK: - Topping Category Enum

enum ToppingCategory: String, CaseIterable, Identifiable {
    case cheese = "CHEESE"
    case meat = "MEATS"
    case veggie = "VEGGIES & MORE"
    case finish = "FINISHES (AFTER BAKE)"
    
    var id: String { rawValue }
    
    var subtitle: String {
        switch self {
        case .cheese: return "Free unlimited"
        case .meat: return "Free unlimited"
        case .veggie: return "Free unlimited"
        case .finish: return "Added after bake"
        }
    }
}

// MARK: - Customizable Topping Model

struct CustomizableTopping: Identifiable, Hashable {
    let id: String
    let name: String
    let category: ToppingCategory
    let baseCalories: Int
    let dotColor: Color
    var imageName: String? = nil
    var isSelected: Bool = false
    var portion: ToppingPortion = .whole
    var amount: ToppingAmount = .regular
    
    var calculatedCalories: Int {
        guard isSelected else { return 0 }
        let raw = Double(baseCalories) * portion.calorieMultiplier * amount.calorieMultiplier
        return Int(round(raw))
    }
    
    var assetImageName: String? {
        if let custom = imageName, !custom.isEmpty { return custom }
        let lower = name.lowercased()
        
        // Cheeses
        if lower.contains("mozzarella") { return "moz" }
        if lower.contains("asiago") { return "as" }
        if lower.contains("parmesan") { return "farm" }
        if lower.contains("cheddar") { return "ch" }
        if lower.contains("feta") { return "fe" }
        if lower.contains("gorgonzola") { return "gonz" }
        if lower.contains("ricotta") { return "rico" }
        if lower.contains("dairy-free") || lower.contains("plant-based cheese") { return "plantCH" }
        
        // Meats
        if lower.contains("pepperoni") { return "per" }
        if lower.contains("italian sausage") { return "ISas" }
        if lower.contains("chicken sausage") { return "suS" }
        if lower.contains("canadian bacon") { return "CB" }
        if lower.contains("bacon") { return "Bac" }
        if lower.contains("grilled chicken") || lower.contains("chicken") { return "chicken" }
        if lower.contains("salami") { return "Saucisson sec" }
        if lower.contains("plant-based sausage") { return "plantC" }
        
        // Veggies
        if lower.contains("red onion") { return "Red Onion" }
        if lower.contains("kalamata") || lower.contains("black olive") { return "Black Olives" }
        if lower.contains("roasted red pepper") { return "Red Pepper Roasted" }
        if lower.contains("mushroom") { return "Mushroom" }
        if lower.contains("garlic") { return "Garlic Roasted" }
        if lower.contains("spinach") { return "Spinach" }
        if lower.contains("tomato") { return "Tomato Sliced" }
        if lower.contains("jalape") { return "Jalapeños" }
        if lower.contains("pineapple") { return "Pineapple" }
        if lower.contains("broccoli") { return "Broccoli" }
        if lower.contains("basil") { return "Basil" }
        if lower.contains("corn") { return "Corn Roasted" }
        if lower.contains("arugula") { return "Arugula" }
        if lower.contains("green pepper") { return "Green Bell Peppers" }
        if lower.contains("artichoke") { return "Arugula" }
        if lower.contains("mama lil") { return "Mama Lil's Sweet Hot Peppas" }
        
        // Finishes
        if lower.contains("balsamic") { return "Balsamic Fig Glaze" }
        if lower.contains("honey") { return "Mike's Hot Honey" }
        if lower.contains("bbq") { return "BBQ" }
        if lower.contains("buffalo") { return "red" }
        if lower.contains("pesto") { return "pesto" }
        if lower.contains("ranch") { return "Ranch" }
        if lower.contains("sri-racha") || lower.contains("sriracha") { return "Sriracha" }
        if lower.contains("pepper flakes") { return "Crushed Red Pepper Flakes" }
        if lower.contains("salt") { return "Sea Salt & Pepper" }
        if lower.contains("oregano") { return "Oregano" }
        
        return nil
    }
}

// MARK: - Pizza Size Enum

enum PizzaSize: String, CaseIterable, Identifiable {
    case mini = "Mini"
    case mod = "MOD"
    case mega = "Mega"
    
    var id: String { rawValue }
    
    var dimensionText: String {
        switch self {
        case .mini: return "6\""
        case .mod: return "11\""
        case .mega: return "11\" thick"
        }
    }
    
    var priceText: String {
        switch self {
        case .mini: return "$8.99"
        case .mod: return "$10.99"
        case .mega: return "$13.99"
        }
    }
    
    var basePrice: Double {
        switch self {
        case .mini: return 8.99
        case .mod: return 10.99
        case .mega: return 13.99
        }
    }
    
    var baseCalories: Int {
        switch self {
        case .mini: return 480
        case .mod: return 680
        case .mega: return 980
        }
    }
}

// MARK: - MenuCustomizationView

struct MenuCustomizationView: View {
    
    // MARK: - Customization Target Info
    
    var productId: Int64? = nil
    var vendorId: Int64? = nil
    var editingBasketProductId: Int64? = nil
    var initialQuantity: Int = 1
    var initialSelectedChoiceIds: Set<Int64> = []
    var initialSpecialInstructions: String = ""
    var initialRecipient: String? = nil
    var initialCustomData: String? = nil
    var initialChoiceCustomFields: [BasketChoiceCustomFieldRequest]? = nil
    var isUpsell: Bool? = nil
    var source: String? = nil
    var pizzaTitle: String = "BUILD YOUR PIZZA"
    var pizzaCategory: String = "PIZZAS"
    var pizzaDescription: String = "Build your own with 40+ toppings and 8 finishing sauces — all for one price. Supports independent half-and-half recipes."
    var pizzaImageName: String = "PizzaOn"
    var productImageURL: URL? = nil
    var itemPrice: String? = nil
    var showRecipeStyle: Bool = false
    
    // MARK: - Callbacks
    
    var onBack: (() -> Void)? = nil
    var onAddToCart: ((Int, Double, Int) -> Void)? = nil
    var onStarTap: (() -> Void)? = nil
    var onCartTap: (() -> Void)? = nil
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var menuViewModel = MenuViewModel()
    @ObservedObject private var cartViewModel = CartViewModel.shared
    @ObservedObject private var homeViewModel = HomeViewModel.shared
    
    // MARK: - Configuration State
    
    @State private var recipeStyle: RecipeStyle = .whole
    @State private var quantity: Int = 1
    @State private var specialInstructions: String = ""
    @State private var showAddedToast: Bool = false
    @State private var showBasketErrorAlert: Bool = false
    @State private var basketAlertMessage: String = ""
    @State private var didAddToCartSuccessfully: Bool = false
    @State private var isCustomBuildActive: Bool = false
    @State private var selectedModifierOptionsByGroup: [Int64: [Int64]] = [:]
    @State private var apiOptionAmounts: [Int64: ToppingAmount] = [:]
    @State private var initializedModifierKey: String = ""
    @StateObject private var pizzaBuilderViewModel = PizzaBuilderViewModel(pizzaSize: .small)
    
    // MARK: - Initializer Supporting API Product Customization
    
    init(
        productId: Int64? = nil,
        vendorId: Int64? = nil,
        editingBasketProductId: Int64? = nil,
        initialQuantity: Int = 1,
        initialSelectedChoiceIds: Set<Int64> = [],
        initialSpecialInstructions: String = "",
        initialRecipient: String? = nil,
        initialCustomData: String? = nil,
        initialChoiceCustomFields: [BasketChoiceCustomFieldRequest]? = nil,
        isUpsell: Bool? = nil,
        source: String? = nil,
        pizzaTitle: String = "",
        pizzaCategory: String = "",
        pizzaDescription: String = "",
        pizzaImageName: String = "",
        productImageURL: URL? = nil,
        itemPrice: String? = nil,
        showRecipeStyle: Bool = false,
        onBack: (() -> Void)? = nil,
        onAddToCart: ((Int, Double, Int) -> Void)? = nil,
        onStarTap: (() -> Void)? = nil,
        onCartTap: (() -> Void)? = nil
    ) {
        self.productId = productId
        self.vendorId = vendorId
        self.editingBasketProductId = editingBasketProductId
        self.initialQuantity = max(1, initialQuantity)
        self.initialSelectedChoiceIds = initialSelectedChoiceIds
        self.initialSpecialInstructions = initialSpecialInstructions
        self.initialRecipient = initialRecipient
        self.initialCustomData = initialCustomData
        self.initialChoiceCustomFields = initialChoiceCustomFields
        self.isUpsell = isUpsell
        self.source = source
        self.pizzaTitle = pizzaTitle
        self.pizzaCategory = pizzaCategory
        self.pizzaDescription = pizzaDescription
        self.pizzaImageName = pizzaImageName
        self.productImageURL = productImageURL
        self.itemPrice = itemPrice
        self.showRecipeStyle = showRecipeStyle
        self.onBack = onBack
        self.onAddToCart = onAddToCart
        self.onStarTap = onStarTap
        self.onCartTap = onCartTap
        
        _recipeStyle = State(initialValue: .whole)
        _quantity = State(initialValue: max(1, initialQuantity))
        _specialInstructions = State(initialValue: initialSpecialInstructions)
    }
    
    // MARK: - Salad Detection
    
    var isSalad: Bool {
        pizzaCategory.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().contains("SALAD") ||
        pizzaTitle.uppercased().contains("SALAD")
    }
    
    // MARK: - API Modifiers Resolution & Calculations

    private var resolvedProductMatch: (id: Int64, imageURL: URL?, price: String?)? {
        homeViewModel.menuProductMatch(forTitle: pizzaTitle)
    }

    private var resolvedProductId: Int64? {
        productId ?? resolvedProductMatch?.id
    }

    private var resolvedVendorId: Int64? {
        if let vendorId, vendorId > 0 { return vendorId }
        if let selectedId = homeViewModel.selectedRestaurantId, selectedId > 0 {
            return Int64(selectedId)
        }
        if let menuRestId = homeViewModel.menuResturentId,
           let parsed = Int64(menuRestId), parsed > 0 {
            return parsed
        }
        if let nearestId = homeViewModel.nearestRestaurant?.id, nearestId > 0 {
            return Int64(nearestId)
        }
        return nil
    }

    private var resolvedProductImageURL: URL? {
        productImageURL ?? resolvedProductMatch?.imageURL
    }

    private var activeOptionGroupEntries: [(id: Int64, group: ModifierOptionGroup)] {
        guard let resolvedId = resolvedProductId,
              menuViewModel.modifierProductID == String(resolvedId),
              let rawGroups = menuViewModel.productModifiers?.optionGroups else {
            return []
        }

        let selectedOptionIds = Set(selectedModifierOptionsByGroup.values.flatMap { $0 })
        var visibleEntries: [(id: Int64, group: ModifierOptionGroup)] = []
        var seenGroupIds = Set<Int64>()

        func appendNestedChildGroups(for group: ModifierOptionGroup, groupId: Int64) {
            let validOptions = activeOptions(in: group)
            let selectedInThisGroup = Set(selectedModifierOptionsByGroup[groupId] ?? [])
            for (optIdx, option) in validOptions.enumerated() {
                let optId = effectiveOptionId(for: option, groupId: groupId, index: optIdx)
                guard selectedInThisGroup.contains(optId), let nested = option.modifiers else { continue }
                for (childIdx, child) in nested.enumerated() {
                    guard let childGroup = child.asOptionGroup(),
                          childGroup.availability?.isDisabled != true,
                          !activeOptions(in: childGroup).isEmpty else { continue }
                    let childId = childGroup.id ?? (groupId * 1_000 + Int64(childIdx + 1))
                    if seenGroupIds.insert(childId).inserted {
                        visibleEntries.append((childId, childGroup))
                        appendNestedChildGroups(for: childGroup, groupId: childId)
                    }
                }
            }
        }

        for (index, group) in rawGroups.enumerated() {
            guard group.availability?.isDisabled != true else { continue }
            let effId = effectiveGroupId(for: group, index: index)

            if let parentId = group.parentChoiceID, parentId > 0, !selectedOptionIds.contains(parentId) {
                continue
            }

            let validOptions = activeOptions(in: group)
            guard !validOptions.isEmpty else { continue }

            if seenGroupIds.insert(effId).inserted {
                visibleEntries.append((effId, group))
            }

            appendNestedChildGroups(for: group, groupId: effId)
        }

        return visibleEntries
    }

    private var activeOptionGroups: [ModifierOptionGroup] {
        activeOptionGroupEntries.map(\.group)
    }

    private func effectiveGroupId(for group: ModifierOptionGroup, index: Int) -> Int64 {
        group.id ?? Int64(100_000 + index)
    }

    private func effectiveOptionId(for option: ModifierOption, groupId: Int64, index: Int) -> Int64 {
        option.id ?? (groupId * 1_000 + Int64(index + 1))
    }

    private var hasLoadedAPIModifiers: Bool {
        !activeOptionGroups.isEmpty
    }

    private var hasReceivedEmptyAPIModifiers: Bool {
        guard let resolvedId = resolvedProductId,
              menuViewModel.modifierProductID == String(resolvedId),
              !menuViewModel.isModifierLoading,
              menuViewModel.modifierErrorMessage == nil else {
            return false
        }
        return activeOptionGroups.isEmpty
    }

    private func activeOptions(in group: ModifierOptionGroup) -> [ModifierOption] {
        (group.options ?? []).filter { option in
            guard option.availability?.isDisabled != true else { return false }
            let name = option.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return !name.isEmpty
        }
    }

    private func minSelectCount(for group: ModifierOptionGroup) -> Int {
        if let raw = group.minSelects?.trimmingCharacters(in: .whitespacesAndNewlines),
           let parsed = Int(raw) {
            return max(0, parsed)
        }
        return group.mandatory == true ? 1 : 0
    }

    private func maxSelectCount(for group: ModifierOptionGroup) -> Int? {
        if let raw = group.maxSelects?.trimmingCharacters(in: .whitespacesAndNewlines),
           let parsed = Int(raw), parsed > 0 {
            return parsed
        }
        return nil
    }

    private func isSingleSelectGroup(_ group: ModifierOptionGroup) -> Bool {
        if let maxCount = maxSelectCount(for: group) {
            return maxCount == 1
        }
        let descLower = (group.description ?? "").lowercased()
        if descLower.contains("size")
            || descLower.contains("crust")
            || descLower.contains("sauce") && !descLower.contains("finishing")
            || descLower.contains("green")
            || descLower.contains("dressing")
            || descLower.contains("base") {
            return true
        }
        if group.mandatory == true {
            return activeOptions(in: group).count <= 6
        }
        return false
    }

    private func initializeDefaultSelectionsIfNeeded() {
        guard let resolvedId = resolvedProductId,
              menuViewModel.modifierProductID == String(resolvedId),
              let rawGroups = menuViewModel.productModifiers?.optionGroups,
              !rawGroups.isEmpty else { return }

        let key = "\(resolvedId)_\(rawGroups.count)"
        guard initializedModifierKey != key else { return }

        var initialSelections: [Int64: [Int64]] = [:]

        let isEditingMode = editingBasketProductId != nil

        func defaultOptionIds(for group: ModifierOptionGroup, groupId: Int64) -> [Int64] {
            let options = activeOptions(in: group)
            guard !options.isEmpty else { return [] }
            var chosen: [Int64] = []

            if isEditingMode {
                for (optIdx, opt) in options.enumerated() {
                    if let optApiId = opt.id, initialSelectedChoiceIds.contains(optApiId) {
                        chosen.append(effectiveOptionId(for: opt, groupId: groupId, index: optIdx))
                    }
                }
                let minRequired = minSelectCount(for: group)
                if chosen.count < minRequired {
                    for (optIdx, opt) in options.enumerated() where opt.isDefault == true {
                        let optId = effectiveOptionId(for: opt, groupId: groupId, index: optIdx)
                        if !chosen.contains(optId) {
                            chosen.append(optId)
                            if chosen.count >= minRequired { break }
                        }
                    }
                }
                if chosen.count < minRequired {
                    for (optIdx, opt) in options.enumerated() {
                        let optId = effectiveOptionId(for: opt, groupId: groupId, index: optIdx)
                        if !chosen.contains(optId) {
                            chosen.append(optId)
                            if chosen.count >= minRequired { break }
                        }
                    }
                }
            } else {
                let descLower = (group.description ?? "").lowercased()
                let isSizeGroup = descLower.contains("size")

                if isSizeGroup {
                    if let miniMatch = options.enumerated().first(where: {
                        ($0.element.name ?? "").lowercased().contains("mini")
                    }) {
                        chosen.append(effectiveOptionId(for: miniMatch.element, groupId: groupId, index: miniMatch.offset))
                    } else if let defaultMatch = options.enumerated().first(where: { $0.element.isDefault == true }) {
                        chosen.append(effectiveOptionId(for: defaultMatch.element, groupId: groupId, index: defaultMatch.offset))
                    } else if let firstOption = options.first {
                        chosen.append(effectiveOptionId(for: firstOption, groupId: groupId, index: 0))
                    }
                } else if isSalad {
                    for (optIdx, opt) in options.enumerated() where opt.isDefault == true {
                        chosen.append(effectiveOptionId(for: opt, groupId: groupId, index: optIdx))
                    }
                    let minRequired = minSelectCount(for: group)
                    if chosen.count < minRequired {
                        for (optIdx, opt) in options.enumerated() {
                            let optId = effectiveOptionId(for: opt, groupId: groupId, index: optIdx)
                            if !chosen.contains(optId) {
                                chosen.append(optId)
                                if chosen.count >= minRequired { break }
                            }
                        }
                    }
                }
            }

            if isSingleSelectGroup(group), chosen.count > 1, let first = chosen.first {
                chosen = [first]
            }
            return chosen
        }

        // Multi-pass so parentChoiceID and nested child groups unlock and get defaults too
        for _ in 0..<5 {
            var addedAny = false
            let selectedIds = Set(initialSelections.values.flatMap { $0 })

            for (index, group) in rawGroups.enumerated() {
                guard group.availability?.isDisabled != true else { continue }
                if let parentId = group.parentChoiceID, parentId > 0, !selectedIds.contains(parentId) {
                    continue
                }
                let effId = effectiveGroupId(for: group, index: index)
                if initialSelections[effId] == nil {
                    let chosen = defaultOptionIds(for: group, groupId: effId)
                    if !chosen.isEmpty {
                        initialSelections[effId] = chosen
                        addedAny = true
                    }
                }

                // Also initialize defaults for nested option.modifiers groups
                let selectedInThisGroup = Set(initialSelections[effId] ?? [])
                for (optIdx, opt) in activeOptions(in: group).enumerated() {
                    let optId = effectiveOptionId(for: opt, groupId: effId, index: optIdx)
                    guard selectedInThisGroup.contains(optId), let nested = opt.modifiers else { continue }
                    for (childIdx, child) in nested.enumerated() {
                        guard let childGroup = child.asOptionGroup(),
                              childGroup.availability?.isDisabled != true else { continue }
                        let childId = childGroup.id ?? (effId * 1_000 + Int64(childIdx + 1))
                        if initialSelections[childId] == nil {
                            let childChosen = defaultOptionIds(for: childGroup, groupId: childId)
                            if !childChosen.isEmpty {
                                initialSelections[childId] = childChosen
                                addedAny = true
                            }
                        }
                    }
                }
            }

            if !addedAny { break }
        }

        selectedModifierOptionsByGroup = initialSelections
        apiOptionAmounts = [:]
        initializedModifierKey = key
        if !isSalad {
            isCustomBuildActive = true
        }
        syncPizzaBuilderFromAPISelections()
    }

    private func toggleOption(_ optionId: Int64, in group: ModifierOptionGroup, groupId: Int64) {
        var current = selectedModifierOptionsByGroup[groupId] ?? []
        let minReq = minSelectCount(for: group)
        let maxAllowed = maxSelectCount(for: group)

        if isSingleSelectGroup(group) {
            if current.contains(optionId) {
                if minReq == 0 {
                    current.removeAll()
                }
            } else {
                current = [optionId]
            }
        } else {
            if let idx = current.firstIndex(of: optionId) {
                if current.count > minReq {
                    current.remove(at: idx)
                    apiOptionAmounts.removeValue(forKey: optionId)
                }
            } else {
                if let maxAllowed, current.count >= maxAllowed {
                    if maxAllowed == 1 {
                        current = [optionId]
                    } else {
                        let removed = current.removeFirst()
                        apiOptionAmounts.removeValue(forKey: removed)
                        current.append(optionId)
                    }
                } else {
                    current.append(optionId)
                }
            }
        }

        selectedModifierOptionsByGroup[groupId] = current
        isCustomBuildActive = true
    }

    private var selectedAPIOptionEntries: [(group: ModifierOptionGroup, groupId: Int64, option: ModifierOption, optionId: Int64)] {
        var entries: [(ModifierOptionGroup, Int64, ModifierOption, Int64)] = []
        for entry in activeOptionGroupEntries {
            let groupId = entry.id
            let group = entry.group
            let selectedIds = selectedModifierOptionsByGroup[groupId] ?? []
            let options = activeOptions(in: group)
            for (optIdx, opt) in options.enumerated() {
                let optId = effectiveOptionId(for: opt, groupId: groupId, index: optIdx)
                if selectedIds.contains(optId) {
                    entries.append((group, groupId, opt, optId))
                }
            }
        }
        return entries
    }

    private var selectedSizeOptionTitle: String? {
        selectedAPIOptionEntries.first { entry in
            (entry.group.description ?? "").lowercased().contains("size")
        }?.option.name?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canvasPizzaSize: PizzaSize {
        let lower = (selectedSizeOptionTitle ?? "").lowercased()
        if lower.contains("mega") { return .mega }
        if lower.contains("mini") { return .mini }
        return .mod
    }

    private var canvasSauceId: String {
        guard let sauceOption = selectedAPIOptionEntries.first(where: { entry in
            let g = (entry.group.description ?? "").lowercased()
            return g.contains("sauce") && !g.contains("finish")
        })?.option.name?.lowercased() else {
            return "s_no_sauce"
        }
        if sauceOption.contains("no sauce") { return "s_no_sauce" }
        if sauceOption.contains("spicy tomato") { return "s_spicy_tomato" }
        if sauceOption.contains("tomato") { return "s_tomato" }
        if sauceOption.contains("alfredo") { return "s_creamy_alfredo" }
        if sauceOption.contains("bbq") { return "s_bbq" }
        if sauceOption.contains("buffalo") { return "s_buffalo" }
        if sauceOption.contains("pesto") { return "s_pesto" }
        if sauceOption.contains("garlic") { return "s_garlic_rub" }
        if sauceOption.contains("olive") { return "s_olive_oil" }
        return "s_tomato"
    }

    private var canvasToppings: [CustomizableTopping] {
        selectedAPIOptionEntries.compactMap { entry in
            let g = (entry.group.description ?? "").lowercased()
            let category: ToppingCategory
            if g.contains("cheese") {
                category = .cheese
            } else if g.contains("meat") {
                category = .meat
            } else if g.contains("veggie") {
                category = .veggie
            } else if g.contains("finish") {
                category = .finish
            } else {
                return nil
            }
            let amount = apiOptionAmounts[entry.optionId] ?? .regular
            return CustomizableTopping(
                id: "api_\(entry.optionId)",
                name: entry.option.name ?? "",
                category: category,
                baseCalories: 0,
                dotColor: Color("Button_red"),
                isSelected: true,
                portion: .whole,
                amount: amount
            )
        }
    }

    private var builderPizzaSize: PizzaBuilderSize {
        switch canvasPizzaSize {
        case .mini: return .small
        case .mod: return .medium
        case .mega: return .large
        }
    }

    private func builderIngredientAmount(for amount: ToppingAmount) -> IngredientAmount {
        switch amount {
        case .light: return .light
        case .regular: return .regular
        case .extra: return .extra
        }
    }

    private func syncPizzaBuilderFromAPISelections() {
        pizzaBuilderViewModel.pizzaSize = builderPizzaSize

        let mapped = selectedAPIOptionEntries.compactMap { entry -> (group: ModifierOptionGroup, option: ModifierOption, amount: IngredientAmount, placement: IngredientPlacement)? in
            let groupName = (entry.group.description ?? "").lowercased()
            if groupName.contains("size") {
                return nil
            }
            let amount = builderIngredientAmount(for: apiOptionAmounts[entry.optionId] ?? .regular)
            return (entry.group, entry.option, amount, .whole)
        }
        pizzaBuilderViewModel.syncFromAPIModifierSelections(selectedOptions: mapped)
    }

    private var isSelectedBuildVegetarian: Bool {
        !selectedAPIOptionEntries.contains { entry in
            let g = (entry.group.description ?? "").lowercased()
            return g.contains("meat")
        }
    }

    private var missingMandatoryGroups: [ModifierOptionGroup] {
        activeOptionGroupEntries.compactMap { entry in
            let minReq = minSelectCount(for: entry.group)
            guard minReq > 0 else { return nil }
            let count = selectedModifierOptionsByGroup[entry.id]?.count ?? 0
            return count < minReq ? entry.group : nil
        }
    }

    private var baseItemPriceValue: Double {
        let priceText = itemPrice ?? resolvedProductMatch?.price
        if let priceText {
            let cleaned = priceText.replacingOccurrences(of: "$", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let value = Double(cleaned), value >= 0 {
                return value
            }
        }
        return 0.0
    }

    private var apiModifierExtraPrice: Double {
        selectedAPIOptionEntries.reduce(0.0) { $0 + ($1.option.cost ?? 0.0) }
    }

    private var effectiveSinglePizzaPrice: Double {
        baseItemPriceValue + apiModifierExtraPrice
    }

    private var effectiveFinalTotalPrice: Double {
        effectiveSinglePizzaPrice * Double(quantity)
    }

    private var apiCalculatedCalories: Int {
        selectedAPIOptionEntries.reduce(0) { sum, entry in
            let baseCal = Int(entry.option.baseCalories?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 0
            let amount = apiOptionAmounts[entry.optionId] ?? .regular
            return sum + Int(round(Double(baseCal) * amount.calorieMultiplier))
        }
    }

    private var effectiveSinglePizzaCalories: Int {
        hasLoadedAPIModifiers ? apiCalculatedCalories : 0
    }

    private var effectiveSingleSaladPrice: Double {
        baseItemPriceValue + apiModifierExtraPrice
    }

    private var effectiveFinalSaladTotalPrice: Double {
        effectiveSingleSaladPrice * Double(quantity)
    }

    private var effectiveSaladCalories: Int {
        hasLoadedAPIModifiers ? apiCalculatedCalories : 0
    }

    private var apiSelectedDetailsSummary: String {
        let parts = selectedAPIOptionEntries.compactMap { entry -> String? in
            guard let optName = entry.option.name?.trimmingCharacters(in: .whitespacesAndNewlines), !optName.isEmpty else {
                return nil
            }
            let amount = apiOptionAmounts[entry.optionId] ?? .regular
            let amountSuffix = amount == .regular ? "" : " (\(amount.rawValue))"
            let groupTitle = entry.group.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if isSingleSelectGroup(entry.group), !groupTitle.isEmpty {
                return "\(groupTitle): \(optName)\(amountSuffix)"
            }
            return "\(optName)\(amountSuffix)"
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Active Ingredient Pill Tags
    
    /// Array of ingredient pill tags displayed below the pizza illustration from API selections
    var activeIngredientPills: [String] {
        guard hasLoadedAPIModifiers else { return [] }
        return selectedAPIOptionEntries.compactMap { entry in
            guard let optName = entry.option.name?.trimmingCharacters(in: .whitespacesAndNewlines), !optName.isEmpty else {
                return nil
            }
            let amount = apiOptionAmounts[entry.optionId] ?? .regular
            let amountSuffix = amount == .regular ? "" : " (\(amount.rawValue))"
            let groupName = entry.group.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if isSingleSelectGroup(entry.group), !groupName.isEmpty {
                return "\(groupName): \(optName)\(amountSuffix)"
            }
            return "Add \(optName)\(amountSuffix)"
        }
    }
    
    // MARK: - Body
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                Color("app_background")
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Top Custom Navigation Bar
                    customNavigationBar
                        .frame(width: geometry.size.width)
                    
                    // Scrollable Customization Content (Strictly Vertical Only)
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 22) {
                            if isSalad {
                                saladCustomizationContent
                            } else {
                                pizzaCustomizationContent
                            }
                            
                            // Bottom Padding for Fixed Checkout Bar
                            Spacer()
                                .frame(height: 150)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .frame(width: geometry.size.width, alignment: .leading)
                    }
                    .frame(width: geometry.size.width)
                    .clipped()
                }
                
                // Fixed Bottom Checkout Bar
                if isSalad {
                    saladBottomCheckoutBar
                        .frame(width: geometry.size.width)
                } else {
                    bottomCheckoutBar
                        .frame(width: geometry.size.width)
                }
                
                // Toast Notification
                if showAddedToast {
                    VStack {
                        Spacer()
                        Text(isEditingBasketProduct ? "Updated \(pizzaTitle) in cart!" : "Added custom \(pizzaTitle) to cart!")
                            .font(.barlowMedium(size: 14))
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(
                                Capsule()
                                    .fill(Color("app_black").opacity(0.92))
                                    .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
                            )
                            .padding(.bottom, 130)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    .animation(.easeInOut(duration: 0.25), value: showAddedToast)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .onAppear {
            if !isSalad {
                isCustomBuildActive = true
            }
        }
        .task(id: resolvedProductId) {
            guard let id = resolvedProductId else { return }
            await menuViewModel.fetchModifiers(
                for: String(id),
                deliveryMode: homeViewModel.currentDeliveryMode
            )
            initializeDefaultSelectionsIfNeeded()
        }
        .onChange(of: menuViewModel.modifierProductID) { _ in
            initializeDefaultSelectionsIfNeeded()
        }
        .onChange(of: menuViewModel.productModifiers?.optionGroups?.count ?? 0) { _ in
            initializeDefaultSelectionsIfNeeded()
        }
        .onChange(of: selectedModifierOptionsByGroup) { _ in
            syncPizzaBuilderFromAPISelections()
        }
        .onChange(of: apiOptionAmounts) { _ in
            syncPizzaBuilderFromAPISelections()
        }
        .alert(isEditingBasketProduct ? "Unable to Update Item" : "Unable to Add to Cart", isPresented: $showBasketErrorAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(basketAlertMessage)
        }
    }
    
    // MARK: - Custom Top Navigation Bar
    
    private var customNavigationBar: some View {
        HStack(alignment: .center) {
            // Left: Red Back Button
            Button(action: {
                if let onBack = onBack {
                    onBack()
                } else {
                    dismiss()
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 15, weight: .bold))
                    Text("Back")
                        .font(.barlowBold(size: 16))
                }
                .foregroundColor(Color("Button_red"))
            }
            .buttonStyle(PlainButtonStyle())
            
            Spacer()
            
            // Center: Title
            Text("Customize")
                .font(.oswaldMedium(size: 18))
                .foregroundColor(Color("app_black"))
            
            Spacer()
            
            // Right: Star & Red Cart Icons
            HStack(spacing: 16) {
                TopProfileOrStarButton(action: onStarTap, iconSize: 18)
                
                TopCartButton(action: {
                    if let onCartTap = onCartTap {
                        onCartTap()
                    } else {
                        CartManager.shared.showCartSheet = true
                        NotificationCenter.default.post(name: .showCartNotification, object: nil)
                    }
                })
            }
            .frame(width: 70, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(Color("app_background"))
    }
    
    // MARK: - 1. Pizza Hero Visual Card
    
    private var pizzaHeroCard: some View {
        VStack(spacing: 12) {
            ZStack {
                // Wide Rounded Tan Card Container
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color("pizza_found"))
                    .frame(maxWidth: .infinity)
                    .frame(height: 235)
                
                if isCustomBuildActive {
                    // Real-Time Live Pizza Preparation driven by API selections
                    PizzaBuilderView(
                        viewModel: pizzaBuilderViewModel,
                        baseDiameter: 184,
                        showsStatusPill: false
                    )
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.94).combined(with: .opacity),
                        removal: .scale(scale: 0.94).combined(with: .opacity)
                    ))
                } else {
                    if let imageURL = resolvedProductImageURL {
                        AsyncImage(url: imageURL) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            default:
                                Circle()
                                    .fill(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                                    .overlay(
                                        Image(systemName: "photo")
                                            .font(.system(size: 28))
                                            .foregroundColor(Color("text_gary"))
                                    )
                            }
                        }
                        .frame(width: 205, height: 205)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.14), radius: 8, x: 0, y: 4)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.94).combined(with: .opacity),
                            removal: .scale(scale: 0.94).combined(with: .opacity)
                        ))
                    } else {
                        Circle()
                            .fill(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                            .overlay(
                                Image(systemName: "photo")
                                    .font(.system(size: 28))
                                    .foregroundColor(Color("text_gary"))
                            )
                            .frame(width: 205, height: 205)
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.94).combined(with: .opacity),
                                removal: .scale(scale: 0.94).combined(with: .opacity)
                            ))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isCustomBuildActive.toggle()
                }
            }
            
            // Description below pizza visual
            if isCustomBuildActive {
                VStack(spacing: 12) {
                    Text("Illustrative preview — reflects your toppings, portions and placement.\nNot product photography.")
                        .font(.barlowRegular(size: 13))
                        .foregroundColor(Color("text_gary"))
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .padding(.horizontal, 16)
                    
                    if !activeIngredientPills.isEmpty {
                        IngredientsPillsFlowView(pills: activeIngredientPills)
                            .padding(.top, 2)
                    }
                }
                .transition(.opacity)
            } else {
                Text("Standard recipe photo. Customize it and we’ll switch to a live illustration of your build.")
                    .font(.barlowRegular(size: 13))
                    .foregroundColor(Color("text_gary"))
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .padding(.horizontal, 16)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isCustomBuildActive)
    }
    
    // MARK: - 2. Title & Badge Section
    
    private var titleBadgeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Category Red Title
            Text(pizzaCategory)
                .font(.oswaldMedium(size: 13))
                .tracking(1.0)
                .foregroundColor(Color("Button_red"))
            
            // Title
            Text(pizzaTitle)
                .font(.oswaldBold(size: 28))
                .tracking(0.6)
                .foregroundColor(Color("app_black"))
            
            // Subtitle
            if !pizzaDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(pizzaDescription)
                    .font(.barlowRegular(size: 14))
                    .foregroundColor(Color("text_gary"))
                    .lineSpacing(2)
            }
            
            // Veg Tag (from API selection) + Calorie info
            if hasLoadedAPIModifiers {
                HStack(spacing: 8) {
                    if isSelectedBuildVegetarian {
                        HStack(spacing: 4.5) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 2.5)
                                    .stroke(Color(red: 0x38 / 255.0, green: 0x7E / 255.0, blue: 0x3C / 255.0), lineWidth: 1.4)
                                    .frame(width: 14, height: 14)
                                
                                Circle()
                                    .fill(Color(red: 0x38 / 255.0, green: 0x7E / 255.0, blue: 0x3C / 255.0))
                                    .frame(width: 6, height: 6)
                            }
                            
                            Text("Veg")
                                .font(.barlowBold(size: 12))
                                .foregroundColor(Color(red: 0x38 / 255.0, green: 0x7E / 255.0, blue: 0x3C / 255.0))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color(red: 0xD0 / 255.0, green: 0xD8 / 255.0, blue: 0xC8 / 255.0), lineWidth: 1.0)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white))
                        )
                    }
                    
                    if effectiveSinglePizzaCalories > 0 {
                        Text("\(effectiveSinglePizzaCalories) cal")
                            .font(.barlowRegular(size: 13.5))
                            .foregroundColor(Color("text_gary"))
                    }
                }
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - 5. Recipe Style Section
    
    private var recipeStyleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
                .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                .padding(.bottom, 2)
            
            Text("RECIPE STYLE")
                .font(.oswaldLight(size: 20))
                .tracking(0.8)
                .foregroundColor(Color("app_black"))
            
            // Segmented Capsule: [ Whole pizza ] [ Half & half ]
            HStack(spacing: 4) {
                ForEach(RecipeStyle.allCases) { style in
                    let isSelected = recipeStyle == style
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            recipeStyle = style
                            isCustomBuildActive = true
                        }
                    }) {
                        Text(style.rawValue)
                            .font(isSelected ? .barlowBold(size: 14) : .barlowMedium(size: 14))
                            .foregroundColor(Color("app_black"))
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.white : Color.clear)
                                    .shadow(color: isSelected ? Color.black.opacity(0.08) : Color.clear, radius: 2, x: 0, y: 1)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(4)
            .background(
                Capsule()
                    .fill(Color(red: 0xF3 / 255.0, green: 0xEE / 255.0, blue: 0xE4 / 255.0))
            )
            
            Text("Use Left ½ / Right ½ on any topping, or switch to Half & half for two fully independent recipes.")
                .font(.barlowRegular(size: 13))
                .foregroundColor(Color("text_gary"))
                .lineSpacing(2)
            
            Divider()
                .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Ingredient Box Card (Unified for API Sauces & Toppings)
    
    private func ingredientBoxCard(
        title: String,
        subtitle: String = "Included",
        isSelected: Bool,
        imageURL: URL? = nil,
        isNoSauce: Bool = false,
        onTap: @escaping () -> Void
    ) -> some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                // Ingredient Circular Graphic
                ZStack {
                    Circle()
                        .fill(Color(red: 0xF8 / 255.0, green: 0xF4 / 255.0, blue: 0xEC / 255.0))
                        .frame(width: 48, height: 48)
                    
                    if isNoSauce {
                        noSauceCircleView
                    } else if let imageURL {
                        AsyncImage(url: imageURL) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            default:
                                Image(systemName: "circle.dashed")
                                    .font(.system(size: 18))
                                    .foregroundColor(Color("text_gary"))
                            }
                        }
                        .frame(width: 44, height: 44)
                        .clipShape(Circle())
                    } else {
                        Image(systemName: "circle.dashed")
                            .font(.system(size: 18))
                            .foregroundColor(Color("text_gary"))
                    }
                }
                .padding(.top, 12)
                
                // Name
                Text(title)
                    .font(.barlowBold(size: 13))
                    .foregroundColor(Color("app_black"))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .frame(height: 32)
                    .padding(.horizontal, 4)
                
                // Subtitle (e.g. "Included")
                Text(subtitle)
                    .font(.barlowRegular(size: 11.5))
                    .foregroundColor(Color("text_gary"))
                    .lineLimit(1)
                    .padding(.bottom, 10)
            }
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0) : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        isSelected ? Color("Button_red") : Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDF / 255.0),
                        lineWidth: isSelected ? 1.8 : 1.2
                    )
            )
            .overlay(alignment: .topTrailing) {
                // Top Right Badge (Red Checkmark when selected, + when unselected)
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(Color("Button_red"))
                            .frame(width: 20, height: 20)
                        
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                    } else {
                        Circle()
                            .fill(Color(red: 0xF2 / 255.0, green: 0xEE / 255.0, blue: 0xE6 / 255.0))
                            .frame(width: 20, height: 20)
                        
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(Color(red: 0xBA / 255.0, green: 0xB4 / 255.0, blue: 0xAA / 255.0))
                    }
                }
                .padding(.top, 8)
                .padding(.trailing, 8)
            }
            .shadow(color: isSelected ? Color("Button_red").opacity(0.08) : Color.black.opacity(0.02), radius: 3, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Amount Selector Row (Light | Regular | Extra)
    
    private func amountSelectorView(title: String, amount: Binding<ToppingAmount>) -> some View {
        HStack {
            Text(title)
                .font(.barlowMedium(size: 14))
                .foregroundColor(Color("app_black"))
            
            Spacer()
            
            HStack(spacing: 2) {
                ForEach(ToppingAmount.allCases) { opt in
                    let isCurrent = amount.wrappedValue == opt
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            amount.wrappedValue = opt
                            isCustomBuildActive = true
                        }
                    }) {
                        Text(opt.rawValue)
                            .font(isCurrent ? .barlowSemiBold(size: 12.5) : .barlowRegular(size: 12.5))
                            .foregroundColor(isCurrent ? Color("Button_red") : Color("app_black"))
                            .padding(.horizontal, 14)
                            .frame(height: 28)
                            .background(
                                Capsule()
                                    .fill(isCurrent ? Color.white : Color.clear)
                                    .shadow(color: isCurrent ? Color.black.opacity(0.08) : Color.clear, radius: 2, x: 0, y: 1)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(3)
            .background(
                Capsule()
                    .fill(Color(red: 0xF2 / 255.0, green: 0xEE / 255.0, blue: 0xE6 / 255.0))
            )
        }
        .padding(.vertical, 3)
    }
    
    // MARK: - No Sauce Visual Icon
    
    private var noSauceCircleView: some View {
        ZStack {
            Circle()
                .stroke(Color(red: 0xD6 / 255.0, green: 0xCF / 255.0, blue: 0xC3 / 255.0), lineWidth: 1.5)
                .background(Circle().fill(Color(red: 0xFB / 255.0, green: 0xF8 / 255.0, blue: 0xF3 / 255.0)))
                .frame(width: 44, height: 44)
            
            Rectangle()
                .fill(Color(red: 0xBA / 255.0, green: 0xB3 / 255.0, blue: 0xA6 / 255.0))
                .frame(width: 1.5, height: 42)
                .rotationEffect(.degrees(45))
        }
        .frame(width: 44, height: 44)
        .clipShape(Circle())
    }
    
    // MARK: - 8. Nutrition Facts Table Card
    
    private var nutritionSummaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NUTRITION FACTS (ESTIMATED)")
                .font(.oswaldLight(size: 20))
                .tracking(0.8)
                .foregroundColor(Color("app_black"))
            
            VStack(spacing: 8) {
                nutritionRow(label: "Calories", value: "\(effectiveSinglePizzaCalories) cal", isBold: true)
                Divider()
                nutritionRow(label: "Total Fat", value: "\(Int(Double(effectiveSinglePizzaCalories) * 0.034))g")
                Divider()
                nutritionRow(label: "Total Carbohydrates", value: "\(Int(Double(effectiveSinglePizzaCalories) * 0.105))g")
                Divider()
                nutritionRow(label: "Sodium", value: "\(Int(Double(effectiveSinglePizzaCalories) * 1.73))mg")
                Divider()
                nutritionRow(label: "Protein", value: "\(Int(Double(effectiveSinglePizzaCalories) * 0.044))g")
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                    )
            )
            
            Text("2,000 calories a day is used for general nutrition advice, but calorie needs vary. Nutritional information is calculated based on standard portions.")
                .font(.barlowRegular(size: 11.5))
                .foregroundColor(Color("text_gary"))
                .lineSpacing(2)
                .padding(.top, 2)
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    private func nutritionRow(label: String, value: String, isBold: Bool = false) -> some View {
        HStack {
            Text(label)
                .font(isBold ? .barlowBold(size: 14) : .barlowRegular(size: 13.5))
                .foregroundColor(Color("app_black"))
            
            Spacer()
            
            Text(value)
                .font(isBold ? .oswaldBold(size: 15) : .barlowMedium(size: 13.5))
                .foregroundColor(isBold ? Color("Button_red") : Color("app_black"))
        }
    }
    
    // MARK: - Fixed Bottom Checkout Bar
    
    private var isEditingBasketProduct: Bool {
        editingBasketProductId != nil
    }

    private var isSubmittingToBasket: Bool {
        if let basketProductId = editingBasketProductId {
            return cartViewModel.updatingBasketProductIds.contains(basketProductId)
        }
        return menuViewModel.isCreatingBasket
            || cartViewModel.isAddingProductToBasket
            || cartViewModel.isUpdatingTimeWanted
    }

    private var canSubmitCurrentItem: Bool {
        resolvedProductId != nil
            && !menuViewModel.isModifierLoading
            && menuViewModel.modifierErrorMessage == nil
            && missingMandatoryGroups.isEmpty
    }

    private var selectedOptionIdsForBasket: String {
        var seen = Set<Int64>()
        var ids: [String] = []
        for entry in selectedAPIOptionEntries {
            guard let choiceId = entry.option.id, choiceId > 0 else { continue }
            if seen.insert(choiceId).inserted {
                ids.append(String(choiceId))
            }
        }
        return ids.joined(separator: ",")
    }

    private func addToCartButton(title: String, isSaladItem: Bool) -> some View {
        let isSubmitting = isSubmittingToBasket
        let isEnabled = canSubmitCurrentItem && !isSubmitting && !didAddToCartSuccessfully
        let fillColor = canSubmitCurrentItem ? Color("Button_red") : Color.gray.opacity(0.45)

        return Button(action: {
            handleAddToCartTap(isSaladItem: isSaladItem)
        }) {
            Group {
                if isSubmitting {
                    HStack(spacing: 8) {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        Text(isEditingBasketProduct ? "UPDATING..." : "ADDING...")
                            .font(.oswaldMedium(size: 15))
                            .tracking(0.8)
                            .foregroundColor(.white)
                    }
                } else {
                    Text(title)
                        .font(.oswaldMedium(size: 15))
                        .tracking(0.8)
                        .foregroundColor(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                Capsule()
                    .fill(fillColor.opacity(isSubmitting ? 0.85 : 1.0))
                    .shadow(color: isEnabled ? Color("Button_red").opacity(0.35) : .clear, radius: 6, x: 0, y: 3)
            )
        }
        .disabled(!isEnabled)
        .buttonStyle(PlainButtonStyle())
    }

    private func handleAddToCartTap(isSaladItem: Bool) {
        guard !isSubmittingToBasket, !didAddToCartSuccessfully else { return }

        guard let productId = resolvedProductId, productId > 0 else {
            basketAlertMessage = "Unable to identify this menu item."
            showBasketErrorAlert = true
            return
        }

        guard let vendorId = resolvedVendorId, vendorId > 0 else {
            basketAlertMessage = "Please select a restaurant before adding items to your cart."
            showBasketErrorAlert = true
            return
        }

        let unitPrice = isSaladItem ? effectiveSingleSaladPrice : effectiveSinglePizzaPrice
        let finalPrice = isSaladItem ? effectiveFinalSaladTotalPrice : effectiveFinalTotalPrice
        let itemCalories = isSaladItem ? effectiveSaladCalories : effectiveSinglePizzaCalories
        let detailsText = apiSelectedDetailsSummary.isEmpty ? "Standard build" : apiSelectedDetailsSummary

        let optionsString = selectedOptionIdsForBasket
        let trimmedInstructions = specialInstructions.trimmingCharacters(in: .whitespacesAndNewlines)
        let instructionsValue: String? = trimmedInstructions.isEmpty ? nil : trimmedInstructions

        Task {
            if let basketProductId = editingBasketProductId {
                let existingBasketId = cartViewModel.createdBasket?.id?.trimmingCharacters(in: .whitespacesAndNewlines)
                let fallbackSavedId = SavedBasketStore.shared.validBasketId(for: vendorId)
                guard let basketId = (existingBasketId?.isEmpty == false ? existingBasketId : fallbackSavedId) else {
                    basketAlertMessage = "No active basket found to update."
                    showBasketErrorAlert = true
                    return
                }

                let updateRequest = UpdateProductInBasketRequest(
                    productId: productId,
                    quantity: quantity,
                    options: optionsString,
                    specialInstructions: instructionsValue,
                    recipient: initialRecipient,
                    customData: initialCustomData,
                    choiceCustomFields: initialChoiceCustomFields
                )

                await cartViewModel.updateProductInBasket(
                    basketId: basketId,
                    basketProductId: basketProductId,
                    request: updateRequest
                )

                if let errorMsg = cartViewModel.updateProductErrorMessage {
                    basketAlertMessage = errorMsg
                    showBasketErrorAlert = true
                    return
                }

                didAddToCartSuccessfully = true
                showAddedToast = true
                try? await Task.sleep(nanoseconds: 700_000_000)
                dismiss()
                return
            }

            // 1. Get a basket id (reuse if same restaurant & under 6 days old; discard if restaurant changed)
            if SavedBasketStore.shared.isDifferentRestaurantSaved(for: vendorId) {
                cartViewModel.clearSavedBasket()
                CartManager.shared.clearCart()
            }

            let basketId: String
            var didCreateNewBasket = false
            if let existingBasketId = SavedBasketStore.shared.validBasketId(for: vendorId) {
                basketId = existingBasketId
            } else {
                await menuViewModel.createBasket(for: vendorId)

                let createdId = menuViewModel.createdBasket?.id?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if let errorMsg = menuViewModel.basketErrorMessage {
                    basketAlertMessage = errorMsg
                    showBasketErrorAlert = true
                    return
                }
                guard !createdId.isEmpty else {
                    basketAlertMessage = "Unable to create a basket. Please try again."
                    showBasketErrorAlert = true
                    return
                }

                SavedBasketStore.shared.saveBasket(id: createdId, vendorId: vendorId)
                basketId = createdId
                didCreateNewBasket = true
            }

            if didCreateNewBasket,
               cartViewModel.pendingTimeWantedVendorId == vendorId,
               let pendingTimeRequest = cartViewModel.pendingTimeWantedRequest {
                await cartViewModel.setTimeWanted(basketId: basketId, request: pendingTimeRequest)
            }

            // 2. Build AddProductToBasketRequest
            let request = AddProductToBasketRequest(
                productId: productId,
                quantity: quantity,
                options: optionsString,
                specialInstructions: instructionsValue,
                isUpsell: isUpsell,
                source: source
            )

            let hadScheduledTime = !(cartViewModel.createdBasket?.timewanted?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)

            // 3. Add product to basket
            await cartViewModel.addProductToBasket(basketId: basketId, request: request)

            // 4. Dismiss on success or show error
            if let errorMsg = cartViewModel.addProductErrorMessage {
                basketAlertMessage = errorMsg
                showBasketErrorAlert = true
                return
            }

            if hadScheduledTime,
               (cartViewModel.createdBasket?.timewanted?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) {
                cartViewModel.timeWantedResetNotice = "Preparation time exceeded your scheduled slot, so time mode reverted to ASAP."
            }

            CartManager.shared.addItem(
                title: pizzaTitle,
                price: unitPrice,
                quantity: quantity,
                details: detailsText,
                calories: itemCalories,
                imageName: pizzaImageName
            )

            didAddToCartSuccessfully = true
            onAddToCart?(quantity, finalPrice, itemCalories)
            showAddedToast = true
            try? await Task.sleep(nanoseconds: 700_000_000)
            dismiss()
        }
    }

    private var bottomCheckoutBar: some View {
        VStack(spacing: 8) {
            // Row 1: Quantity Selector + ADD TO CART Button
            HStack(spacing: 12) {
                // Quantity Selector: [-] 1 [+]
                HStack(spacing: 12) {
                    Button(action: {
                        if quantity > 1 {
                            quantity -= 1
                        }
                    }) {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(quantity > 1 ? Color("app_black") : Color("text_gary"))
                            .frame(width: 32, height: 46)
                    }
                    .disabled(quantity <= 1 || isSubmittingToBasket)
                    
                    Text("\(quantity)")
                        .font(.oswaldMedium(size: 16))
                        .foregroundColor(Color("app_black"))
                    
                    Button(action: {
                        quantity += 1
                    }) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Color("app_black"))
                            .frame(width: 32, height: 46)
                    }
                    .disabled(isSubmittingToBasket)
                }
                .padding(.horizontal, 4)
                .background(
                    Capsule()
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                        .background(Capsule().fill(Color.white))
                )
                
                // ADD TO CART Button
                addToCartButton(
                    title: "\(isEditingBasketProduct ? "UPDATE CART" : "ADD TO CART") — $\(String(format: "%.2f", effectiveFinalTotalPrice))",
                    isSaladItem: false
                )
            }
            
            // Row 2: Final Total Calorie Count Display (Directly below Add to Cart Button as requested!)
            if !missingMandatoryGroups.isEmpty {
                let missingNames = missingMandatoryGroups.compactMap(\.description).joined(separator: ", ")
                Text("Select required: \(missingNames)")
                    .font(.barlowMedium(size: 12.5))
                    .foregroundColor(Color("Button_red"))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13))
                        .foregroundColor(Color.orange)
                    
                    Text("Total Calories: \(effectiveSinglePizzaCalories * quantity) cal")
                        .font(.barlowBold(size: 14))
                        .foregroundColor(Color("app_black"))
                    
                    if quantity > 1 {
                        Text("(\(effectiveSinglePizzaCalories) cal each)")
                            .font(.barlowRegular(size: 12.5))
                            .foregroundColor(Color("text_gary"))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .background(
            Color.white
                .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }
    
    // MARK: - Dynamic API Modifier Sections

    @ViewBuilder
    private var apiModifierContentSections: some View {
        if resolvedProductId == nil {
            Text("Customization options are unavailable for this item.")
                .font(.barlowRegular(size: 13.5))
                .foregroundColor(Color("text_gary"))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white)
                )
        } else if menuViewModel.isModifierLoading && !hasLoadedAPIModifiers {
            HStack(spacing: 10) {
                ProgressView()
                Text("Loading customization options...")
                    .font(.barlowMedium(size: 14))
                    .foregroundColor(Color("text_gary"))
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 24)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                    )
            )
        } else if let errorMsg = menuViewModel.modifierErrorMessage, !hasLoadedAPIModifiers {
            VStack(spacing: 10) {
                Text(errorMsg)
                    .font(.barlowRegular(size: 13.5))
                    .foregroundColor(Color("text_gary"))
                    .multilineTextAlignment(.center)
                
                if let id = resolvedProductId {
                    Button("Retry") {
                        Task {
                            await menuViewModel.fetchModifiers(
                                for: String(id),
                                deliveryMode: homeViewModel.currentDeliveryMode
                            )
                            initializeDefaultSelectionsIfNeeded()
                        }
                    }
                    .font(.barlowBold(size: 14))
                    .foregroundColor(Color("Button_red"))
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                    )
            )
        } else if hasLoadedAPIModifiers {
            let entries = activeOptionGroupEntries
            let isSizeOrCrust: (ModifierOptionGroup) -> Bool = { group in
                let lower = (group.description ?? "").lowercased()
                return lower.contains("size") || lower.contains("crust")
            }
            let topEntries = entries.filter { isSizeOrCrust($0.group) }
            let remainingEntries = entries.filter { !isSizeOrCrust($0.group) }

            ForEach(topEntries, id: \.id) { entry in
                apiModifierGroupSection(entry.group, groupId: entry.id)
            }

            if showRecipeStyle && !isSalad {
                recipeStyleSection
            }

            ForEach(remainingEntries, id: \.id) { entry in
                apiModifierGroupSection(entry.group, groupId: entry.id)
            }
        } else if hasReceivedEmptyAPIModifiers {
            Text("No additional customization options for this item.")
                .font(.barlowRegular(size: 13.5))
                .foregroundColor(Color("text_gary"))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white)
                )
        }
    }

    private func apiModifierGroupSection(_ group: ModifierOptionGroup, groupId: Int64) -> some View {
        let groupTitle = (group.description?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? group.description!
            : "OPTIONS"
        let options = activeOptions(in: group)
        let selectedIds = selectedModifierOptionsByGroup[groupId] ?? []
        let minReq = minSelectCount(for: group)
        let maxAllowed = maxSelectCount(for: group)
        let isSingle = isSingleSelectGroup(group)
        let descLower = groupTitle.lowercased()

        let subtitleText: String = {
            if descLower.contains("cheese") || descLower.contains("meat") || descLower.contains("veggie") {
                return minReq > 0 ? "· Required" : "· Free unlimited"
            } else if descLower.contains("finish") {
                return "· Added after bake"
            } else if minReq > 0 && isSingle {
                return "· Required"
            } else if minReq > 0, let maxAllowed {
                return "· Choose \(minReq)-\(maxAllowed)"
            } else if let maxAllowed, maxAllowed > 1 {
                return "· Up to \(maxAllowed)"
            } else if minReq > 0 {
                return "· Required (min \(minReq))"
            }
            return "· Optional"
        }()

        // Only Size, Crust, and Salad Greens render as compact text cards (matching the static UI);
        // Sauces, Cheeses, Meats, Veggies, Finishes, Dressings all render as 3-column ingredientBoxCard grids.
        let isSizeOrCrustCardGroup = descLower.contains("size")
            || descLower.contains("crust")
            || (isSalad && descLower.contains("green"))

        let isIngredientGrid = !isSizeOrCrustCardGroup
        let showAmountSelectors = isIngredientGrid && !(
            descLower.contains("amount") || descLower.contains("portion") || descLower.contains("half")
        )

        let indexedOptions = Array(options.enumerated())

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(groupTitle.uppercased())
                    .font(.oswaldLight(size: 20))
                    .tracking(0.8)
                    .foregroundColor(Color("app_black"))
                    .lineLimit(2)

                Text(subtitleText)
                    .font(.barlowRegular(size: 13))
                    .foregroundColor(minReq > 0 && selectedIds.count < minReq ? Color("Button_red") : Color("text_gary"))
                    .lineLimit(1)

                Spacer()
            }

            if let explanation = group.explanationText?.trimmingCharacters(in: .whitespacesAndNewlines),
               !explanation.isEmpty {
                Text(explanation)
                    .font(.barlowRegular(size: 12.5))
                    .foregroundColor(Color("text_gary"))
            }

            if isSizeOrCrustCardGroup {
                if options.count <= 3 && !isSalad {
                    HStack(spacing: 8) {
                        ForEach(indexedOptions, id: \.offset) { optIdx, option in
                            let optId = effectiveOptionId(for: option, groupId: groupId, index: optIdx)
                            let isSelected = selectedIds.contains(optId)
                            apiCompactOptionCard(
                                option: option,
                                hideCost: group.hideChoiceCost == true,
                                isSelected: isSelected,
                                onTap: {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                        toggleOption(optId, in: group, groupId: groupId)
                                    }
                                }
                            )
                        }
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    let colCount = options.count == 3 && !isSalad ? 3 : 2
                    let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: colCount)
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(indexedOptions, id: \.offset) { optIdx, option in
                            let optId = effectiveOptionId(for: option, groupId: groupId, index: optIdx)
                            let isSelected = selectedIds.contains(optId)
                            apiCompactOptionCard(
                                option: option,
                                hideCost: group.hideChoiceCost == true,
                                isSelected: isSelected,
                                onTap: {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                        toggleOption(optId, in: group, groupId: groupId)
                                    }
                                }
                            )
                        }
                    }
                }
            } else {
                let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
                let baseImgPath = menuViewModel.productModifiers?.imagePath
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(indexedOptions, id: \.offset) { optIdx, option in
                        let optId = effectiveOptionId(for: option, groupId: groupId, index: optIdx)
                        let isSelected = selectedIds.contains(optId)
                        let optName = option.name ?? ""
                        let optURL = MenuViewModel.resolveOptionImageURL(option: option, baseImagePath: baseImgPath)
                        let priceSubtitle = optionPriceSubtitle(for: option, hideCost: group.hideChoiceCost == true)
                        let isNoChoice = optName.lowercased().contains("no sauce") || optName.lowercased().contains("no dressing")

                        ingredientBoxCard(
                            title: optName,
                            subtitle: priceSubtitle,
                            isSelected: isSelected,
                            imageURL: optURL,
                            isNoSauce: isNoChoice,
                            onTap: {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                                    toggleOption(optId, in: group, groupId: groupId)
                                }
                            }
                        )
                    }
                }

                // Light | Regular | Extra amount rows directly below the 3-column grid (matching static UI)
                if showAmountSelectors {
                    let selectedOptionsForAmounts = indexedOptions.compactMap { optIdx, option -> (id: Int64, name: String)? in
                        let optId = effectiveOptionId(for: option, groupId: groupId, index: optIdx)
                        guard selectedIds.contains(optId) else { return nil }
                        let optName = option.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        let lower = optName.lowercased()
                        guard !optName.isEmpty, !lower.contains("no sauce"), !lower.contains("no dressing") else {
                            return nil
                        }
                        let rowTitle = descLower.contains("sauce") && !descLower.contains("finish")
                            ? "\(optName) amount"
                            : optName
                        return (optId, rowTitle)
                    }

                    if !selectedOptionsForAmounts.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(selectedOptionsForAmounts, id: \.id) { entry in
                                amountSelectorView(
                                    title: entry.name,
                                    amount: Binding(
                                        get: { apiOptionAmounts[entry.id] ?? .regular },
                                        set: { apiOptionAmounts[entry.id] = $0 }
                                    )
                                )
                            }
                        }
                        .padding(.top, 4)
                    }
                }
            }

            Divider()
                .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func apiCompactOptionCard(
        option: ModifierOption,
        hideCost: Bool,
        isSelected: Bool,
        onTap: @escaping () -> Void
    ) -> some View {
        let name = option.name ?? ""
        let priceText = optionPriceSubtitle(for: option, hideCost: hideCost)
        let calText = MenuViewModel.optionCaloriesText(for: option)

        return Button(action: onTap) {
            VStack(spacing: 4) {
                Text(name)
                    .font(.oswaldMedium(size: 15))
                    .foregroundColor(Color("app_black"))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                Text(priceText)
                    .font(.barlowSemiBold(size: 12))
                    .foregroundColor((option.cost ?? 0) > 0 && !hideCost ? Color("Button_red") : Color("text_gary"))
                    .lineLimit(1)

                if !calText.isEmpty {
                    Text(calText)
                        .font(.barlowRegular(size: 11))
                        .foregroundColor(Color("text_gary"))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 68)
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0) : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? Color("Button_red") : Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: isSelected ? 1.6 : 1.2)
            )
            .shadow(color: Color.black.opacity(0.02), radius: 3, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func optionPriceSubtitle(for option: ModifierOption, hideCost: Bool) -> String {
        if !hideCost, let cost = option.cost, cost != 0 {
            if cost > 0 {
                return String(format: "+$%.2f", cost)
            } else {
                return String(format: "-$%.2f", abs(cost))
            }
        }
        let calText = MenuViewModel.optionCaloriesText(for: option)
        return calText.isEmpty ? "Included" : calText
    }

    // MARK: - Special Instructions Section

    @ViewBuilder
    private var specialInstructionsSection: some View {
        if homeViewModel.selectedRestaurant?.supportsspecialinstructions != false {
            let maxLength = homeViewModel.selectedRestaurant?.specialinstructionsmaxlength
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("SPECIAL INSTRUCTIONS")
                        .font(.oswaldLight(size: 20))
                        .tracking(0.8)
                        .foregroundColor(Color("app_black"))

                    Text("· Optional")
                        .font(.barlowRegular(size: 13))
                        .foregroundColor(Color("text_gary"))

                    Spacer()
                }

                TextField("Any allergies or prep notes?", text: $specialInstructions)
                    .font(.barlowRegular(size: 14))
                    .foregroundColor(Color("app_black"))
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                            )
                    )
                    .onChange(of: specialInstructions) { newValue in
                        if let maxLength, maxLength > 0, newValue.count > maxLength {
                            specialInstructions = String(newValue.prefix(maxLength))
                        }
                    }
            }
        }
    }

    // MARK: - Pizza Customization Content
    
    private var pizzaCustomizationContent: some View {
        VStack(alignment: .leading, spacing: 22) {
            // 1. Pizza Hero Visual Card
            pizzaHeroCard
            
            // 2. Title & Badge Section
            titleBadgeSection
            
            apiModifierContentSections

            specialInstructionsSection
            
            // Nutrition Facts Table Card
            nutritionSummaryCard
        }
    }
    
    // MARK: - Salad Customization Content
    
    private var saladCustomizationContent: some View {
        VStack(alignment: .leading, spacing: 22) {
            // 1. Salad Hero Visual Card + Size Pill
            saladHeroCard
            
            // 2. Title & Description Section
            saladTitleSection
            
            apiModifierContentSections

            specialInstructionsSection
            
            // Nutrition Info Card & Shared Kitchen Disclaimer
            saladNutritionSection
        }
    }
    
    // MARK: - Salad 1. Hero Visual Card + Size Pill
    
    private var saladHeroCard: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(red: 0xF7 / 255.0, green: 0xF4 / 255.0, blue: 0xEE / 255.0))
                    .frame(maxWidth: .infinity)
                    .frame(height: 235)
                
                if let imageURL = resolvedProductImageURL {
                    AsyncImage(url: imageURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        default:
                            Circle()
                                .fill(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                                .overlay(
                                    Image(systemName: "photo")
                                        .font(.system(size: 28))
                                        .foregroundColor(Color("text_gary"))
                                )
                        }
                    }
                    .frame(width: 205, height: 205)
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 4)
                } else {
                    Circle()
                        .fill(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                        .overlay(
                            Image(systemName: "photo")
                                .font(.system(size: 28))
                                .foregroundColor(Color("text_gary"))
                        )
                        .frame(width: 205, height: 205)
                }
            }
            .frame(maxWidth: .infinity)
            
            // Pill badge below image from selected API Size option
            if let sizeTitle = selectedSizeOptionTitle, !sizeTitle.isEmpty {
                Text(sizeTitle)
                    .font(.oswaldMedium(size: 12))
                    .tracking(0.6)
                    .foregroundColor(Color("app_black"))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                            .background(Capsule().fill(Color.white))
                    )
            }
        }
    }
    
    // MARK: - Salad 2. Title & Description Section
    
    private var saladTitleSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(pizzaCategory.isEmpty ? "SALADS" : pizzaCategory.uppercased())
                .font(.barlowBold(size: 12))
                .tracking(1.0)
                .foregroundColor(Color("Button_red"))
            
            Text(pizzaTitle.uppercased())
                .font(.oswaldBold(size: 28))
                .foregroundColor(Color("app_black"))
            
            if !pizzaDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(pizzaDescription)
                    .font(.barlowRegular(size: 14))
                    .foregroundColor(Color("text_gary"))
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
            }
            
            if hasLoadedAPIModifiers && effectiveSaladCalories > 0 {
                Text("\(effectiveSaladCalories) cal")
                    .font(.barlowRegular(size: 13))
                    .foregroundColor(Color("text_gary"))
                    .padding(.top, 2)
            }
            
            Rectangle()
                .fill(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                .frame(height: 1)
                .padding(.top, 6)
        }
    }
    
    // MARK: - Salad Nutrition Info Card & Disclaimer
    
    private var saladNutritionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "info.circle")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(Color("app_black"))
                
                Text("Nutrition — standard recipe")
                    .font(.barlowBold(size: 14.5))
                    .foregroundColor(Color("app_black"))
                
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.gray.opacity(0.25), lineWidth: 1)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
            )
            
            Text("Customizing may change dietary suitability. All food is prepared in shared kitchen areas.")
                .font(.barlowRegular(size: 12))
                .foregroundColor(Color("text_gary"))
                .lineSpacing(2)
        }
        .padding(.top, 4)
    }
    
    // MARK: - Salad Fixed Bottom Checkout Bar
    
    private var saladBottomCheckoutBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                // Stepper: [-] 1 [+]
                HStack(spacing: 14) {
                    Button(action: {
                        if quantity > 1 { quantity -= 1 }
                    }) {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(quantity > 1 ? Color("app_black") : Color("text_gary"))
                            .frame(width: 30, height: 46)
                    }
                    .disabled(quantity <= 1 || isSubmittingToBasket)
                    
                    Text("\(quantity)")
                        .font(.barlowBold(size: 16))
                        .foregroundColor(Color("app_black"))
                    
                    Button(action: {
                        quantity += 1
                    }) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Color("app_black"))
                            .frame(width: 30, height: 46)
                    }
                    .disabled(isSubmittingToBasket)
                }
                .padding(.horizontal, 6)
                .background(
                    Capsule()
                        .stroke(Color.gray.opacity(0.35), lineWidth: 1.2)
                        .background(Capsule().fill(Color.white))
                )
                
                // ADD TO CART · $ Button
                addToCartButton(
                    title: "\(isEditingBasketProduct ? "UPDATE CART" : "ADD TO CART") · $\(String(format: "%.2f", effectiveFinalSaladTotalPrice))",
                    isSaladItem: true
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 22)
        .background(
            Color.white
                .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

// MARK: - SwiftUI Preview

struct MenuCustomizationView_Previews: PreviewProvider {
    static var previews: some View {
        MenuCustomizationView()
    }
}
