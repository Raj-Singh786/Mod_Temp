//
//  OrderSetupView.swift
//  MOD
//
//  Created by Rajpal singh on 16/11/26.
//

import SwiftUI
import Foundation
import CoreLocation

// MARK: - Store Model

struct OrderStoreItem: Identifiable, Equatable {
    let id: String
    let name: String
    let cityState: String
    let zipCode: String
    let timeZoneIdentifier: String?
    let distance: String
    let isNearest: Bool
    let address: String
    let hours: String
    let pickupText: String
    let deliveryFeeText: String
    let prepTimeText: String
    let statusText: String
    let isAvailable: Bool
    
    var displayName: String {
        let city = cityState.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !city.isEmpty && !name.lowercased().contains(city.lowercased()) {
            return "\(name), \(city)"
        }
        return name
    }
}

// MARK: - Pickup Option Model

struct OrderPickupOptionItem: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let iconName: String
}

// MARK: - Schedule Date & Time Slot Models

struct OrderScheduleDateItem: Identifiable, Equatable {
    let id: Int
    let title: String
    let subtitle: String
}

struct OrderTimeSlotItem: Identifiable, Equatable {
    let id: String
    let startTime: String
    let endTime: String
    
    var displayTime: String {
        "\(startTime) -\(endTime)"
    }
}

// MARK: - Diagonal Striped Pattern (for disabled store)

struct DiagonalStripesShape: Shape {
    let spacing: CGFloat
    
    init(spacing: CGFloat = 16) {
        self.spacing = spacing
    }
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let total = rect.width + rect.height
        for x in stride(from: -rect.height, to: total, by: spacing) {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.height))
        }
        return path
    }
}

// MARK: - OrderSetupView

struct OrderSetupView: View {
    @Environment(\.dismiss) private var dismiss
    
    // MARK: - Configuration / Inputs
    
    var initialOrderType: Int = 0 // 0: Pickup, 1: Delivery
    var autoScrollToWhen: Bool = false
    var currentStoreId: String? = nil
    var currentStoreName: String = ""
    var currentDeliveryAddress: String = "Add a delivery address"
    var currentPickupOption: String = "In-store pickup"
    var currentWhenText: String = "ASAP unavailable"
    var dynamicStores: [OrderStoreItem] = []
    var isLoadingStores: Bool = false
    
    var onStoreChange: ((_ store: OrderStoreItem, _ orderType: Int) -> Void)? = nil
    var onDoneWithStore: ((_ orderType: Int, _ storeId: String, _ storeName: String, _ pickupOption: String, _ address: String, _ when: String) -> Void)? = nil
    var onDone: ((_ orderType: Int, _ storeName: String, _ pickupOption: String, _ address: String, _ when: String) -> Void)? = nil
    
    // MARK: - State
    
    @ObservedObject private var homeViewModel = HomeViewModel.shared
    @ObservedObject private var operatingHoursVM = RestaurantOperatingHoursViewModel.shared
    @ObservedObject private var cartViewModel = CartViewModel.shared
    @State private var selectedOrderType: Int = 0 // 0: Pickup, 1: Delivery
    @State private var searchZipCode: String = ""
    @State private var selectedStoreId: String = ""
    @State private var selectedPickupOptionId: String = "instore"
    @State private var isLocationFilterActive: Bool = true
    @State private var selectedWhenOption: Int = 1 // 0: ASAP, 1: Schedule for later
    @State private var selectedDay: String = "Today"
    @State private var selectedPickupTime: String = "11:30 AM"

    // Store Transfer Confirmation & Feedback
    @State private var pendingStoreTransferTarget: OrderStoreItem? = nil
    @State private var showStoreTransferConfirmation: Bool = false
    @State private var failedTransferTargetStore: OrderStoreItem? = nil
    @State private var showTransferResultAlert: Bool = false
    @State private var transferResultTitle: String = ""
    @State private var transferResultMessage: String = ""
    @State private var transferBannerText: String? = nil
    
    // Delivery Address fields
    @State private var deliveryStreetAddress: String = ""
    @State private var deliveryInstructions: String = "Leave at door"
    @State private var showNewAddressSheet: Bool = false
    @State private var showManageAddressesSheet: Bool = false
    @State private var tempNewAddress: String = ""
    @State private var tempNewInstructions: String = ""
    
    // MARK: - Delivery Address Helper
    
    private var displayAddressText: String {
        let trimmed = deliveryStreetAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && trimmed != "Add a delivery address" {
            return trimmed
        }
        return "No saved address yet."
    }
    
    // MARK: - Active Store TimeZone & Operating Hours
    
    private var activeStore: OrderStoreItem? {
        stores.first(where: { $0.id == selectedStoreId })
    }
    
    private var activeStoreTimeZone: TimeZone {
        let storeName = activeStore?.name ?? currentStoreName
        return AppTimeManager.shared.resolveTimeZone(
            identifier: activeStore?.timeZoneIdentifier,
            storeName: storeName
        )
    }
    
    private var effectiveScheduleDayTitle: String {
        selectedWhenOption == 0 ? "Today" : selectedDay
    }
    
    private var selectedScheduleDate: Date {
        AppTimeManager.shared.dateForScheduleDayTitle(effectiveScheduleDayTitle, in: activeStoreTimeZone)
    }
    
    private var selectedScheduleDateString: String {
        AppTimeManager.shared.apiDateString(for: selectedScheduleDate, in: activeStoreTimeZone)
    }
    
    private var operatingHoursFetchKey: String {
        "\(selectedStoreId)_\(selectedScheduleDateString)"
    }
    
    private var allStoresFetchKey: String {
        stores.map(\.id).joined(separator: ",")
    }
    
    private var hasLoadedHoursForSelectedDay: Bool {
        guard let selectedIntId = Int64(selectedStoreId) else { return false }
        if operatingHoursVM.loadedRestaurantId == selectedIntId,
           operatingHoursVM.loadedFromDate == selectedScheduleDateString {
            return true
        }
        if let activeStore,
           operatingHoursVM.processedHours(
               for: activeStore,
               orderType: selectedOrderType,
               on: selectedScheduleDate
           ) != nil {
            return true
        }
        return false
    }
    
    private var hasLoadedHoursForToday: Bool {
        guard let selectedIntId = Int64(selectedStoreId) else { return false }
        if operatingHoursVM.loadedRestaurantId == selectedIntId,
           operatingHoursVM.loadedFromDate == AppTimeManager.shared.apiDateString(for: Date(), in: activeStoreTimeZone) {
            return true
        }
        if let activeStore,
           operatingHoursVM.processedHours(for: activeStore, orderType: selectedOrderType, on: Date()) != nil {
            return true
        }
        return false
    }
    
    private var activeOperatingHours: ProcessedOperatingHours {
        if let activeStore,
           let cachedForDay = operatingHoursVM.processedHours(
               for: activeStore,
               orderType: selectedOrderType,
               on: selectedScheduleDate
           ) {
            return cachedForDay
        }
        return operatingHoursVM.processedHoursForOrderType(
            selectedOrderType,
            on: selectedScheduleDate,
            in: activeStoreTimeZone
        )
    }
    
    private var todayOperatingHours: ProcessedOperatingHours {
        if let activeStore,
           let cachedToday = operatingHoursVM.processedHours(
               for: activeStore,
               orderType: selectedOrderType,
               on: Date()
           ) {
            return cachedToday
        }
        return operatingHoursVM.processedHoursForOrderType(
            selectedOrderType,
            on: Date(),
            in: activeStoreTimeZone
        )
    }
    
    // MARK: - Estimated Delivery Arrival Time
    
    private var arrivalEstimateString: String {
        let storeTZ = activeStoreTimeZone
        let arrivalDate = Date().addingTimeInterval(45 * 60)
        let formatter = DateFormatter()
        formatter.timeZone = storeTZ
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "h:mm a"
        let timeStr = formatter.string(from: arrivalDate)
        let abbrev = AppTimeManager.shared.abbreviation(for: storeTZ)
        return "Arrives around \(timeStr) \(abbrev) if you order now"
    }
    
    // MARK: - Dynamic Days List (Store TimeZone)
    
    private var availableDays: [String] {
        let storeTZ = activeStoreTimeZone
        var calendar = Foundation.Calendar(identifier: .gregorian)
        calendar.timeZone = storeTZ
        let now = Date()
        var days: [String] = []
        for i in 0..<7 {
            guard let date = calendar.date(byAdding: .day, value: i, to: now) else { continue }
            if i == 0 {
                days.append("Today")
            } else if i == 1 {
                days.append("Tomorrow")
            } else {
                let formatter = DateFormatter()
                formatter.timeZone = storeTZ
                formatter.locale = Locale(identifier: "en_US")
                formatter.dateFormat = "EEE M/d"
                days.append(formatter.string(from: date))
            }
        }
        return days
    }
    
    private var effectivePickupTimes: [String] {
        if hasLoadedHoursForSelectedDay {
            let apiSlots = activeOperatingHours.timeSlotStrings(intervalMinutes: 15)
            if !apiSlots.isEmpty {
                return apiSlots
            }
        }
        return availablePickupTimes
    }
    
    // MARK: - Pickup Times (15-min intervals)
    
    private let availablePickupTimes: [String] = [
        "11:30 AM", "11:45 AM",
        "12:00 PM", "12:15 PM", "12:30 PM", "12:45 PM",
        "1:00 PM", "1:15 PM", "1:30 PM", "1:45 PM",
        "2:00 PM", "2:15 PM", "2:30 PM", "2:45 PM",
        "3:00 PM", "3:15 PM", "3:30 PM", "3:45 PM",
        "4:00 PM", "4:15 PM", "4:30 PM", "4:45 PM",
        "5:00 PM", "5:15 PM", "5:30 PM", "5:45 PM",
        "6:00 PM", "6:15 PM", "6:30 PM", "6:45 PM",
        "7:00 PM", "7:15 PM", "7:30 PM", "7:45 PM",
        "8:00 PM", "8:15 PM", "8:30 PM", "8:45 PM",
        "9:00 PM", "9:15 PM", "9:30 PM", "9:45 PM",
        "10:00 PM"
    ]
    
    // MARK: - Store List
    
    private var trimmedSearchQuery: String {
        searchZipCode.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private var isZipSearchActive: Bool {
        !trimmedSearchQuery.isEmpty
    }
    
    private var stores: [OrderStoreItem] {
        if !dynamicStores.isEmpty {
            return dynamicStores
        }
        return homeViewModel.orderStoreItems(userLocation: LSLocationManager.shared.location)
    }
    
    private var displayedStores: [OrderStoreItem] {
        let list = stores
        let query = trimmedSearchQuery.lowercased()
        guard !query.isEmpty else { return list }
        
        let isNumericZip = query.allSatisfy { $0.isNumber || $0 == "-" }
        let filtered = list.filter { store in
            let zipLower = store.zipCode.lowercased()
            if isNumericZip {
                return zipLower.contains(query) || store.address.lowercased().contains(query)
            }
            return zipLower.contains(query) ||
                store.name.lowercased().contains(query) ||
                store.cityState.lowercased().contains(query) ||
                store.address.lowercased().contains(query)
        }
        
        return filtered.sorted { lhs, rhs in
            let lhsZip = lhs.zipCode.lowercased()
            let rhsZip = rhs.zipCode.lowercased()
            let lhsRank = lhsZip == query ? 0 : (lhsZip.hasPrefix(query) ? 1 : 2)
            let rhsRank = rhsZip == query ? 0 : (rhsZip.hasPrefix(query) ? 1 : 2)
            return lhsRank < rhsRank
        }
    }
    
    // MARK: - Pickup Options
    
    private let pickupOptions: [OrderPickupOptionItem] = [
        OrderPickupOptionItem(
            id: "instore",
            title: "In-store pickup",
            subtitle: "Grab it from the pickup shelf",
            iconName: "storefront.fill"
        )
    ]
    
    // MARK: - Initializer
    
    init(
        initialOrderType: Int = 0,
        autoScrollToWhen: Bool = false,
        currentStoreId: String? = nil,
        currentStoreName: String = "",
        currentDeliveryAddress: String = "Add a delivery address",
        currentPickupOption: String = "In-store pickup",
        currentWhenText: String = "ASAP unavailable",
        storesList: [OrderStoreItem] = [],
        isLoadingStores: Bool = false,
        onStoreChange: ((_ store: OrderStoreItem, _ orderType: Int) -> Void)? = nil,
        onDoneWithStore: ((_ orderType: Int, _ storeId: String, _ storeName: String, _ pickupOption: String, _ address: String, _ when: String) -> Void)? = nil,
        onDone: ((_ orderType: Int, _ storeName: String, _ pickupOption: String, _ address: String, _ when: String) -> Void)? = nil
    ) {
        self.initialOrderType = initialOrderType
        self.autoScrollToWhen = autoScrollToWhen
        self.currentStoreId = currentStoreId
        self.currentStoreName = currentStoreName
        self.currentDeliveryAddress = currentDeliveryAddress
        self.currentPickupOption = currentPickupOption
        self.currentWhenText = currentWhenText
        self.dynamicStores = storesList
        self.isLoadingStores = isLoadingStores
        self.onStoreChange = onStoreChange
        self.onDoneWithStore = onDoneWithStore
        self.onDone = onDone
        
        _selectedOrderType = State(initialValue: initialOrderType)
        _deliveryStreetAddress = State(initialValue: currentDeliveryAddress == "Add a delivery address" ? "" : currentDeliveryAddress)
        
        let isASAP = currentWhenText.lowercased().contains("asap") && !currentWhenText.lowercased().contains("unavailable")
        _selectedWhenOption = State(initialValue: isASAP ? 0 : 1)
        
        if currentWhenText.contains("·") && !isASAP {
            let parts = currentWhenText.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count >= 2 {
                _selectedDay = State(initialValue: parts[0])
                _selectedPickupTime = State(initialValue: parts[1])
            }
        }
        
        // Auto-select current store ID, matched store name, or nearest store (on top of list)
        let listToMatch = !storesList.isEmpty ? storesList : []
        if let currentStoreId, !currentStoreId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           (listToMatch.isEmpty || listToMatch.contains(where: { $0.id == currentStoreId })) {
            _selectedStoreId = State(initialValue: currentStoreId)
        } else if let matched = listToMatch.first(where: { currentStoreName.contains($0.name) }) {
            _selectedStoreId = State(initialValue: matched.id)
        } else if let nearest = listToMatch.first {
            _selectedStoreId = State(initialValue: nearest.id)
        } else {
            _selectedStoreId = State(initialValue: "")
        }
    }
    
    // MARK: - Body
    
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.white
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top Sheet Grab Bar & Header
                headerView
                
                // Scrollable Content
                ScrollViewReader { scrollProxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            // 1. Pickup vs Delivery Segmented Switcher
                            segmentedSwitcher
                            
                            // 2. STORE Section
                            storeSection
                            
                            // 3. Conditional: Pickup Options vs Delivery Address
                            if selectedOrderType == 0 {
                                pickupOptionsSection
                            } else {
                                deliveryAddressSection
                            }
                            
                            // 4. WHEN Section (with expandable time slots)
                            whenSection(scrollProxy: scrollProxy)
                            
                            // Bottom spacer so content is not hidden by sticky DONE button
                            Spacer()
                                .frame(height: 90)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                    }
                    .onAppear {
                        selectedOrderType = initialOrderType
                        if autoScrollToWhen {
                            selectedWhenOption = 1
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                withAnimation(.easeInOut(duration: 0.4)) {
                                    scrollProxy.scrollTo("when_section", anchor: .top)
                                }
                            }
                        }
                    }
                }
            }
            
            // Bottom Sticky Done Button
            bottomActionBar

            if cartViewModel.isTransferringBasket {
                Color.black.opacity(0.25)
                    .ignoresSafeArea()
                VStack(spacing: 12) {
                    ProgressView()
                        .scaleEffect(1.1)
                        .tint(Color("Button_red"))
                    Text("Updating store & prices...")
                        .font(.barlowSemiBold(size: 14))
                        .foregroundColor(Color("app_black"))
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 18)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.15), radius: 12, x: 0, y: 4)
                )
            }
        }
        .alert("Change Store?", isPresented: $showStoreTransferConfirmation, presenting: pendingStoreTransferTarget) { targetStore in
            Button("Cancel", role: .cancel) {
                pendingStoreTransferTarget = nil
            }
            Button("Change Store") {
                pendingStoreTransferTarget = nil
                confirmStoreTransfer(to: targetStore)
            }
        } message: { targetStore in
            Text("Do you want to change your store to \(targetStore.displayName)? Order prices and item availability can vary from one store to another.")
        }
        .alert(transferResultTitle, isPresented: $showTransferResultAlert) {
            if let failedTarget = failedTransferTargetStore {
                Button("Keep Current Store", role: .cancel) {
                    failedTransferTargetStore = nil
                }
                Button("Clear Cart & Switch", role: .destructive) {
                    failedTransferTargetStore = nil
                    cartViewModel.clearSavedBasket()
                    CartManager.shared.clearCart()
                    applyStoreSelectionImmediately(failedTarget)
                }
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: {
            Text(transferResultMessage)
        }
        .onAppear {
            syncSelectedStore()
            // Match current pickup option
            if let opt = pickupOptions.first(where: { $0.title == currentPickupOption }) {
                selectedPickupOptionId = opt.id
            }
        }
        .task {
            if homeViewModel.nearbyResturants.isEmpty,
               let loc = LSLocationManager.shared.location {
                await homeViewModel.fetchNearbyResturants(
                    latitude: loc.coordinate.latitude,
                    longitude: loc.coordinate.longitude
                )
            }
        }
        .task(id: allStoresFetchKey) {
            guard !stores.isEmpty else { return }
            async let hoursTask: Void = operatingHoursVM.fetchAllOperatingHours(for: stores, date: Date())
            async let leadTimesTask: Void = operatingHoursVM.fetchEstimatedLeadTimes(for: stores)
            _ = await (hoursTask, leadTimesTask)
            if let restaurantId = Int64(selectedStoreId), restaurantId > 0 {
                await operatingHoursVM.fetchOperatingHours(
                    for: restaurantId,
                    date: selectedScheduleDate,
                    timeZone: activeStoreTimeZone
                )
            }
        }
        .task(id: operatingHoursFetchKey) {
            guard let restaurantId = Int64(selectedStoreId), restaurantId > 0 else { return }
            await operatingHoursVM.fetchOperatingHours(
                for: restaurantId,
                date: selectedScheduleDate,
                timeZone: activeStoreTimeZone
            )
            if hasLoadedHoursForSelectedDay {
                let slots = activeOperatingHours.timeSlotStrings(intervalMinutes: 15)
                if !slots.isEmpty, !slots.contains(selectedPickupTime) {
                    selectedPickupTime = slots[0]
                }
            }
        }
        .onChange(of: dynamicStores) { _ in
            syncSelectedStore()
        }
        .onChange(of: homeViewModel.nearbyResturants.count) { _ in
            syncSelectedStore()
        }
        .sheet(isPresented: $showNewAddressSheet) {
            newAddressSheet
        }
        .sheet(isPresented: $showManageAddressesSheet) {
            manageAddressesSheet
        }
    }
    
    // MARK: - Header View
    
    private var headerView: some View {
        VStack(spacing: 10) {
            // Sheet Grab Handle
            Capsule()
                .fill(Color.gray.opacity(0.35))
                .frame(width: 38, height: 4.5)
                .padding(.top, 8)
            
            // Header Bar
            HStack(alignment: .center) {
                Text("ORDER SETUP")
                    .font(.oswaldMedium(size: 22))
                    .tracking(0.6)
                    .foregroundColor(Color("app_black"))
                
                Spacer()
                
                // Close (X) Button
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color("app_black"))
                        .frame(width: 32, height: 32)
                        .background(
                            Circle()
                                .stroke(Color.gray.opacity(0.25), lineWidth: 1)
                                .background(Circle().fill(Color.white))
                        )
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
        .background(Color.white)
    }
    
    // MARK: - Segmented Switcher (Pickup vs Delivery)
    
    private var segmentedSwitcher: some View {
        HStack(spacing: 0) {
            // Pickup
            Button(action: {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                    selectedOrderType = 0
                }
                if let activeStore = stores.first(where: { $0.id == selectedStoreId }) {
                    onStoreChange?(activeStore, 0)
                }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "bag")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(selectedOrderType == 0 ? Color("Button_red") : Color("text_gary"))
                    Text("Pickup")
                        .font(.barlowSemiBold(size: 15))
                        .foregroundColor(selectedOrderType == 0 ? Color("app_black") : Color("text_gary"))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 42)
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
                if let activeStore = stores.first(where: { $0.id == selectedStoreId }) {
                    onStoreChange?(activeStore, 1)
                }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "box.truck")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(selectedOrderType == 1 ? Color("Button_red") : Color("text_gary"))
                    Text("Delivery")
                        .font(.barlowSemiBold(size: 15))
                        .foregroundColor(selectedOrderType == 1 ? Color("app_black") : Color("text_gary"))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 42)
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
                .fill(Color(red: 0xF3 / 255.0, green: 0xEB / 255.0, blue: 0xDF / 255.0))
        )
    }
    
    // MARK: - STORE Section
    
    private var storeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Title
            Text("STORE")
                .font(.oswaldMedium(size: 16))
                .tracking(0.6)
                .foregroundColor(Color("app_black"))
            
            // Search by ZIP code & Search Button
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    TextField("Search by ZIP code", text: $searchZipCode)
                        .font(.barlowRegular(size: 14))
                        .foregroundColor(Color("app_black"))
                        .keyboardType(.numbersAndPunctuation)
                        .submitLabel(.search)
                        .onSubmit {
                            performZipSearch()
                        }
                    
                    if !searchZipCode.isEmpty {
                        Button(action: {
                            withAnimation {
                                searchZipCode = ""
                                isLocationFilterActive = true
                            }
                            syncSelectedStore()
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 15))
                                .foregroundColor(Color.gray.opacity(0.6))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white))
                )
                
                // Black Search Button
                Button(action: {
                    performZipSearch()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12, weight: .bold))
                        Text("SEARCH")
                            .font(.oswaldBold(size: 13))
                            .tracking(0.8)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 21, style: .continuous)
                            .fill(Color("app_black"))
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            // USE MY CURRENT LOCATION Button
            Button(action: {
                dismissKeyboard()
                withAnimation {
                    searchZipCode = ""
                    isLocationFilterActive = true
                }
                if let nearest = stores.first {
                    handleStoreSelection(nearest)
                }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "dot.scope")
                        .font(.system(size: 14, weight: .bold))
                    Text("USE MY CURRENT LOCATION")
                        .font(.oswaldMedium(size: 13.5))
                        .tracking(0.8)
                }
                .foregroundColor(Color("app_black"))
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(
                    Capsule()
                        .stroke(Color.gray.opacity(0.35), lineWidth: 1)
                        .background(Capsule().fill(Color.white))
                )
            }
            .buttonStyle(PlainButtonStyle())
            
            // Nearest Location Banner
            if !isZipSearchActive, isLocationFilterActive, let nearestStore = stores.first {
                HStack(alignment: .center, spacing: 8) {
                    Image("map12")
                        .resizable()
                            .scaledToFit()
                            .frame(width: 15, height: 15)
                    
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 3) {
                            Text("Nearest to")
                                .font(.barlowRegular(size: 12.5))
                                .foregroundColor(Color(red: 0x2C / 255.0, green: 0x5D / 255.0, blue: 0x6E / 255.0))
                            Text("Current location:")
                                .font(.barlowBold(size: 12.5))
                                .foregroundColor(Color(red: 0x2C / 255.0, green: 0x5D / 255.0, blue: 0x6E / 255.0))
                        }
                        Text(nearestStore.displayName)
                            .font(.barlowBold(size: 12.5))
                            .foregroundColor(Color(red: 0x2C / 255.0, green: 0x5D / 255.0, blue: 0x6E / 255.0))
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        withAnimation {
                            isLocationFilterActive = false
                        }
                    }) {
                        Text("Clear")
                            .font(.barlowRegular(size: 13))
                            .foregroundColor(Color("Button_red"))
                            .underline()
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(red: 0xEE / 255.0, green: 0xF6 / 255.0, blue: 0xF9 / 255.0))
                )
            }
            
            // Stores List
            if let banner = transferBannerText, !banner.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(Color("kale_green"))
                        .padding(.top, 1)
                    Text(banner)
                        .font(.barlowSemiBold(size: 12.5))
                        .foregroundColor(Color("app_black"))
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color("kale_green").opacity(0.10))
                )
            }

            if stores.isEmpty && (isLoadingStores || homeViewModel.isLoading) {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Finding nearby restaurants...")
                        .font(.barlowMedium(size: 13.5))
                        .foregroundColor(Color("text_gary"))
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 20)
            } else if displayedStores.isEmpty {
                VStack(spacing: 6) {
                    Text(
                        isZipSearchActive
                            ? "No nearby restaurants found for \"\(trimmedSearchQuery)\"."
                            : "No nearby restaurants found."
                    )
                    .font(.barlowSemiBold(size: 14))
                    .foregroundColor(Color("app_black"))
                    Text(
                        isZipSearchActive
                            ? "Try a different ZIP code or tap Use My Current Location."
                            : (homeViewModel.errorMessage ?? "Enable location access to load nearby stores.")
                    )
                    .font(.barlowRegular(size: 12.5))
                    .foregroundColor(Color("text_gary"))
                    .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 20)
            } else {
                VStack(spacing: 12) {
                    ForEach(displayedStores) { store in
                        storeCardView(store: store)
                    }
                }
            }
        }
    }
    
    private func performZipSearch() {
        dismissKeyboard()
        withAnimation {
            isLocationFilterActive = false
        }
        if let firstMatch = displayedStores.first(where: { $0.isAvailable }) ?? displayedStores.first,
           !displayedStores.contains(where: { $0.id == selectedStoreId }) {
            handleStoreSelection(firstMatch)
        }
    }
    
    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
    
    private func syncSelectedStore() {
        let activeStores = isZipSearchActive ? displayedStores : stores
        if !selectedStoreId.isEmpty, activeStores.contains(where: { $0.id == selectedStoreId }) {
            return
        }
        if let currentStoreId, activeStores.contains(where: { $0.id == currentStoreId }) {
            selectedStoreId = currentStoreId
        } else if let basketVendorId = cartViewModel.activeTransferableBasket?.vendorId,
                  activeStores.contains(where: { $0.id == String(basketVendorId) }) {
            selectedStoreId = String(basketVendorId)
        } else if let matched = activeStores.first(where: { currentStoreName.contains($0.name) }) {
            selectedStoreId = matched.id
        } else if let nearest = activeStores.first {
            selectedStoreId = nearest.id
        }
    }

    private func handleStoreSelection(_ store: OrderStoreItem) {
        guard store.isAvailable, !cartViewModel.isTransferringBasket else { return }
        guard store.id != selectedStoreId else { return }

        if let activeBasket = cartViewModel.activeTransferableBasket,
           let targetVendorId = Int64(store.id),
           targetVendorId != activeBasket.vendorId {
            pendingStoreTransferTarget = store
            showStoreTransferConfirmation = true
            return
        }

        applyStoreSelectionImmediately(store)
    }

    private func applyStoreSelectionImmediately(_ store: OrderStoreItem) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            selectedStoreId = store.id
        }
        onStoreChange?(store, selectedOrderType)
    }

    private func confirmStoreTransfer(to targetStore: OrderStoreItem) {
        guard let activeBasket = cartViewModel.activeTransferableBasket,
              let targetVendorId = Int64(targetStore.id),
              targetVendorId > 0 else {
            applyStoreSelectionImmediately(targetStore)
            return
        }

        Task {
            let response = await cartViewModel.transferBasket(
                basketId: activeBasket.id,
                toVendorId: targetVendorId
            )

            guard let response, let transferredBasket = response.basket else {
                failedTransferTargetStore = targetStore
                transferResultTitle = "Unable to Change Store"
                transferResultMessage = cartViewModel.transferBasketErrorMessage
                    ?? "Could not transfer your basket to \(targetStore.displayName)."
                showTransferResultAlert = true
                return
            }

            if response.handoffModeApplied == false,
               let mode = transferredBasket.deliverymode?.lowercased() {
                selectedOrderType = (mode == "delivery" || mode == "dispatch") ? 1 : 0
            }

            if response.timeWantedApplied == false,
               (transferredBasket.timewanted?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) {
                selectedWhenOption = 0
            }

            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                selectedStoreId = targetStore.id
            }

            if let onStoreChange {
                onStoreChange(targetStore, selectedOrderType)
            } else {
                await homeViewModel.selectStore(
                    idString: targetStore.id,
                    storeName: targetStore.displayName,
                    orderType: selectedOrderType
                )
            }

            let formattedSubtotal = String(format: "$%.2f", transferredBasket.subtotal ?? 0.0)
            transferBannerText = "Store changed to \(targetStore.displayName) · Updated subtotal \(formattedSubtotal)"

            if let notice = cartViewModel.transferBasketNotice, !notice.isEmpty {
                failedTransferTargetStore = nil
                transferResultTitle = "Store Changed"
                transferResultMessage = "\(notice)\n\nUpdated subtotal: \(formattedSubtotal)"
                showTransferResultAlert = true
            }
        }
    }
    
    // MARK: - Store Card View
    
    private func storeCardView(store: OrderStoreItem) -> some View {
        let isSelected = selectedStoreId == store.id
        
        return Button(action: {
            handleStoreSelection(store)
        }) {
            HStack(alignment: .top, spacing: 12) {
                // Radio Button
                ZStack {
                    Circle()
                        .stroke(isSelected ? Color("Button_red") : Color.gray.opacity(0.45), lineWidth: 1.6)
                        .frame(width: 17, height: 17)
                    
                    if isSelected {
                        Circle()
                            .fill(Color("Button_red"))
                            .frame(width: 9, height: 9)
                    }
                }
                .padding(.top, 2)
                
                // Store Details
                VStack(alignment: .leading, spacing: 5) {
                    // Title & Distance Badge
                    HStack(spacing: 6) {
                        Text("\(store.name) · \(store.cityState)")
                            .font(.barlowBold(size: 14.5))
                            .foregroundColor(Color("app_black"))
                        
                        if store.isNearest {
                            Text("Nearest · \(store.distance)")
                                .font(.barlowBold(size: 11))
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color("Button_red")))
                        } else {
                            Text(store.distance)
                                .font(.barlowBold(size: 11))
                                .foregroundColor(Color("app_black"))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(Color(red: 0xF0 / 255.0, green: 0xEA / 255.0, blue: 0xDF / 255.0)))
                        }
                        
                        Spacer()
                    }
                    
                    // Address
                    Text(store.address)
                        .font(.barlowRegular(size: 12))
                        .foregroundColor(Color("text_gary"))
                    
                    // Hours Row (Real operating hours from calendars API for each restaurant)
                    let storeIdInt = Int64(store.id)
                    let isStoreHoursLoading = storeIdInt.map { operatingHoursVM.loadingRestaurantIds.contains($0) } ?? false
                    let storeTZ = AppTimeManager.shared.resolveTimeZone(
                        identifier: store.timeZoneIdentifier,
                        storeName: store.name
                    )
                    let liveStoreTime = AppTimeManager.shared.currentFormattedTime(for: storeTZ)
                    
                    HStack(spacing: 5) {
                        Image(systemName: "clock")
                            .font(.system(size: 11))
                            .foregroundColor(Color("text_gary"))
                        
                        if let processed = operatingHoursVM.processedHours(
                            for: store,
                            orderType: selectedOrderType,
                            on: Date()
                        ) {
                            Text("\(processed.formattedHoursText) store time · now \(liveStoreTime)")
                                .font(.barlowRegular(size: 11.5))
                                .foregroundColor(processed.isClosed ? Color("Button_red") : Color("text_gary"))
                                .lineLimit(1)
                        } else if isStoreHoursLoading {
                            HStack(spacing: 4) {
                                ProgressView()
                                    .scaleEffect(0.65)
                                Text("Loading hours...")
                                    .font(.barlowRegular(size: 11.5))
                                    .foregroundColor(Color("text_gary"))
                            }
                        } else {
                            Text(store.hours)
                                .font(.barlowRegular(size: 11.5))
                                .foregroundColor(Color("text_gary"))
                                .lineLimit(1)
                        }
                    }
                    
                    // Badges Row
                    HStack(spacing: 8) {
                        // Pickup
                        Text(store.pickupText)
                            .font(.barlowSemiBold(size: 11.5))
                            .foregroundColor(Color("app_black"))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0xF6 / 255.0, green: 0xF1 / 255.0, blue: 0xE7 / 255.0))
                            )
                        
                        // Delivery fee
                        Text(store.deliveryFeeText)
                            .font(.barlowSemiBold(size: 11.5))
                            .foregroundColor(Color("app_black"))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0xF6 / 255.0, green: 0xF1 / 255.0, blue: 0xE7 / 255.0))
                            )
                        
                        // Prep / ASAP Lead Time
                        if let storeIdInt,
                           let leadMinutes = operatingHoursVM.estimatedLeadTimeMinutes(for: storeIdInt) {
                            Text("ASAP ~\(leadMinutes) min")
                                .font(.barlowSemiBold(size: 11.5))
                                .foregroundColor(Color("kale_green"))
                        } else if let storeIdInt,
                                  operatingHoursVM.hasLeadTimeQuote(for: storeIdInt) {
                            Text("ASAP unavailable")
                                .font(.barlowRegular(size: 11.5))
                                .foregroundColor(Color("text_gary"))
                        } else if operatingHoursVM.isLoadingLeadTimes {
                            Text("Checking ASAP...")
                                .font(.barlowRegular(size: 11.5))
                                .foregroundColor(Color("text_gary"))
                        } else {
                            Text(store.prepTimeText)
                                .font(.barlowRegular(size: 11.5))
                                .foregroundColor(Color("text_gary"))
                        }
                    }
                    .padding(.top, 2)
                    
                    // Status Badge (Scheduled only / Not accepting orders)
                    if store.statusText == "Scheduled only" {
                        Text(store.statusText)
                            .font(.barlowSemiBold(size: 11))
                            .foregroundColor(Color(red: 0x9E / 255.0, green: 0x66 / 255.0, blue: 0x22 / 255.0))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0xFE / 255.0, green: 0xF3 / 255.0, blue: 0xDB / 255.0))
                            )
                            .padding(.top, 2)
                    } else if store.statusText == "Not accepting orders" {
                        Text(store.statusText)
                            .font(.barlowSemiBold(size: 11))
                            .foregroundColor(Color(red: 0xB0 / 255.0, green: 0x55 / 255.0, blue: 0x20 / 255.0))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0xFE / 255.0, green: 0xEB / 255.0, blue: 0xDD / 255.0))
                            )
                            .padding(.top, 2)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack {
                    if !store.isAvailable {
                        // Diagonal striped pattern for disabled store
                        DiagonalStripesShape(spacing: 14)
                            .stroke(Color.gray.opacity(0.12), lineWidth: 2)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else if isSelected {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(red: 0xFF / 255.0, green: 0xFA / 255.0, blue: 0xFA / 255.0))
                    } else {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white)
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? Color("Button_red") : Color.gray.opacity(0.25), lineWidth: isSelected ? 1.6 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
        .opacity(store.isAvailable ? 1.0 : 0.85)
    }
    
    // MARK: - PICKUP OPTION Section
    
    private var pickupOptionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pickup option")
                .font(.barlowBold(size: 14.5))
                .foregroundColor(Color("app_black"))
            
            VStack(spacing: 10) {
                ForEach(pickupOptions) { option in
                    let isOptSelected = selectedPickupOptionId == option.id
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            selectedPickupOptionId = option.id
                        }
                    }) {
                        HStack(spacing: 14) {
                            Image(systemName: option.iconName)
                                .font(.system(size: 18))
                                .foregroundColor(Color("Button_red"))
                                .frame(width: 24, height: 24)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.title)
                                    .font(.barlowBold(size: 14))
                                    .foregroundColor(Color("app_black"))
                                Text(option.subtitle)
                                    .font(.barlowRegular(size: 12))
                                    .foregroundColor(Color("text_gary"))
                            }
                            
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.white)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(isOptSelected ? Color("Button_red") : Color.gray.opacity(0.25), lineWidth: isOptSelected ? 1.6 : 1)
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            
            // Pickup Shelf Info Callout Box
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle")
                    .font(.system(size: 16))
                    .foregroundColor(Color(red: 0x4A / 255.0, green: 0x7E / 255.0, blue: 0x8F / 255.0))
                    .padding(.top, 1)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pickup shelf is left of the ordering counter.")
                        .font(.barlowSemiBold(size: 13))
                        .foregroundColor(Color(red: 0x2C / 255.0, green: 0x5D / 255.0, blue: 0x6E / 255.0))
                    Text("Show your order name or number.")
                        .font(.barlowRegular(size: 12))
                        .foregroundColor(Color(red: 0x2C / 255.0, green: 0x5D / 255.0, blue: 0x6E / 255.0))
                }
                
                Spacer()
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(red: 0xEE / 255.0, green: 0xF6 / 255.0, blue: 0xF9 / 255.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color(red: 0xD7 / 255.0, green: 0xE8 / 255.0, blue: 0xEF / 255.0), lineWidth: 1)
            )
        }
    }
    
    // MARK: - DELIVERY ADDRESS Section
    
    private var deliveryAddressSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            Text("DELIVERY ADDRESS")
                .font(.oswaldMedium(size: 16))
                .tracking(0.6)
                .foregroundColor(Color("app_black"))
            
            // Subtitle: e.g. "No saved address yet."
            Text(displayAddressText)
                .font(.barlowRegular(size: 14))
                .foregroundColor(Color("text_gary"))
            
            // Buttons Row: "+ NEW ADDRESS" & "MANAGE ADDRESSES"
            HStack(spacing: 16) {
                // + NEW ADDRESS
                Button(action: {
                    tempNewAddress = ""
                    tempNewInstructions = ""
                    showNewAddressSheet = true
                }) {
                    HStack(spacing: 6) {
                        Text("+")
                            .font(.system(size: 14, weight: .medium))
                        Text("NEW ADDRESS")
                            .font(.oswaldMedium(size: 13))
                            .tracking(0.8)
                    }
                    .foregroundColor(Color("app_black"))
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(
                        Capsule()
                            .stroke(Color(red: 0xEA / 255.0, green: 0xE6 / 255.0, blue: 0xDE / 255.0), lineWidth: 1)
                            .background(Capsule().fill(Color.white))
                    )
                }
                .buttonStyle(PlainButtonStyle())
                
                // MANAGE ADDRESSES
                Button(action: {
                    showManageAddressesSheet = true
                }) {
                    Text("MANAGE ADDRESSES")
                        .font(.oswaldMedium(size: 13))
                        .tracking(0.8)
                        .foregroundColor(Color("app_black"))
                }
                .buttonStyle(PlainButtonStyle())
                
                Spacer()
            }
            .padding(.top, 2)
            
            // 1. Leave at door Card
            VStack(alignment: .leading, spacing: 5) {
                Text("Leave at door")
                    .font(.barlowBold(size: 15))
                    .foregroundColor(Color("app_black"))
                    .padding(.leading, 26)
                
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "house")
                        .font(.system(size: 16))
                        .foregroundColor(Color("Button_red"))
                        .frame(width: 16, height: 16)
                    
                    Text("Contactless delivery. More delivery options are planned for a later phase.")
                        .font(.barlowRegular(size: 13))
                        .foregroundColor(Color("text_gary"))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color(red: 0xEA / 255.0, green: 0xE6 / 255.0, blue: 0xDE / 255.0), lineWidth: 1)
            )
            
            // 2. ESTIMATED DELIVERY Card
            VStack(alignment: .leading, spacing: 12) {
                // Red Tag
                Text("ESTIMATED DELIVERY")
                    .font(.oswaldBold(size: 12.5))
                    .tracking(0.8)
                    .foregroundColor(Color("Button_red"))
                
                // Approximately 45 minutes
                Text("APPROXIMATELY 45 MINUTES")
                    .font(.oswaldMedium(size: 25))
                    .tracking(0.4)
                    .foregroundColor(Color("app_black"))
                
                // Arrival note
                Text(arrivalEstimateString)
                    .font(.barlowRegular(size: 13.5))
                    .foregroundColor(Color("text_gary"))
                
                VStack(spacing: 11) {
                    // Restaurant preparation
                    HStack {
                        HStack(spacing: 8) {
                            Text("Restaurant preparation")
                                .font(.barlowRegular(size: 14))
                                .foregroundColor(Color("app_black"))
                            
                            Text("OLO")
                                .font(.barlowBold(size: 11))
                                .foregroundColor(Color(red: 0x8A / 255.0, green: 0x7E / 255.0, blue: 0x70 / 255.0))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(
                                    Capsule()
                                        .fill(Color(red: 0xF5 / 255.0, green: 0xEF / 255.0, blue: 0xE6 / 255.0))
                                )
                        }
                        
                        Spacer()
                        
                        Text("20 min")
                            .font(.barlowBold(size: 14))
                            .foregroundColor(Color("app_black"))
                    }
                    
                    // Courier delivery estimate
                    HStack {
                        HStack(spacing: 8) {
                            Text("Courier delivery estimate")
                                .font(.barlowRegular(size: 14))
                                .foregroundColor(Color("app_black"))
                            
                            Text("DoorDash")
                                .font(.barlowBold(size: 11))
                                .foregroundColor(Color(red: 0x8A / 255.0, green: 0x7E / 255.0, blue: 0x70 / 255.0))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(
                                    Capsule()
                                        .fill(Color(red: 0xF5 / 255.0, green: 0xEF / 255.0, blue: 0xE6 / 255.0))
                                )
                        }
                        
                        Spacer()
                        
                        Text("20 min")
                            .font(.barlowBold(size: 14))
                            .foregroundColor(Color("app_black"))
                    }
                    
                    // Dispatch & hand-off
                    HStack {
                        Text("Dispatch & hand-off")
                            .font(.barlowRegular(size: 14))
                            .foregroundColor(Color("app_black"))
                        
                        Spacer()
                        
                        Text("5 min")
                            .font(.barlowBold(size: 14))
                            .foregroundColor(Color("app_black"))
                    }
                }
                .padding(.top, 4)
                
                // Disclaimer caption
                Text("Simulated integration values for the prototype. Updates when the store, address or store prep time changes.")
                    .font(.barlowRegular(size: 12))
                    .foregroundColor(Color("text_gary"))
                    .lineSpacing(2.5)
                    .padding(.top, 4)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color(red: 0xEA / 255.0, green: 0xE6 / 255.0, blue: 0xDE / 255.0), lineWidth: 1)
            )
        }
    }
    
    // MARK: - WHEN Section
    
    private func whenSection(scrollProxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            Text("WHEN WOULD YOU LIKE YOUR ORDER?")
                .font(.oswaldBold(size: 15))
                .tracking(0.6)
                .foregroundColor(Color("app_black"))
            
            // 1. ASAP Option Card
            let isASAPSelected = selectedWhenOption == 0
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    selectedWhenOption = 0
                }
            }) {
                HStack(alignment: .top, spacing: 14) {
                    // Radio Circle
                    ZStack {
                        Circle()
                            .stroke(isASAPSelected ? Color("Button_red") : Color.gray.opacity(0.35), lineWidth: 1.6)
                            .frame(width: 20, height: 20)
                        
                        if isASAPSelected {
                            Circle()
                                .fill(Color("Button_red"))
                                .frame(width: 10, height: 10)
                        }
                    }
                    .padding(.top, 2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        let isASAPOpen = hasLoadedHoursForToday && todayOperatingHours.isOpen(at: Date())
                        let selectedLeadMinutes = Int64(selectedStoreId).flatMap {
                            operatingHoursVM.estimatedLeadTimeMinutes(for: $0)
                        }
                        let hasLeadQuote = Int64(selectedStoreId).map {
                            operatingHoursVM.hasLeadTimeQuote(for: $0)
                        } ?? false
                        let asapDetailText: String = {
                            if isASAPOpen {
                                if let selectedLeadMinutes {
                                    return "Ready in ~\(selectedLeadMinutes) min · \(todayOperatingHours.formattedHoursText)"
                                }
                                if hasLeadQuote {
                                    return "ASAP quote unavailable · \(todayOperatingHours.formattedHoursText)"
                                }
                                return "Ready in ~15 min · \(todayOperatingHours.formattedHoursText)"
                            }
                            if hasLoadedHoursForToday && todayOperatingHours.isClosed {
                                return "Closed today."
                            }
                            return "Outside ASAP ordering hours."
                        }()

                        HStack(spacing: 8) {
                            Text("ASAP")
                                .font(.barlowBold(size: 15.5))
                                .foregroundColor(Color("app_black"))
                            
                            Text(isASAPOpen ? "Open" : "Unavailable")
                                .font(.barlowSemiBold(size: 11.5))
                                .foregroundColor(isASAPOpen ? Color("kale_green") : Color(red: 0x9E / 255.0, green: 0x66 / 255.0, blue: 0x22 / 255.0))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(isASAPOpen ? Color("kale_green").opacity(0.12) : Color(red: 0xFE / 255.0, green: 0xF3 / 255.0, blue: 0xDB / 255.0))
                                )
                        }
                        
                        Text(asapDetailText)
                        .font(.barlowRegular(size: 12.5))
                        .foregroundColor(Color("text_gary"))
                    }
                    
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isASAPSelected ? Color(red: 0xFD / 255.0, green: 0xF6 / 255.0, blue: 0xF6 / 255.0) : Color(red: 0xFD / 255.0, green: 0xFA / 255.0, blue: 0xF7 / 255.0))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(isASAPSelected ? Color("Button_red") : Color(red: 0xEA / 255.0, green: 0xE6 / 255.0, blue: 0xDE / 255.0), lineWidth: isASAPSelected ? 1.6 : 1)
                )
            }
            .buttonStyle(PlainButtonStyle())
            
            // 2. Schedule for later Option Card
            let isScheduleSelected = selectedWhenOption == 1
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    selectedWhenOption = 1
                }
            }) {
                HStack(alignment: .top, spacing: 14) {
                    // Radio Circle
                    ZStack {
                        Circle()
                            .stroke(isScheduleSelected ? Color("Button_red") : Color.gray.opacity(0.35), lineWidth: 1.6)
                            .frame(width: 20, height: 20)
                        
                        if isScheduleSelected {
                            Circle()
                                .fill(Color("Button_red"))
                                .frame(width: 10, height: 10)
                        }
                    }
                    .padding(.top, 2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Schedule for later")
                            .font(.barlowBold(size: 15.5))
                            .foregroundColor(Color("app_black"))
                        
                        Text("Choose a pickup time")
                            .font(.barlowRegular(size: 12.5))
                            .foregroundColor(Color("text_gary"))
                    }
                    
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isScheduleSelected ? Color(red: 0xFD / 255.0, green: 0xF6 / 255.0, blue: 0xF6 / 255.0) : Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(isScheduleSelected ? Color("Button_red") : Color(red: 0xEA / 255.0, green: 0xE6 / 255.0, blue: 0xDE / 255.0), lineWidth: isScheduleSelected ? 1.6 : 1)
                )
            }
            .buttonStyle(PlainButtonStyle())
            
            // 3. Dropdowns & Timezone Note (shown when Schedule for later is selected)
            if selectedWhenOption == 1 {
                // Day Dropdown
                VStack(alignment: .leading, spacing: 8) {
                    Text("Day")
                        .font(.barlowBold(size: 14.5))
                        .foregroundColor(Color("app_black"))
                    
                    Menu {
                        ForEach(availableDays, id: \.self) { day in
                            Button(action: {
                                selectedDay = day
                            }) {
                                HStack {
                                    Text(day)
                                    if selectedDay == day {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(selectedDay)
                                .font(.barlowMedium(size: 14.5))
                                .foregroundColor(Color("app_black"))
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color("app_black"))
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.gray.opacity(0.35), lineWidth: 1)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // Select pickup time Dropdown
                VStack(alignment: .leading, spacing: 8) {
                    Text("Select pickup time")
                        .font(.barlowBold(size: 14.5))
                        .foregroundColor(Color("app_black"))
                    
                    Menu {
                        ForEach(effectivePickupTimes, id: \.self) { time in
                            Button(action: {
                                selectedPickupTime = time
                            }) {
                                HStack {
                                    Text(time)
                                    if selectedPickupTime == time {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(selectedPickupTime)
                                .font(.barlowMedium(size: 14.5))
                                .foregroundColor(Color("app_black"))
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color("app_black"))
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.gray.opacity(0.35), lineWidth: 1)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
            }
            
            // Store Time & Operating Hours Section (always visible in WHEN section)
            storeTimeSection(storeTZ: activeStoreTimeZone)
        }
        .id("when_section")
    }
    
    private func storeTimeSection(storeTZ: TimeZone) -> some View {
        let liveStoreTime = AppTimeManager.shared.currentFormattedTime(for: storeTZ)
        
        return VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "clock")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(Color("Button_red"))
                    
                    Text("STORE TIME")
                        .font(.oswaldMedium(size: 13))
                        .tracking(0.6)
                        .foregroundColor(Color("app_black"))
                    
                    Spacer()
                    
                    Text(liveStoreTime)
                        .font(.barlowBold(size: 12.5))
                        .foregroundColor(Color("app_black"))
                }
                
                let isSelectedStoreLoading = operatingHoursVM.isLoading
                    || (Int64(selectedStoreId).map { operatingHoursVM.loadingRestaurantIds.contains($0) } ?? false)
                if isSelectedStoreLoading && !hasLoadedHoursForSelectedDay {
                    HStack(spacing: 8) {
                        ProgressView()
                            .scaleEffect(0.85)
                        Text("Loading operating hours...")
                            .font(.barlowRegular(size: 12.5))
                            .foregroundColor(Color("text_gary"))
                    }
                } else if hasLoadedHoursForSelectedDay {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(activeOperatingHours.calendarLabel) (\(effectiveScheduleDayTitle)):")
                            .font(.barlowSemiBold(size: 12.5))
                            .foregroundColor(Color("app_black"))
                        
                        Text(activeOperatingHours.formattedHoursText)
                            .font(.barlowBold(size: 12.5))
                            .foregroundColor(activeOperatingHours.isClosed ? Color("Button_red") : Color("kale_green"))
                    }
                } else if let errorMsg = operatingHoursVM.errorMessage, !errorMsg.isEmpty {
                    Text(errorMsg)
                        .font(.barlowRegular(size: 12.5))
                        .foregroundColor(Color("Button_red"))
                } else {
                    Text("Select a store to view operating hours.")
                        .font(.barlowRegular(size: 12.5))
                        .foregroundColor(Color("text_gary"))
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0xFD / 255.0, green: 0xFA / 255.0, blue: 0xF7 / 255.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color(red: 0xEA / 255.0, green: 0xE6 / 255.0, blue: 0xDE / 255.0), lineWidth: 1)
            )
            
            Text("Times shown in store time (\(storeTZ.identifier)). Only times this store can fulfil are listed — they follow its hours, prep time and ordering cutoff.")
                .font(.barlowRegular(size: 12.5))
                .foregroundColor(Color("text_gary"))
                .lineSpacing(3)
                .padding(.top, 2)
        }
    }
    
    // MARK: - Bottom Action Bar
    
    private var bottomActionBar: some View {
        VStack(spacing: 0) {
            Divider()
                .background(Color.gray.opacity(0.2))
            
            Button(action: {
                let chosenStoreItem = stores.first(where: { $0.id == selectedStoreId })
                let chosenStoreId = chosenStoreItem?.id ?? selectedStoreId
                let chosenStore = chosenStoreItem?.displayName ?? currentStoreName
                let chosenPickup = pickupOptions.first(where: { $0.id == selectedPickupOptionId })?.title ?? currentPickupOption
                let chosenAddress = deliveryStreetAddress.isEmpty ? "Add a delivery address" : deliveryStreetAddress
                
                let chosenWhen: String
                if selectedWhenOption == 1 {
                    chosenWhen = "\(selectedDay) · \(selectedPickupTime)"
                } else if let leadMinutes = Int64(chosenStoreId).flatMap({ operatingHoursVM.estimatedLeadTimeMinutes(for: $0) }) {
                    chosenWhen = "ASAP · ~\(leadMinutes) min"
                } else {
                    chosenWhen = selectedOrderType == 0 ? "ASAP · ~15 min" : "ASAP unavailable"
                }
                
                onDoneWithStore?(selectedOrderType, chosenStoreId, chosenStore, chosenPickup, chosenAddress, chosenWhen)
                onDone?(selectedOrderType, chosenStore, chosenPickup, chosenAddress, chosenWhen)
                dismiss()
            }) {
                Text("CONTINUE TO MENU")
                    .font(.oswaldBold(size: 16))
                    .tracking(1.0)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        Capsule()
                            .fill(Color("Button_red"))
                            .shadow(color: Color("Button_red").opacity(0.35), radius: 6, x: 0, y: 3)
                    )
            }
            .buttonStyle(PlainButtonStyle())
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .background(
            Color.white
                .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: -2)
        )
    }
    // MARK: - New Address Sheet
    
    private var newAddressSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 18) {
                Text("ENTER DELIVERY ADDRESS")
                    .font(.oswaldBold(size: 16))
                    .tracking(0.6)
                    .foregroundColor(Color("app_black"))
                    .padding(.top, 12)
                
                VStack(alignment: .leading, spacing: 6) {
                    Text("Street Address")
                        .font(.barlowSemiBold(size: 13))
                        .foregroundColor(Color("app_black"))
                    
                    TextField("123 Main St, Apt 4B, City, State ZIP", text: $tempNewAddress)
                        .font(.barlowRegular(size: 14.5))
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.gray.opacity(0.35), lineWidth: 1)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white))
                        )
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    Text("Delivery Instructions (Optional)")
                        .font(.barlowSemiBold(size: 13))
                        .foregroundColor(Color("app_black"))
                    
                    TextField("Buzz 4B. Leave at front door.", text: $tempNewInstructions)
                        .font(.barlowRegular(size: 14.5))
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.gray.opacity(0.35), lineWidth: 1)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white))
                        )
                }
                
                Spacer()
                
                Button(action: {
                    let trimmed = tempNewAddress.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    deliveryStreetAddress = trimmed
                    deliveryInstructions = tempNewInstructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Leave at door" : tempNewInstructions
                    AddressManager.shared.addAddress(name: "Home", address: trimmed, deliveryInstructions: deliveryInstructions)
                    showNewAddressSheet = false
                }) {
                    Text("SAVE ADDRESS")
                        .font(.oswaldBold(size: 15))
                        .tracking(0.8)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(
                            Capsule()
                                .fill(tempNewAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray.opacity(0.4) : Color("Button_red"))
                        )
                }
                .disabled(tempNewAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(PlainButtonStyle())
                .padding(.bottom, 16)
            }
            .padding(.horizontal, 20)
            .navigationBarTitle("New Address", displayMode: .inline)
            .navigationBarItems(trailing: Button("Cancel") {
                showNewAddressSheet = false
            })
        }
    }
    
    // MARK: - Manage Addresses Sheet
    
    private var manageAddressesSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                if AddressManager.shared.addresses.isEmpty {
                    VStack(spacing: 12) {
                        Spacer()
                        Image(systemName: "mappin.slash")
                            .font(.system(size: 36))
                            .foregroundColor(Color("text_gary"))
                        Text("No saved addresses yet.")
                            .font(.barlowMedium(size: 15))
                            .foregroundColor(Color("text_gary"))
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 12) {
                            ForEach(AddressManager.shared.addresses) { item in
                                let isSelected = (deliveryStreetAddress == item.address) || (deliveryStreetAddress.isEmpty && item.isSelected)
                                
                                Button(action: {
                                    deliveryStreetAddress = item.address
                                    if let inst = item.deliveryInstructions, !inst.isEmpty {
                                        deliveryInstructions = inst
                                    }
                                    AddressManager.shared.selectAddress(id: item.id)
                                    showManageAddressesSheet = false
                                }) {
                                    HStack(alignment: .top, spacing: 12) {
                                        ZStack {
                                            Circle()
                                                .stroke(isSelected ? Color("Button_red") : Color.gray.opacity(0.4), lineWidth: 1.6)
                                                .frame(width: 18, height: 18)
                                            if isSelected {
                                                Circle()
                                                    .fill(Color("Button_red"))
                                                    .frame(width: 10, height: 10)
                                            }
                                        }
                                        .padding(.top, 2)
                                        
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(item.name)
                                                .font(.barlowBold(size: 14.5))
                                                .foregroundColor(Color("app_black"))
                                            Text(item.address)
                                                .font(.barlowRegular(size: 13))
                                                .foregroundColor(Color("text_gary"))
                                            if let inst = item.deliveryInstructions, !inst.isEmpty {
                                                Text(inst)
                                                    .font(.barlowRegular(size: 12))
                                                    .foregroundColor(Color("text_gary"))
                                            }
                                        }
                                        
                                        Spacer()
                                    }
                                    .padding(14)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(isSelected ? Color(red: 0xFD / 255.0, green: 0xF6 / 255.0, blue: 0xF6 / 255.0) : Color.white)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(isSelected ? Color("Button_red") : Color.gray.opacity(0.25), lineWidth: isSelected ? 1.5 : 1)
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding(.top, 12)
                    }
                }
                
                Button(action: {
                    showManageAddressesSheet = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        tempNewAddress = ""
                        tempNewInstructions = ""
                        showNewAddressSheet = true
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                        Text("ADD NEW ADDRESS")
                            .font(.oswaldBold(size: 14))
                            .tracking(0.8)
                    }
                    .foregroundColor(Color("app_black"))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        Capsule()
                            .stroke(Color.gray.opacity(0.35), lineWidth: 1)
                            .background(Capsule().fill(Color.white))
                    )
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.bottom, 16)
            }
            .padding(.horizontal, 20)
            .navigationBarTitle("Manage Addresses", displayMode: .inline)
            .navigationBarItems(trailing: Button("Done") {
                showManageAddressesSheet = false
            })
        }
    }
}

// MARK: - Store Location View Alias
typealias StoreLocationView = OrderSetupView

