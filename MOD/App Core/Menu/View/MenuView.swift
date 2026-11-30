//
//  MenuView.swift
//  MOD
//
//  Created by Rajpal singh on 16/11/26.
//

import SwiftUI
import Combine

// MARK: - Notification for Tab Switching

extension Notification.Name {
    static let selectMenuTabWithCategory = Notification.Name("selectMenuTabWithCategory")
}

// MARK: - Menu Category Enum

enum MenuCategory: String, CaseIterable, Identifiable, Hashable {
    case all = "All"
    case pizzas = "Pizzas"
    case salads = "Salads"
    case sides = "Sides"
    case desserts = "Desserts"
    case kidsMeal = "Kids Meal"
    case beverages = "Beverages"
    case extra = "Extra"
    
    var id: String { rawValue }
    var title: String { rawValue }
    
    var sectionTitle: String {
        switch self {
        case .all: return "ALL"
        case .pizzas: return "PIZZAS"
        case .salads: return "SALADS"
        case .sides: return "SIDES"
        case .desserts: return "DESSERTS"
        case .kidsMeal: return "KIDS MEAL"
        case .beverages: return "BEVERAGES"
        case .extra: return "EXTRAS"
        }
    }
    
    var accentColor: Color {
        switch self {
        case .pizzas, .all:
            return Color("Button_red")
        case .salads:
            return Color("kale_green")
        case .sides:
            return Color(red: 0x9E / 255.0, green: 0x66 / 255.0, blue: 0x22 / 255.0)
        case .desserts:
            return Color("Button_red")
        case .kidsMeal:
            return Color(red: 0xE0 / 255.0, green: 0x7A / 255.0, blue: 0x2F / 255.0)
        case .beverages:
            return Color(red: 0x36 / 255.0, green: 0x82 / 255.0, blue: 0xA3 / 255.0)
        case .extra:
            return Color("Button_red")
        }
    }
}

// MARK: - Dietary Filter Enum

enum DietaryFilter: String, CaseIterable, Identifiable, Hashable {
    case all = "All"
    case veg = "Veg"
    case nonVeg = "Non-veg"
    case vegan = "Vegan"
    
    var id: String { rawValue }
    var title: String { rawValue }
}

// MARK: - Menu Item & Category Section Models

struct MenuCategorySection: Identifiable, Equatable {
    let id: Int64
    let name: String
    let items: [MenuItemModel]

    var sectionTitle: String {
        name.uppercased()
    }

    var accentColor: Color {
        let lower = name.lowercased()
        if lower.contains("salad") {
            return Color("kale_green")
        } else if lower.contains("side") || lower.contains("bread") || lower.contains("share") {
            return Color(red: 0x9E / 255.0, green: 0x66 / 255.0, blue: 0x22 / 255.0)
        } else if lower.contains("kid") {
            return Color(red: 0xE0 / 255.0, green: 0x7A / 255.0, blue: 0x2F / 255.0)
        } else if lower.contains("drink") || lower.contains("beverage") {
            return Color(red: 0x36 / 255.0, green: 0x82 / 255.0, blue: 0xA3 / 255.0)
        }
        return Color("Button_red")
    }
}

struct MenuItemModel: Identifiable, Equatable {
    let id: String
    let productId: Int64
    let categoryId: Int64
    let categoryName: String
    let title: String
    let description: String
    let priceValue: Double?
    let price: String
    let imageURL: URL?
    let tag: String?
    let isVeg: Bool
    let isVegan: Bool
    let calories: String
    let isSoldOut: Bool
    let requiresCustomization: Bool
    var isFavorite: Bool = false
}

// MARK: - Menu Coordinator Singleton

final class MenuCoordinator: ObservableObject {
    static let shared = MenuCoordinator()
    
    let objectWillChange = ObservableObjectPublisher()
    
    @Published var selectedCategory: MenuCategory = .all
    @Published var selectedCategoryId: Int64? = nil
    @Published var selectedCategoryName: String? = nil
    @Published var searchQuery: String = ""
    @Published var selectedDietaryFilter: DietaryFilter = .all
    
    func selectCategoryAndOpenMenu(_ category: MenuCategory) {
        selectedCategory = category
        selectedCategoryId = nil
        selectedCategoryName = category == .all ? nil : category.title
        NotificationCenter.default.post(name: .selectMenuTabWithCategory, object: category)
    }

    func selectAPICategoryAndOpenMenu(id: Int64?, name: String?) {
        selectedCategoryId = id
        selectedCategoryName = name
        selectedCategory = .all
        NotificationCenter.default.post(name: .selectMenuTabWithCategory, object: name)
    }

    func resetToAll() {
        selectedCategory = .all
        selectedCategoryId = nil
        selectedCategoryName = nil
    }
}

// MARK: - MenuView

struct MenuView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var coordinator = MenuCoordinator.shared
    @ObservedObject private var groupManager = GroupOrderManager.shared
    @ObservedObject private var homeViewModel = HomeViewModel.shared
    
    // MARK: - Configuration
    
    var initialCategory: MenuCategory? = nil
    var showDismissButton: Bool = false
    
    var onProfileTap: (() -> Void)? = nil
    var onCartTap: (() -> Void)? = nil
    var onCustomizeItem: ((MenuItemModel) -> Void)? = nil
    var onAddItem: ((MenuItemModel) -> Void)? = nil
    
    // MARK: - State
    
    @State private var showGroupCustomizationSheet: Bool = false
    
    @State private var selectedOrderType: Int = 0 // 0: Pickup, 1: Delivery
    @State private var storeName: String = ""
    @State private var pickupOption: String = "In-store pickup at"
    @State private var deliveryAddress: String = "Add a delivery address"
    @State private var whenText: String = "ASAP unavailable"
    @State private var whenSubtitle: String = "Schedule for later"
    @State private var showOrderSetup: Bool = false
    @State private var showCustomizationView: Bool = false
    @State private var selectedItemForCustomization: MenuItemModel? = nil
    @State private var orderSetupInitialTab: Int = 0
    @State private var orderSetupAutoScrollToWhen: Bool = false
    
    @State private var activeCategoryId: Int64? = nil
    @State private var activeDietFilter: DietaryFilter = .all
    @State private var searchText: String = ""
    @State private var favoritesState: [String: Bool] = [:]
    
    // MARK: - Dynamic Menu Categories & Items (FetchMenu API)
    
    private var apiSections: [MenuCategorySection] {
        homeViewModel.menuCategorySections
    }
    
    private var visibleSections: [MenuCategorySection] {
        if let activeId = activeCategoryId {
            return apiSections.filter { $0.id == activeId }
        }
        return apiSections
    }
    
    private func items(for section: MenuCategorySection) -> [MenuItemModel] {
        section.items.filter { item in
            // Search Query Filter
            let trimmedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedSearch.isEmpty {
                let q = trimmedSearch.lowercased()
                let matchesTitle = item.title.lowercased().contains(q)
                let matchesDesc = item.description.lowercased().contains(q)
                let matchesTag = item.tag?.lowercased().contains(q) ?? false
                let matchesCategory = item.categoryName.lowercased().contains(q)
                if !(matchesTitle || matchesDesc || matchesTag || matchesCategory) {
                    return false
                }
            }
            
            // Dietary Filter
            switch activeDietFilter {
            case .all:
                return true
            case .veg:
                return item.isVeg || item.isVegan
            case .nonVeg:
                return !item.isVeg && !item.isVegan
            case .vegan:
                return item.isVegan
            }
        }
    }
    
    private var displayedStoreName: String {
        if !storeName.isEmpty {
            return storeName
        }
        if !homeViewModel.selectedStoreName.isEmpty {
            return homeViewModel.selectedStoreName
        }
        return homeViewModel.nearestRestaurant?.displayName ?? "Select a store"
    }
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            Color("app_background")
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top Custom Navigation Bar
                topNavigationBar
                
                // Scrollable Content
                ScrollViewReader { scrollProxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            // 1. Order Setup / Group Order Banner Card (Snapshot media_1794984669960_ac7c15cc.png)
                            if let session = groupManager.currentSession {
                                groupOrderBannerCard(session: session)
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            } else {
                                orderModeCard
                                    .transition(.opacity)
                            }
                            
                            // 2. MENU Title & Store Info
                            menuTitleSection
                            
                            // 3. Search Bar
                            searchBar
                            
                            // 4. Horizontal Category Pills
                            categoryPillsRow(scrollProxy: scrollProxy)
                            
                            // 5. Dietary Filter Capsule Bar
                            dietaryFilterBar
                            
                            // 6. Menu Sections (Categorized Items)
                            menuSectionsList
                            
                            Spacer()
                                .frame(height: CartManager.shared.totalItemCount > 0 ? 80 : 50)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 30)
                        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: groupManager.currentSession)
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            syncSelectedCategoryFromCoordinator()
            if !homeViewModel.selectedStoreName.isEmpty {
                storeName = homeViewModel.selectedStoreName
            }
            selectedOrderType = homeViewModel.selectedOrderType
        }
        .task {
            if homeViewModel.menu == nil, !homeViewModel.isMenuLoading,
               let activeId = homeViewModel.selectedRestaurantId ?? homeViewModel.nearestRestaurant?.id {
                await homeViewModel.fetchMenu(for: activeId, deliveryMode: homeViewModel.currentDeliveryMode)
            }
        }
        .onReceive(homeViewModel.$selectedStoreName) { newStoreName in
            if !newStoreName.isEmpty {
                storeName = newStoreName
            }
        }
        .onReceive(homeViewModel.$selectedOrderType) { newOrderType in
            selectedOrderType = newOrderType
        }
        .onReceive(homeViewModel.$menu) { _ in
            syncSelectedCategoryFromCoordinator()
        }
        .onReceive(coordinator.$selectedCategoryId) { _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                syncSelectedCategoryFromCoordinator()
            }
        }
        .onReceive(coordinator.$selectedCategoryName) { _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                syncSelectedCategoryFromCoordinator()
            }
        }
        .onReceive(coordinator.$selectedCategory) { _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                syncSelectedCategoryFromCoordinator()
            }
        }
        .sheet(isPresented: $showOrderSetup) {
            OrderSetupView(
                initialOrderType: orderSetupInitialTab,
                autoScrollToWhen: orderSetupAutoScrollToWhen,
                currentStoreId: homeViewModel.selectedRestaurantId.map(String.init),
                currentStoreName: storeName,
                currentDeliveryAddress: deliveryAddress,
                currentPickupOption: pickupOption,
                currentWhenText: whenText,
                storesList: homeViewModel.orderStoreItems(userLocation: LSLocationManager.shared.location),
                isLoadingStores: homeViewModel.isLoading,
                onStoreChange: { store, newOrderType in
                    selectedOrderType = newOrderType
                    storeName = store.displayName
                    Task {
                        await homeViewModel.selectStore(
                            idString: store.id,
                            storeName: store.displayName,
                            orderType: newOrderType
                        )
                    }
                },
                onDoneWithStore: { newOrderType, newStoreId, newStoreName, newPickupOption, newAddress, newWhen in
                    selectedOrderType = newOrderType
                    storeName = newStoreName
                    pickupOption = newPickupOption
                    deliveryAddress = newAddress
                    whenText = newWhen
                    
                    if newWhen.lowercased().hasPrefix("asap") {
                        whenSubtitle = "Schedule for later"
                    } else {
                        whenSubtitle = newOrderType == 0 ? "Scheduled pickup" : "Scheduled delivery"
                    }
                    
                    Task {
                        await homeViewModel.selectStore(
                            idString: newStoreId,
                            storeName: newStoreName,
                            orderType: newOrderType
                        )
                        await CartViewModel.shared.syncWhenSelection(
                            storeIdString: newStoreId,
                            storeName: newStoreName,
                            whenText: newWhen
                        )
                    }
                    
                    showOrderSetup = false
                }
            )
        }
        .fullScreenCover(item: $selectedItemForCustomization) { item in
            let activeVendorId = (homeViewModel.selectedRestaurantId ?? homeViewModel.nearestRestaurant?.id).map(Int64.init)
            MenuCustomizationView(
                productId: item.productId,
                vendorId: activeVendorId,
                pizzaTitle: item.title,
                pizzaCategory: item.categoryName.isEmpty ? (item.title.uppercased().contains("SALAD") ? "SALADS" : "PIZZAS") : item.categoryName.uppercased(),
                pizzaDescription: item.description,
                pizzaImageName: "",
                productImageURL: item.imageURL,
                itemPrice: item.price,
                showRecipeStyle: false, // Recipe style is strictly hidden for particular pizzas in Menu
                onBack: {
                    selectedItemForCustomization = nil
                }
            )
        }
        .sheet(isPresented: $showGroupCustomizationSheet) {
            if let session = groupManager.currentSession,
               let group = groupManager.activeGroups.first(where: { $0.id == session.id }) {
                GroupDealCustomizationView(
                    group: group,
                    onBack: {
                        showGroupCustomizationSheet = false
                    },
                    onNavigateToMenu: {
                        showGroupCustomizationSheet = false
                    },
                    onCartTap: onCartTap,
                    onStarTap: onProfileTap
                )
            }
        }
    }
    
    // MARK: - Group Order Banner Card (Snapshot media_1794984669960_ac7c15cc.png)
    
    private func groupOrderBannerCard(session: GroupOrderingSession) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "person.2")
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(.white)
                .padding(.leading, 4)
            
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("Adding food for")
                        .font(.barlowRegular(size: 13.5))
                        .foregroundColor(.white.opacity(0.92))
                    
                    Text(session.participantName)
                        .font(.barlowBold(size: 14))
                        .foregroundColor(.white)
                    
                    Text("in")
                        .font(.barlowRegular(size: 13.5))
                        .foregroundColor(.white.opacity(0.92))
                }
                
                Text(session.groupName)
                    .font(.oswaldBold(size: 17))
                    .tracking(0.4)
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            Button(action: {
                showGroupCustomizationSheet = true
            }) {
                Text("BACK TO GROUP")
                    .font(.oswaldMedium(size: 13))
                    .tracking(0.6)
                    .foregroundColor(Color("app_black"))
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(
                        Capsule()
                            .fill(Color.white)
                            .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 2)
                    )
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(red: 0x8C / 255.0, green: 0x1E / 255.0, blue: 0x2A / 255.0))
                .shadow(color: Color("Button_red").opacity(0.3), radius: 6, x: 0, y: 3)
        )
    }
    
    // MARK: - Top Navigation Bar
    
    private var topNavigationBar: some View {
        ZStack {
            // Center: Screen Title
            Text("Menu")
                .font(.barlowBold(size: 18))
                .foregroundColor(Color("app_black"))
            
            // Left & Right Bar Buttons
            HStack {
                if showDismissButton {
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Color("app_black"))
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                Spacer()
                
                HStack(spacing: 16) {
                    // Profile / Star Button (Person icon when guest, Star icon when logged in)
                    TopProfileOrStarButton(action: onProfileTap, iconSize: 20)
                    
                    // Cart Icon with Live Item Count Badge
                    TopCartButton(action: {
                        if let onCartTap = onCartTap {
                            onCartTap()
                        } else {
                            CartManager.shared.showCartSheet = true
                            NotificationCenter.default.post(name: .showCartNotification, object: nil)
                        }
                    })
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background(Color("app_background"))
    }
    
    // MARK: - Order Mode & Store Selector Card
    
    private var orderModeCard: some View {
        VStack(spacing: 0) {
            // Segmented Switcher (Pickup vs Delivery)
            HStack(spacing: 0) {
                // Pickup
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        selectedOrderType = 0
                    }
                    if let activeId = homeViewModel.selectedRestaurantId ?? homeViewModel.nearestRestaurant?.id {
                        Task {
                            await homeViewModel.selectStore(idString: String(activeId), orderType: 0)
                        }
                    } else {
                        homeViewModel.selectedOrderType = 0
                    }
                }) {
                    HStack(spacing: 7) {
                        Image(systemName: "bag")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(selectedOrderType == 0 ? Color("Button_red") : Color("text_gary"))
                        Text("Pickup")
                            .font(.barlowSemiBold(size: 14.5))
                            .foregroundColor(selectedOrderType == 0 ? Color("app_black") : Color("text_gary"))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(
                        Group {
                            if selectedOrderType == 0 {
                                Capsule()
                                    .fill(Color.white)
                                    .shadow(color: Color.black.opacity(0.06), radius: 3, x: 0, y: 1)
                            } else {
                                Color.clear
                            }
                        }
                    )
                }
                .buttonStyle(PlainButtonStyle())
                
                // Delivery
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        selectedOrderType = 1
                    }
                    if let activeId = homeViewModel.selectedRestaurantId ?? homeViewModel.nearestRestaurant?.id {
                        Task {
                            await homeViewModel.selectStore(idString: String(activeId), orderType: 1)
                        }
                    } else {
                        homeViewModel.selectedOrderType = 1
                    }
                }) {
                    HStack(spacing: 7) {
                        Image(systemName: "box.truck")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(selectedOrderType == 1 ? Color("Button_red") : Color("text_gary"))
                        Text("Delivery")
                            .font(.barlowSemiBold(size: 14.5))
                            .foregroundColor(selectedOrderType == 1 ? Color("app_black") : Color("text_gary"))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(
                        Group {
                            if selectedOrderType == 1 {
                                Capsule()
                                    .fill(Color.white)
                                    .shadow(color: Color.black.opacity(0.06), radius: 3, x: 0, y: 1)
                            } else {
                                Color.clear
                            }
                        }
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(3)
            .background(
                Capsule()
                    .fill(Color(red: 0xF2 / 255.0, green: 0xEA / 255.0, blue: 0xDE / 255.0))
            )
            .padding(14)
            
            // Store & When Rows
            VStack(spacing: 0) {
                // Store Row
                Button(action: {
                    orderSetupInitialTab = selectedOrderType
                    orderSetupAutoScrollToWhen = false
                    showOrderSetup = true
                }) {
                    HStack(spacing: 14) {
                        Image(systemName: "storefront")
                            .font(.system(size: 17))
                            .foregroundColor(Color("Button_red"))
                            .frame(width: 24, height: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(selectedOrderType == 0 ? pickupOption : "Delivering from")
                                .font(.barlowRegular(size: 12))
                                .foregroundColor(Color("text_gary"))
                            Text(displayedStoreName)
                                .font(.barlowBold(size: 15))
                                .foregroundColor(Color("app_black"))
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color("text_gary").opacity(0.7))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .buttonStyle(PlainButtonStyle())
                
                Divider()
                    .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDF / 255.0))
                
                // When Row
                Button(action: {
                    orderSetupInitialTab = selectedOrderType
                    orderSetupAutoScrollToWhen = true
                    showOrderSetup = true
                }) {
                    HStack(spacing: 14) {
                        Image(systemName: "clock")
                            .font(.system(size: 17))
                            .foregroundColor(Color("Button_red"))
                            .frame(width: 24, height: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("When")
                                .font(.barlowRegular(size: 12))
                                .foregroundColor(Color("text_gary"))
                            Text(whenText)
                                .font(.barlowBold(size: 15))
                                .foregroundColor(Color("app_black"))
                            Text(whenSubtitle)
                                .font(.barlowMedium(size: 12))
                                .foregroundColor(Color(red: 0x9E / 255.0, green: 0x66 / 255.0, blue: 0x22 / 255.0))
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color("text_gary").opacity(0.7))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
        )
    }
    
    // MARK: - MENU Title Section
    
    private var menuTitleSection: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("MENU")
                .font(.oswaldMedium(size: 32))
                .tracking(0.8)
                .foregroundColor(Color("app_black"))
            
            Text("\(displayedStoreName.components(separatedBy: ",").first ?? displayedStoreName) · prices for this store")
                .font(.barlowRegular(size: 13))
                .foregroundColor(Color("text_gary"))
        }
        .padding(.top, 4)
    }
    
    // MARK: - Search Bar
    
    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16))
                .foregroundColor(Color("text_gary"))
            
            TextField("Search pizzas, toppings, drinks...", text: $searchText)
                .font(.barlowRegular(size: 14.5))
                .foregroundColor(Color("app_black"))
            
            if !searchText.isEmpty {
                Button(action: {
                    searchText = ""
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(Color("text_gary"))
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.gray.opacity(0.25), lineWidth: 1)
        )
    }
    
    // MARK: - Horizontal Category Pills
    
    private func categoryPillsRow(scrollProxy: ScrollViewProxy) -> some View {
        ScrollViewReader { pillProxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    categoryPillButton(categoryId: nil, title: "All")
                        .id("pill_all")
                    
                    ForEach(apiSections) { section in
                        categoryPillButton(categoryId: section.id, title: section.name)
                            .id("pill_\(section.id)")
                    }
                }
                .padding(.vertical, 2)
            }
            .onChange(of: activeCategoryId) { newId in
                withAnimation(.easeInOut(duration: 0.25)) {
                    if let newId {
                        pillProxy.scrollTo("pill_\(newId)", anchor: .center)
                    } else {
                        pillProxy.scrollTo("pill_all", anchor: .leading)
                    }
                }
            }
        }
    }
    
    private func categoryPillButton(categoryId: Int64?, title: String) -> some View {
        let isCatSelected = activeCategoryId == categoryId
        
        return Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                activeCategoryId = categoryId
                coordinator.selectedCategoryId = categoryId
                coordinator.selectedCategoryName = categoryId == nil ? nil : title
                coordinator.selectedCategory = .all
            }
        }) {
            Text(title)
                .font(isCatSelected ? .barlowBold(size: 13.5) : .barlowSemiBold(size: 13.5))
                .foregroundColor(isCatSelected ? .white : Color("app_black"))
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(
                    Capsule()
                        .fill(isCatSelected ? Color("Button_red") : Color.white)
                )
                .overlay(
                    Capsule()
                        .stroke(isCatSelected ? Color("Button_red") : Color.gray.opacity(0.25), lineWidth: 1)
                )
                .shadow(color: isCatSelected ? Color("Button_red").opacity(0.2) : Color.black.opacity(0.02), radius: 3, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func syncSelectedCategoryFromCoordinator() {
        if let coordId = coordinator.selectedCategoryId,
           apiSections.contains(where: { $0.id == coordId }) {
            activeCategoryId = coordId
            return
        }
        
        let targetName: String? = {
            if let name = coordinator.selectedCategoryName, !name.isEmpty {
                return name
            }
            if let initial = initialCategory, initial != .all {
                return initial.title
            }
            if coordinator.selectedCategory != .all {
                return coordinator.selectedCategory.title
            }
            return nil
        }()
        
        if let targetName {
            let lower = targetName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let exact = apiSections.first(where: { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == lower }) {
                activeCategoryId = exact.id
            } else if let partial = apiSections.first(where: {
                let sec = $0.name.lowercased()
                return sec.contains(lower) || lower.contains(sec)
            }) {
                activeCategoryId = partial.id
            } else {
                activeCategoryId = nil
            }
        } else {
            activeCategoryId = nil
        }
    }
    
    // MARK: - Dietary Filter Capsule Bar
    
    private var dietaryFilterBar: some View {
        HStack(spacing: 0) {
            ForEach(DietaryFilter.allCases, id: \.self) { filter in
                dietaryFilterButton(filter: filter)
            }
        }
        .padding(3)
        .background(
            Capsule()
                .fill(Color(red: 0xF3 / 255.0, green: 0xEC / 255.0, blue: 0xDE / 255.0))
        )
    }
    
    private func dietaryFilterButton(filter: DietaryFilter) -> some View {
        let isFilterSelected = activeDietFilter == filter
        
        return Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                activeDietFilter = filter
            }
        }) {
            HStack(spacing: 6) {
                switch filter {
                case .all:
                    EmptyView()
                case .veg:
                    ZStack {
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(Color("kale_green"), lineWidth: 1.4)
                            .frame(width: 14, height: 14)
                        Circle()
                            .fill(Color("kale_green"))
                            .frame(width: 6, height: 6)
                    }
                case .nonVeg:
                    ZStack {
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(Color(red: 0x8A / 255.0, green: 0x2A / 255.0, blue: 0x28 / 255.0), lineWidth: 1.4)
                            .frame(width: 14, height: 14)
                        Image(systemName: "triangle.fill")
                            .font(.system(size: 6))
                            .foregroundColor(Color(red: 0x8A / 255.0, green: 0x2A / 255.0, blue: 0x28 / 255.0))
                    }
                case .vegan:
                    ZStack {
                        Circle()
                            .stroke(Color("kale_green"), lineWidth: 1.4)
                            .frame(width: 14, height: 14)
                        Circle()
                            .fill(Color("kale_green"))
                            .frame(width: 6, height: 6)
                    }
                }
                
                Text(filter.rawValue)
                    .font(.barlowSemiBold(size: 13))
                    .foregroundColor(isFilterSelected ? Color("app_black") : Color("app_black").opacity(0.75))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                Group {
                    if isFilterSelected {
                        Capsule()
                            .fill(Color.white)
                            .shadow(color: Color.black.opacity(0.06), radius: 2, x: 0, y: 1)
                    } else {
                        Color.clear
                    }
                }
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Menu Sections List
    
    private var menuSectionsList: some View {
        let populatedSections = visibleSections.compactMap { section -> (section: MenuCategorySection, items: [MenuItemModel])? in
            let sectionItems = items(for: section)
            return sectionItems.isEmpty ? nil : (section, sectionItems)
        }
        
        return VStack(alignment: .leading, spacing: 24) {
            if homeViewModel.isMenuLoading && apiSections.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Loading menu...")
                        .font(.barlowMedium(size: 13.5))
                        .foregroundColor(Color("text_gary"))
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 32)
            } else if apiSections.isEmpty {
                VStack(spacing: 10) {
                    Text(homeViewModel.errorMessage ?? "No menu available for this store.")
                        .font(.barlowMedium(size: 14))
                        .foregroundColor(Color("text_gary"))
                        .multilineTextAlignment(.center)
                    
                    if let activeId = homeViewModel.selectedRestaurantId ?? homeViewModel.nearestRestaurant?.id {
                        Button("Retry") {
                            Task {
                                await homeViewModel.fetchMenu(for: activeId, deliveryMode: homeViewModel.currentDeliveryMode)
                            }
                        }
                        .font(.barlowBold(size: 14))
                        .foregroundColor(Color("Button_red"))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 32)
            } else if populatedSections.isEmpty {
                VStack(spacing: 10) {
                    Text("No matching items found.")
                        .font(.barlowMedium(size: 14))
                        .foregroundColor(Color("text_gary"))
                    
                    if !searchText.isEmpty || activeDietFilter != .all || activeCategoryId != nil {
                        Button("Clear filters") {
                            withAnimation {
                                searchText = ""
                                activeDietFilter = .all
                                activeCategoryId = nil
                                coordinator.resetToAll()
                            }
                        }
                        .font(.barlowBold(size: 13.5))
                        .foregroundColor(Color("Button_red"))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 32)
            } else {
                ForEach(populatedSections, id: \.section.id) { entry in
                    VStack(alignment: .leading, spacing: 14) {
                        // Section Title & Counter Badge & Accent Underline
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 8) {
                                Text(entry.section.sectionTitle)
                                    .font(.oswaldBold(size: 22))
                                    .tracking(0.8)
                                    .foregroundColor(Color("app_black"))
                                
                                Text("\(entry.items.count)")
                                    .font(.barlowBold(size: 11.5))
                                    .foregroundColor(Color("text_gary"))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule()
                                            .fill(Color(red: 0xEE / 255.0, green: 0xEE / 255.0, blue: 0xEE / 255.0))
                                    )
                                
                                Spacer()
                            }
                            
                            // Colored Accent Bar (e.g. Red for Pizzas, Green for Salads)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(entry.section.accentColor)
                                .frame(width: 44, height: 3)
                        }
                        
                        // Items in this Category
                        VStack(spacing: 12) {
                            ForEach(entry.items) { item in
                                menuItemCard(item: item)
                            }
                        }
                    }
                    .id(entry.section.id)
                }
            }
        }
    }
    
    // MARK: - Menu Item Card
    
    private func menuItemCard(item: MenuItemModel) -> some View {
        let isFav = favoritesState[item.id] ?? item.isFavorite
        
        return HStack(spacing: 0) {
            // Left Image Container (Circular cutout food image on pizza_found background)
            ZStack(alignment: .topLeading) {
                // Background Warm Cream Box
                Color("pizza_found")
                
                VStack {
                    Spacer(minLength: 8)
                    if let imageURL = item.imageURL {
                        AsyncImage(url: imageURL) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            default:
                                Image(systemName: "fork.knife")
                                    .font(.system(size: 24, weight: .medium))
                                    .foregroundColor(Color("Button_red"))
                            }
                        }
                        .frame(width: 96, height: 96)
                        .clipShape(Circle())
                        .shadow(color: Color.black.opacity(0.12), radius: 6, x: 0, y: 3)
                    } else {
                        Circle()
                            .fill(Color.white.opacity(0.65))
                            .frame(width: 96, height: 96)
                            .overlay(
                                Image(systemName: "fork.knife")
                                    .font(.system(size: 24, weight: .medium))
                                    .foregroundColor(Color("Button_red"))
                            )
                    }
                    Spacer(minLength: 8)
                }
                .frame(maxWidth: .infinity)
                
                // Item tag badge at top-left (e.g. Popular, Value, New, Sold out)
                if let tag = item.tag {
                    Text(tag)
                        .font(.oswaldMedium(size: 11))
                        .tracking(0.4)
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(item.isSoldOut ? Color.gray.opacity(0.85) : Color("roma_red"))
                        )
                        .padding(.top, 10)
                        .padding(.leading, 10)
                }
            }
            .frame(width: 124)
            
            // Right Details Panel
            VStack(alignment: .leading, spacing: 6) {
                // Title and Heart Button
                HStack(alignment: .center) {
                    // Item Name using Oswald Light Font (as per instruction, in dark red/burgundy)
                    Text(item.title)
                        .font(.oswaldLight(size: 19))
                        .tracking(0.4)
                        .foregroundColor(Color("app_black"))
                        .lineLimit(1)
                    
                    Spacer()
                    
                    // Favorite Heart Button
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                            favoritesState[item.id] = !isFav
                        }
                    }) {
                        ZStack {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                                )
                                .shadow(color: Color.black.opacity(0.04), radius: 2, x: 0, y: 1)
                            
                            Image(systemName: isFav ? "suit.heart.fill" : "suit.heart")
                                .font(.system(size: 14, weight: isFav ? .bold : .medium))
                                .foregroundColor(isFav ? Color("Button_red") : Color("app_black").opacity(0.75))
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // Description (NO TRUNCATION - full text visible across natural lines)
                if !item.description.isEmpty {
                    Text(item.description)
                        .font(.barlowRegular(size: 13))
                        .foregroundColor(Color("text_gary"))
                        .lineLimit(nil)
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                // Dietary Pill & Calorie Row
                HStack(spacing: 8) {
                    dietaryBadge(isVeg: item.isVeg, isVegan: item.isVegan)
                    
                    if !item.calories.isEmpty {
                        Text(item.calories)
                            .font(.barlowRegular(size: 12.5))
                            .foregroundColor(Color("text_gary"))
                    }
                    
                    Spacer()
                }
                .padding(.top, 2)
                
                // Price & Action Button Row
                HStack(alignment: .center) {
                    Text(item.price)
                        .font(.oswaldBold(size: 21))
                        .foregroundColor(Color("app_black"))
                    
                    Spacer()
                    
                    if item.isSoldOut {
                        Text("SOLD OUT")
                            .font(.oswaldMedium(size: 13))
                            .tracking(0.8)
                            .foregroundColor(Color.gray.opacity(0.7))
                            .padding(.horizontal, 18)
                            .frame(height: 36)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0xF2 / 255.0, green: 0xF2 / 255.0, blue: 0xF2 / 255.0))
                            )
                    } else {
                        Button(action: {
                            if item.requiresCustomization {
                                if let onCustomizeItem = onCustomizeItem {
                                    onCustomizeItem(item)
                                } else {
                                    selectedItemForCustomization = item
                                }
                            } else {
                                let priceVal = item.priceValue ?? Double(item.price.replacingOccurrences(of: "$", with: "")) ?? 0.0
                                let calVal = Int(item.calories.components(separatedBy: CharacterSet.decimalDigits.inverted).joined())
                                CartManager.shared.addItem(
                                    title: item.title,
                                    price: priceVal,
                                    quantity: 1,
                                    details: item.description,
                                    calories: calVal,
                                    imageName: ""
                                )
                                groupManager.addFoodItemToCurrentSession(title: item.title, price: priceVal)
                                onAddItem?(item)
                            }
                        }) {
                            Text(item.requiresCustomization ? "CUSTOMIZE" : "+ ADD")
                                .font(.oswaldMedium(size: 13.5))
                                .tracking(1.0)
                                .foregroundColor(.white)
                                .padding(.horizontal, 18)
                                .frame(height: 36)
                                .background(
                                    Capsule()
                                        .fill(Color("Button_red"))
                                        .shadow(color: Color("Button_red").opacity(0.3), radius: 4, x: 0, y: 2)
                                )
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .frame(minHeight: 148)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
    }
    
    // MARK: - Dietary Badge Helper
    
    private func dietaryBadge(isVeg: Bool, isVegan: Bool) -> some View {
        let dietaryColor: Color = (isVeg || isVegan) ? Color("kale_green") : Color(red: 0x8A / 255.0, green: 0x2A / 255.0, blue: 0x28 / 255.0)
        let title: String = isVegan ? "Vegan" : (isVeg ? "Veg" : "Non-veg")
        
        return HStack(spacing: 5) {
            ZStack {
                if isVegan {
                    Circle()
                        .stroke(dietaryColor, lineWidth: 1.2)
                        .frame(width: 13, height: 13)
                    Circle()
                        .fill(dietaryColor)
                        .frame(width: 6, height: 6)
                } else if isVeg {
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(dietaryColor, lineWidth: 1.2)
                        .frame(width: 13, height: 13)
                    Circle()
                        .fill(dietaryColor)
                        .frame(width: 6, height: 6)
                } else {
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(dietaryColor, lineWidth: 1.2)
                        .frame(width: 13, height: 13)
                    Image(systemName: "triangle.fill")
                        .font(.system(size: 6))
                        .foregroundColor(dietaryColor)
                }
            }
            
            Text(title)
                .font(.barlowSemiBold(size: 12))
                .foregroundColor(dietaryColor)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .stroke(Color(red: 0xE5 / 255.0, green: 0xDF / 255.0, blue: 0xD3 / 255.0), lineWidth: 1)
                .background(Capsule().fill(Color.white))
        )
    }
}

// MARK: - Preview

struct MenuView_Previews: PreviewProvider {
    static var previews: some View {
        MenuView()
    }
}
