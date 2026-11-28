//
//  HomeViewModel.swift
//  MOD
//
//  Created by Rajpal singh on 23/11/26.
//

import SwiftUI
import Combine
import CoreLocation

// MARK: - Home Category Model

struct HomeCategoryItem: Identifiable, Equatable {
    let id: Int64
    let name: String
    let imageURL: URL?
}

// MARK: - Home Menu Product Model

struct HomeMenuItem: Identifiable, Equatable {
    let id: Int64
    let title: String
    let categoryName: String
    let description: String
    let priceValue: Double?
    let price: String
    let imageURL: URL?
    let tag: String?
    let dietaryLabel: String?
    let isVeg: Bool
    let isVegan: Bool
    let calories: String
    let actionTitle: String
    var isFavorite: Bool = false
}

@MainActor
final class HomeViewModel: ObservableObject {

    static let shared = HomeViewModel()

    // MARK: - Published Properties
    @Published var nearbyResturants: [Restaurant] = []
    @Published var selectedRestaurantId: Int?
    @Published var selectedStoreName: String = ""
    @Published var selectedOrderType: Int = 0 // 0: Pickup, 1: Delivery
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    @Published var menu: MenuResponse?
    @Published var isMenuLoading = false
    @Published private(set) var menuResturentId: String?
    @Published private(set) var menuDeliveryMode: RestaurantDeliveryMode?

    @Published var localFavorites: LocalFavoritesResponse?
    @Published var isLocalFavoritesLoading = false
    @Published var localFavoritesErrorMessage: String?
    @Published private(set) var localFavoritesRestaurantId: String?
    @Published private(set) var localFavoritesDeliveryMode: RestaurantDeliveryMode?

    private var latestMenuRequestID: UUID?
    private var inFlightMenuKey: String?
    private var latestLocalFavoritesRequestID: UUID?
    private var inFlightLocalFavoritesKey: String?

    // MARK: - Computed Properties

    /// Returns the most nearest restaurant (index 0 after sorting)
    var nearestRestaurant: Restaurant? {
        nearbyResturants.first
    }

    var selectedRestaurant: Restaurant? {
        if let selectedId = selectedRestaurantId,
           let matched = nearbyResturants.first(where: { $0.id == selectedId }) {
            return matched
        }
        return nearestRestaurant
    }

    var currentDeliveryMode: RestaurantDeliveryMode {
        selectedOrderType == 1 ? .delivery : .pickup
    }

    /// Categories mapped dynamically from the Menu API response
    var categories: [HomeCategoryItem] {
        guard let apiCategories = menu?.categories else { return [] }
        let baseImagePath = menu?.imagepath
        return apiCategories.compactMap { category in
            let trimmedName = category.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmedName.isEmpty else { return nil }
            let imageURL = Self.resolveCategoryImageURL(category: category, baseImagePath: baseImagePath)
            return HomeCategoryItem(
                id: category.id,
                name: trimmedName,
                imageURL: imageURL
            )
        }
    }

    /// Products mapped dynamically from the Local Favorites API response (no static fallback)
    var favoriteAreaProducts: [HomeMenuItem] {
        guard let products = localFavorites?.products else { return [] }
        let baseImagePath = localFavorites?.imagePath

        let sortedProducts = products.enumerated().sorted { lhs, rhs in
            switch (lhs.element.rank, rhs.element.rank) {
            case let (lRank?, rRank?) where lRank != rRank:
                return lRank < rRank
            default:
                return lhs.offset < rhs.offset
            }
        }.map { $0.element }

        return sortedProducts.compactMap { product in
            guard product.availability?.isDisabled != true else { return nil }
            let rawName = product.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !rawName.isEmpty, let productId = product.id else { return nil }

            let desc = (product.shortDescription?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? (product.shortDescription ?? "")
                : (product.description ?? "")

            let priceText = product.cost.map { String(format: "$%.2f", $0) } ?? ""
            let imageURL = Self.resolveLocalFavoriteImageURL(product: product, baseImagePath: baseImagePath)
            let caloriesText = Self.formatCalories(
                base: product.baseCalories,
                max: product.maxCalories,
                separator: product.caloriesSeparator
            )
            let tagText = product.menuItemLabels?.first(where: { !($0.name ?? "").isEmpty })?.name

            let labels = (product.menuItemLabels ?? []).compactMap { ($0.code ?? $0.name)?.lowercased() }
            let isVegan = labels.contains { $0.contains("vegan") }
            let isVeg = isVegan || labels.contains { $0.contains("vegetarian") || $0 == "veg" }
            let dietaryLabel: String? = isVegan ? "Vegan" : (isVeg ? "Veg" : nil)

            let matchedCategoryName = menu?.categories?.first(where: { category in
                category.products?.contains(where: { $0.id == productId }) == true
            })?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            let lowerCategoryOrName = (matchedCategoryName.isEmpty ? rawName : matchedCategoryName).lowercased()
            let actionTitle = (lowerCategoryOrName.contains("pizza") || lowerCategoryOrName.contains("salad")) ? "CUSTOMIZE" : "+ ADD"

            return HomeMenuItem(
                id: productId,
                title: rawName.uppercased(),
                categoryName: matchedCategoryName,
                description: desc,
                priceValue: product.cost,
                price: priceText,
                imageURL: imageURL,
                tag: tagText,
                dietaryLabel: dietaryLabel,
                isVeg: isVeg,
                isVegan: isVegan,
                calories: caloriesText,
                actionTitle: actionTitle
            )
        }
    }

    /// Products mapped dynamically from the Menu API response (no static fallback)
    var featuredProducts: [HomeMenuItem] {
        guard let apiCategories = menu?.categories else { return [] }
        let baseImagePath = menu?.imagepath
        var items: [HomeMenuItem] = []

        for category in apiCategories {
            let catName = category.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard let products = category.products else { continue }

            for product in products {
                if product.availability?.isdisabled == true { continue }
                let title = product.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !title.isEmpty else { continue }

                let desc = (product.shortdescription?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                    ? (product.shortdescription ?? "")
                    : (product.description ?? "")

                let priceText = product.cost.map { String(format: "$%.2f", $0) } ?? ""
                let imageURL = Self.resolveProductImageURL(product: product, baseImagePath: baseImagePath)
                let caloriesText = Self.formatCalories(
                    base: product.basecalories,
                    max: product.maxcalories,
                    separator: product.caloriesseparator
                )
                let tagText = product.tags?.first(where: { !($0.name ?? "").isEmpty })?.name
                    ?? product.menuitemlabels?.first(where: { !($0.name ?? "").isEmpty })?.name

                let labels = (product.menuitemlabels ?? []).compactMap { ($0.code ?? $0.name)?.lowercased() }
                    + (product.tags ?? []).compactMap { $0.name?.lowercased() }
                let isVegan = labels.contains { $0.contains("vegan") }
                let isVeg = isVegan || labels.contains { $0.contains("vegetarian") || $0 == "veg" }
                let dietaryLabel: String? = isVegan ? "Vegan" : (isVeg ? "Veg" : nil)

                let lowerCat = catName.lowercased()
                let actionTitle = (lowerCat.contains("pizza") || lowerCat.contains("salad")) ? "CUSTOMIZE" : "+ ADD"

                items.append(
                    HomeMenuItem(
                        id: product.id,
                        title: title.uppercased(),
                        categoryName: catName,
                        description: desc,
                        priceValue: product.cost,
                        price: priceText,
                        imageURL: imageURL,
                        tag: tagText,
                        dietaryLabel: dietaryLabel,
                        isVeg: isVeg,
                        isVegan: isVegan,
                        calories: caloriesText,
                        actionTitle: actionTitle
                    )
                )

                if items.count >= 10 {
                    return items
                }
            }
        }

        return items
    }

    /// All menu categories and products mapped dynamically from the fetchMenu API response
    var menuCategorySections: [MenuCategorySection] {
        guard let apiCategories = menu?.categories else { return [] }
        let baseImagePath = menu?.imagepath

        return apiCategories.compactMap { category in
            let catName = category.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !catName.isEmpty else { return nil }
            let products = category.products ?? []
            let lowerCat = catName.lowercased()

            let mappedItems: [MenuItemModel] = products.compactMap { product in
                if product.availability?.isdisabled == true { return nil }
                let rawTitle = product.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !rawTitle.isEmpty else { return nil }

                let desc = (product.shortdescription?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                    ? (product.shortdescription ?? "")
                    : (product.description ?? "")

                let priceText = product.cost.map { String(format: "$%.2f", $0) } ?? ""
                let imageURL = Self.resolveProductImageURL(product: product, baseImagePath: baseImagePath)
                let caloriesText = Self.formatCalories(
                    base: product.basecalories,
                    max: product.maxcalories,
                    separator: product.caloriesseparator
                )
                let tagText = product.tags?.first(where: { !($0.name ?? "").isEmpty })?.name
                    ?? product.menuitemlabels?.first(where: { !($0.name ?? "").isEmpty })?.name

                let labels = (product.menuitemlabels ?? []).compactMap { ($0.code ?? $0.name)?.lowercased() }
                    + (product.tags ?? []).compactMap { $0.name?.lowercased() }
                let isVegan = labels.contains { $0.contains("vegan") }
                let isVeg = isVegan || labels.contains { $0.contains("vegetarian") || $0 == "veg" }

                let requiresCustomization = lowerCat.contains("pizza")
                    || lowerCat.contains("salad")
                    || rawTitle.lowercased().contains("pizza")
                    || rawTitle.lowercased().contains("salad")

                return MenuItemModel(
                    id: "\(category.id)_\(product.id)",
                    productId: product.id,
                    categoryId: category.id,
                    categoryName: catName,
                    title: rawTitle.uppercased(),
                    description: desc,
                    priceValue: product.cost,
                    price: priceText,
                    imageURL: imageURL,
                    tag: tagText,
                    isVeg: isVeg,
                    isVegan: isVegan,
                    calories: caloriesText,
                    isSoldOut: false,
                    requiresCustomization: requiresCustomization,
                    isFavorite: false
                )
            }

            guard !mappedItems.isEmpty else { return nil }
            return MenuCategorySection(id: category.id, name: catName, items: mappedItems)
        }
    }

    /// Resolves a product ID, image URL, and formatted price from the loaded menu by title
    func menuProductMatch(forTitle title: String) -> (id: Int64, imageURL: URL?, price: String?)? {
        let target = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !target.isEmpty else { return nil }
        let sections = menuCategorySections

        if let exact = sections.flatMap(\.items).first(where: { $0.title.lowercased() == target }) {
            return (exact.productId, exact.imageURL, exact.price.isEmpty ? nil : exact.price)
        }
        if let partial = sections.flatMap(\.items).first(where: {
            let itemTitle = $0.title.lowercased()
            return itemTitle.contains(target) || target.contains(itemTitle)
        }) {
            return (partial.productId, partial.imageURL, partial.price.isEmpty ? nil : partial.price)
        }
        if target.contains("build your pizza"),
           let byo = sections.flatMap(\.items).first(where: {
               let lower = $0.title.lowercased()
               return lower.contains("create your own") || lower.contains("build your own") || lower.contains("mod")
           }) {
            return (byo.productId, byo.imageURL, byo.price.isEmpty ? nil : byo.price)
        }
        return nil
    }

    // MARK: - API Calls

    /// Fetches nearby restaurants from API, sorts them nearest-first, and fetches the menu for the nearest restaurant
    func fetchNearbyResturants(
        latitude: Double,
        longitude: Double,
        radius: Double = 25.0,
        deliveryMode: RestaurantDeliveryMode? = nil
    ) async {
        guard !isLoading else { return }

        guard (-90...90).contains(latitude), (-180...180).contains(longitude),
              radius > 0 else {
            errorMessage = "Invalid location coordinates."
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let parameters: [String: String] = [
                "lat": "\(40.7270278)",
                "long": "\(-73.9918977)",
                "radius": "\(radius)",
                "limit": "\(10)"
            ]

            let response: NearByResturentsModel = try await LSNetworkManager.shared.get(
                LSAPIEndpoints.findNearbyResturants(),
                parameters: parameters,
                apiType: .olo,
                requiresAuth: false
            )

            guard !Task.isCancelled else {
                isLoading = false
                return
            }

            let userLoc = CLLocation(latitude: latitude, longitude: longitude)
            var list = response.restaurants ?? []

            // Sort restaurants by distance ascending: most nearest restaurant on top (index 0)
            list.sort { r1, r2 in
                let d1: Double = {
                    if let lat1 = r1.latitude, let lon1 = r1.longitude {
                        return userLoc.distance(from: CLLocation(latitude: lat1, longitude: lon1))
                    } else if let dist = r1.distance {
                        return dist
                    }
                    return Double.greatestFiniteMagnitude
                }()
                let d2: Double = {
                    if let lat2 = r2.latitude, let lon2 = r2.longitude {
                        return userLoc.distance(from: CLLocation(latitude: lat2, longitude: lon2))
                    } else if let dist = r2.distance {
                        return dist
                    }
                    return Double.greatestFiniteMagnitude
                }()
                return d1 < d2
            }

            nearbyResturants = list
            isLoading = false
            LSLogger.info("Nearby Restaurants Count: \(nearbyResturants.count). Nearest is: \(nearestRestaurant?.displayName ?? "none")")

            // Use the nearest restaurant's integer `id` to fetch its menu
            if let nearest = nearestRestaurant, let nearestId = nearest.id {
                let hasValidSelection = selectedRestaurantId.map { selId in
                    list.contains(where: { $0.id == selId })
                } ?? false

                if !hasValidSelection {
                    selectedRestaurantId = nearestId
                    selectedStoreName = nearest.displayName
                }

                let targetRestaurantId = selectedRestaurantId ?? nearestId
                let mode = deliveryMode ?? currentDeliveryMode
                async let menuTask: Void = fetchMenu(for: targetRestaurantId, deliveryMode: mode)
                async let favoritesTask: Void = fetchLocalFavorites(for: targetRestaurantId, deliveryMode: mode)
                _ = await (menuTask, favoritesTask)
            }
        } catch is CancellationError {
            isLoading = false
            return
        } catch {
            isLoading = false
            if let networkError = error as? LSNetworkError {
                errorMessage = networkError.customerDisplayMessage
            } else {
                errorMessage = error.localizedDescription
            }
            LSLogger.error("Nearby Restaurants API Error: \(error.localizedDescription)")
        }
    }

    /// Updates the active store / delivery mode and refreshes the menu when the restaurant ID or delivery mode changes
    func selectStore(
        idString: String,
        storeName: String? = nil,
        orderType: Int? = nil
    ) async {
        let trimmedId = idString.trimmingCharacters(in: .whitespacesAndNewlines)
        if let parsedId = Int(trimmedId) {
            selectedRestaurantId = parsedId
            if let matched = nearbyResturants.first(where: { $0.id == parsedId }) {
                selectedStoreName = matched.displayName
            } else if let storeName, !storeName.isEmpty {
                selectedStoreName = storeName
            }
        } else if let storeName, !storeName.isEmpty {
            selectedStoreName = storeName
        }

        if let orderType {
            selectedOrderType = orderType
        }

        let mode = currentDeliveryMode
        guard !trimmedId.isEmpty else { return }

        let needsMenu = (menuResturentId != trimmedId || menuDeliveryMode != mode || menu == nil)
        let needsFavorites = (localFavoritesRestaurantId != trimmedId || localFavoritesDeliveryMode != mode || localFavorites == nil)

        async let menuTask: Void = needsMenu ? fetchMenu(for: trimmedId, deliveryMode: mode) : ()
        async let favoritesTask: Void = needsFavorites ? fetchLocalFavorites(for: trimmedId, deliveryMode: mode) : ()
        _ = await (menuTask, favoritesTask)
    }

    func fetchMenu(
        for restaurantId: Int,
        deliveryMode: RestaurantDeliveryMode
    ) async {
        await fetchMenu(for: String(restaurantId), deliveryMode: deliveryMode)
    }

    func fetchMenu(
        for restaurantId: String,
        deliveryMode: RestaurantDeliveryMode
    ) async {
        let trimmedId = restaurantId.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !trimmedId.isEmpty else {
            errorMessage = "Invalid restaurant."
            return
        }

        let requestKey = "\(trimmedId)_\(deliveryMode.rawValue)"
        if isMenuLoading && inFlightMenuKey == requestKey {
            return
        }

        let requestID = UUID()
        latestMenuRequestID = requestID
        inFlightMenuKey = requestKey
        isMenuLoading = true
        errorMessage = nil

        defer {
            if latestMenuRequestID == requestID {
                isMenuLoading = false
                inFlightMenuKey = nil
            }
        }

        do {

            // MARK: - Query Parameters

            let parameters: [String: String] = [
                "deliverymode": deliveryMode.rawValue
            ]

            // MARK: - API Call

            let response: MenuResponse =
                try await LSNetworkManager.shared.get(
                    LSAPIEndpoints.fetchMenuByRestaurantId(
                        for: trimmedId
                    ),
                    parameters: parameters,
                    apiType: .olo,
                    requiresAuth: false
                )

            // Ignore cancelled or superseded requests
            guard !Task.isCancelled, latestMenuRequestID == requestID else { return }

            menu = response
            menuResturentId = trimmedId
            menuDeliveryMode = deliveryMode
            if let parsedId = Int(trimmedId) {
                selectedRestaurantId = parsedId
            }

            let categoryCount = response.categories?.count ?? 0

            let productCount = response.categories?.reduce(0) {
                $0 + ($1.products?.count ?? 0)
            } ?? 0

            LSLogger.info(
                """
                Menu loaded:
                Restaurant: \(trimmedId)
                Delivery Mode: \(deliveryMode.rawValue)
                Categories: \(categoryCount)
                Products: \(productCount)
                """
            )

        } catch is CancellationError {

            return

        } catch {
            guard latestMenuRequestID == requestID else { return }

            if let networkError = error as? LSNetworkError {

                errorMessage = networkError.customerDisplayMessage

                LSLogger.error(
                    "Menu API Error: status=\(networkError.statusCode.map(String.init) ?? "n/a"), OLO num=\(networkError.oloErrorNumber.map(String.init) ?? "none")"
                )

            } else if let urlError = error as? URLError,
                      urlError.code == .notConnectedToInternet {

                errorMessage = "No internet connection."

            } else {

                errorMessage = error.localizedDescription

                LSLogger.error(
                    "Menu API Error: \(error.localizedDescription)"
                )
            }
        }
    }

    // MARK: - Local Favorites (Favorites In Your Area) API

    func fetchLocalFavorites(
        for restaurantId: Int,
        deliveryMode: RestaurantDeliveryMode
    ) async {
        await fetchLocalFavorites(for: String(restaurantId), deliveryMode: deliveryMode)
    }

    func fetchLocalFavorites(
        for restaurantId: String,
        deliveryMode: RestaurantDeliveryMode
    ) async {
        let trimmedId = restaurantId.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedId.isEmpty else {
            localFavoritesErrorMessage = "Invalid restaurant."
            return
        }

        let requestKey = "\(trimmedId)_\(deliveryMode.rawValue)"
        if isLocalFavoritesLoading && inFlightLocalFavoritesKey == requestKey {
            return
        }

        let requestID = UUID()
        latestLocalFavoritesRequestID = requestID
        inFlightLocalFavoritesKey = requestKey
        isLocalFavoritesLoading = true
        localFavoritesErrorMessage = nil

        defer {
            if latestLocalFavoritesRequestID == requestID {
                isLocalFavoritesLoading = false
                inFlightLocalFavoritesKey = nil
            }
        }

        do {
            let parameters: [String: String] = [
                "deliverymode": deliveryMode.rawValue
            ]

            let response: LocalFavoritesResponse =
                try await LSNetworkManager.shared.get(
                    LSAPIEndpoints.fetchFavouriteInYourArea(for: trimmedId),
                    parameters: parameters,
                    apiType: .olo,
                    requiresAuth: false
                )

            guard !Task.isCancelled, latestLocalFavoritesRequestID == requestID else { return }

            localFavorites = response
            localFavoritesRestaurantId = trimmedId
            localFavoritesDeliveryMode = deliveryMode

            let productCount = response.products?.count ?? 0
            LSLogger.info(
                """
                Local Favorites loaded:
                Restaurant: \(trimmedId)
                Delivery Mode: \(deliveryMode.rawValue)
                Products: \(productCount)
                """
            )
        } catch is CancellationError {
            return
        } catch {
            guard latestLocalFavoritesRequestID == requestID else { return }

            if let networkError = error as? LSNetworkError {
                localFavoritesErrorMessage = networkError.customerDisplayMessage
                LSLogger.error(
                    "Local Favorites API Error: status=\(networkError.statusCode.map(String.init) ?? "n/a"), OLO num=\(networkError.oloErrorNumber.map(String.init) ?? "none")"
                )
            } else if let urlError = error as? URLError,
                      urlError.code == .notConnectedToInternet {
                localFavoritesErrorMessage = "No internet connection."
            } else {
                localFavoritesErrorMessage = error.localizedDescription
                LSLogger.error("Local Favorites API Error: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Image Resolution Helpers

    private static func resolveCategoryImageURL(
        category: MenuCategories,
        baseImagePath: String?
    ) -> URL? {
        if let url = resolveImageURL(from: category.images, baseImagePath: baseImagePath) {
            return url
        }

        if let products = category.products {
            for product in products {
                if let url = resolveProductImageURL(product: product, baseImagePath: baseImagePath) {
                    return url
                }
            }
        }

        return nil
    }

    private static func resolveProductImageURL(
        product: MenuProduct,
        baseImagePath: String?
    ) -> URL? {
        if let url = resolveImageURL(from: product.images, baseImagePath: baseImagePath) {
            return url
        }
        if let filename = product.imagefilename,
           let url = buildImageURL(basePath: baseImagePath, filename: filename) {
            return url
        }
        return nil
    }

    private static func resolveLocalFavoriteImageURL(
        product: LocalFavoriteProduct,
        baseImagePath: String?
    ) -> URL? {
        if let images = product.images, !images.isEmpty {
            let preferred = images.first(where: { $0.isDefault == true }) ?? images.first
            if let urlString = preferred?.url?.trimmingCharacters(in: .whitespacesAndNewlines),
               !urlString.isEmpty,
               let directURL = URL(string: urlString),
               directURL.scheme != nil {
                return directURL
            }
            if let fileName = preferred?.fileName,
               let builtURL = buildImageURL(basePath: baseImagePath, filename: fileName) {
                return builtURL
            }
        }
        if let fileName = product.imageFileName,
           let url = buildImageURL(basePath: baseImagePath, filename: fileName) {
            return url
        }
        return nil
    }

    private static func formatCalories(base: String?, max: String?, separator: String?) -> String {
        let b = base?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let m = max?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let sep = separator?.trimmingCharacters(in: .whitespacesAndNewlines)
        if !b.isEmpty && !m.isEmpty && m != b {
            return "\(b)\(sep?.isEmpty == false ? sep! : "-")\(m) cal"
        } else if !b.isEmpty {
            return "\(b) cal"
        } else if !m.isEmpty {
            return "\(m) cal"
        }
        return ""
    }

    private static func resolveImageURL(
        from images: [MenuImage]?,
        baseImagePath: String?
    ) -> URL? {
        guard let images, !images.isEmpty else { return nil }
        let preferred = images.first(where: { $0.isdefault == true }) ?? images.first

        if let urlString = preferred?.url?.trimmingCharacters(in: .whitespacesAndNewlines),
           !urlString.isEmpty,
           let directURL = URL(string: urlString),
           directURL.scheme != nil {
            return directURL
        }

        if let filename = preferred?.filename,
           let builtURL = buildImageURL(basePath: baseImagePath, filename: filename) {
            return builtURL
        }

        return nil
    }

    private static func buildImageURL(basePath: String?, filename: String) -> URL? {
        let trimmedFile = filename.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedFile.isEmpty else { return nil }
        if trimmedFile.lowercased().hasPrefix("http://") || trimmedFile.lowercased().hasPrefix("https://") {
            return URL(string: trimmedFile)
        }
        guard let base = basePath?.trimmingCharacters(in: .whitespacesAndNewlines), !base.isEmpty else {
            return nil
        }
        let cleanBase = base.hasSuffix("/") ? String(base.dropLast()) : base
        let cleanFile = trimmedFile.hasPrefix("/") ? String(trimmedFile.dropFirst()) : trimmedFile
        return URL(string: "\(cleanBase)/\(cleanFile)")
    }

    // MARK: - Mapper Helper for OrderSetupView

    /// Converts the dynamic [Restaurant] list into [OrderStoreItem] for OrderSetupView
    func orderStoreItems(userLocation: CLLocation?) -> [OrderStoreItem] {
        guard !nearbyResturants.isEmpty else { return [] }

        return nearbyResturants.enumerated().map { index, restaurant in
            let id = String(restaurant.id ?? (index + 1))
            let name = restaurant.storename ?? restaurant.name ?? ""
            let city = restaurant.city ?? ""
            let state = restaurant.state ?? ""
            let cityState = [city, state].filter { !$0.isEmpty }.joined(separator: ", ")
            let zipCode = restaurant.zip?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            // Format distance string
            let distanceString: String = {
                if let userLoc = userLocation, let lat = restaurant.latitude, let lon = restaurant.longitude {
                    let distMeters = userLoc.distance(from: CLLocation(latitude: lat, longitude: lon))
                    let miles = distMeters / 1609.34
                    return String(format: "%.1f mi", miles)
                } else if let dist = restaurant.distance {
                    return String(format: "%.1f mi", dist)
                }
                return ""
            }()

            // Format full address
            let address = restaurant.fullAddress.isEmpty ? (restaurant.streetaddress ?? "") : restaurant.fullAddress

            // Format hours using restaurant timezone & embedded calendars when present
            let storeTZ = AppTimeManager.shared.resolveTimeZone(
                identifier: restaurant.timezone,
                storeName: name
            )
            let hours: String = {
                if let rawCalendars = restaurant.calendars, !rawCalendars.isEmpty {
                    let mappedCalendars = rawCalendars.map { cal in
                        RestaurantCalendar(
                            label: cal.label ?? "",
                            type: cal.type ?? "",
                            ranges: (cal.ranges ?? []).map {
                                RestaurantCalendarRange(
                                    start: $0.start ?? "",
                                    end: $0.end ?? "",
                                    weekday: $0.weekday ?? ""
                                )
                            }
                        )
                    }
                    let preferredType: RestaurantCalendarType = selectedOrderType == 1 ? .delivery : .business
                    let processed = RestaurantOperatingHoursProcessor.process(
                        calendars: mappedCalendars,
                        preferredType: preferredType,
                        fallbackTypes: [.business],
                        for: Date(),
                        in: storeTZ
                    )
                    let liveTime = AppTimeManager.shared.currentFormattedTime(for: storeTZ)
                    return "\(processed.formattedHoursText) store time · now \(liveTime)"
                }
                let liveTime = AppTimeManager.shared.currentFormattedTime(for: storeTZ)
                return "Store time · now \(liveTime)"
            }()

            let isAvailable = restaurant.isavailable ?? true
            let isOpen = restaurant.iscurrentlyopen ?? true
            let statusText = !isAvailable ? "Not accepting orders" : (isOpen ? "Open now" : "Scheduled only")

            let deliveryFeeText: String = {
                if restaurant.candeliver == true {
                    if let fee = restaurant.deliveryfee {
                        return String(format: "Delivery $%.2f", fee)
                    }
                    return "Delivery available"
                }
                return "No delivery"
            }()

            let prepTime = restaurant.cateringleadtimeminutes != nil ? "~\(restaurant.cateringleadtimeminutes!) min prep" : "~15 min prep"

            return OrderStoreItem(
                id: id,
                name: name,
                cityState: cityState,
                zipCode: zipCode,
                timeZoneIdentifier: restaurant.timezone,
                distance: distanceString,
                isNearest: index == 0, // Most nearest is at index 0
                address: address,
                hours: hours,
                pickupText: restaurant.canpickup == true ? "Pickup" : "No pickup",
                deliveryFeeText: deliveryFeeText,
                prepTimeText: prepTime,
                statusText: statusText,
                isAvailable: isAvailable
            )
        }
    }
}


// MARK: - Struct for decide Delivery Mode
enum RestaurantDeliveryMode: String {
    case pickup = "pickup"
    case delivery = "delivery"
}
