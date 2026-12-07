//
//  CheckoutView.swift
//  MOD
//
//  Created by Rajpal singh on 17/11/26.
//

import SwiftUI

// MARK: - Pickup Option Enum

enum CheckoutPickupOption: String, CaseIterable, Identifiable {
    case inStore = "In-store pickup"
    case curbside = "Curbside pickup"
    case driveThru = "Drive-thru"
    
    var id: String { rawValue }
    
    var subtitle: String {
        switch self {
        case .inStore:
            return "Head to the pickup bay inside"
        case .curbside:
            return "We'll bring it to your car"
        case .driveThru:
            return "Pick up at the window"
        }
    }
    
    var systemIcon: String {
        switch self {
        case .inStore:
            return "building.2.crop.circle"
        case .curbside:
            return "car.fill"
        case .driveThru:
            return "clock.arrow.circlepath"
        }
    }
}

// MARK: - Payment Method Enum

enum CheckoutPaymentMethod: String, CaseIterable, Identifiable {
    case card = "Card"
    case applePay = "Apple Pay"
    case googlePay = "Google Pay"
    case modWallet = "MOD Wallet"
    
    var id: String { rawValue }
    
    func subtitle(walletBalance: Double = 25.0) -> String {
        switch self {
        case .card:
            return "Visa •••• 4242 (sample)"
        case .applePay:
            return "Simulated sheet"
        case .googlePay:
            return "Simulated sheet"
        case .modWallet:
            return String(format: "Pay in full · $%.2f funds", walletBalance)
        }
    }
    
    var subtitle: String {
        subtitle(walletBalance: 25.0)
    }
    
    var systemIcon: String {
        switch self {
        case .card:
            return "creditcard"
        case .applePay, .googlePay:
            return "phone.radiowaves.left.and.right"
        case .modWallet:
            return "wallet.pass"
        }
    }
}

// MARK: - Tip Option Enum

enum CheckoutTipSelection: Hashable {
    case noTip
    case percent(Int)
    case custom(Double)
    
    var label: String {
        switch self {
        case .noTip: return "No tip"
        case .percent(let p): return "\(p)%"
        case .custom(let val): return String(format: "$%.2f", val)
        }
    }
}

// MARK: - CheckoutView

struct CheckoutView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var cartManager = CartManager.shared
    @ObservedObject private var cartViewModel = CartViewModel.shared
    @ObservedObject private var checkoutViewModel = CheckoutViewModel.shared
    @ObservedObject private var homeViewModel = HomeViewModel.shared
    @ObservedObject private var operatingHoursVM = RestaurantOperatingHoursViewModel.shared
    @ObservedObject private var accountManager = AccountSheetManager.shared
    @ObservedObject private var walletManager = WalletManager.shared
    
    // Callbacks
    var onBack: (() -> Void)? = nil
    var onOrderPlaced: (() -> Void)? = nil
    
    // Group Checkout Options
    var customNavTitle: String? = nil
    var customHeaderTitle: String? = nil
    var groupOrder: GroupOrderItem? = nil
    var initialStoreName: String? = nil
    
    // MARK: - Form States
    
    // Contact
    @State private var fullName: String = ""
    @State private var email: String = ""
    @State private var phone: String = ""
    
    // Pickup & Order Time
    @State private var storeName: String = "Capitol Hill · 1302 19th Ave"
    @State private var storeCityZip: String = "Seattle, WA 98122"
    @State private var selectedPickup: CheckoutPickupOption = .inStore
    @State private var showStoreSetupSheet: Bool = false
    @State private var selectedWhenOption: Int = 0 // 0: ASAP, 1: Schedule for later
    @State private var selectedDay: String = "Today"
    @State private var selectedScheduleTime: String = "11:30 AM"
    @State private var showTimeUpdateErrorAlert: Bool = false
    @State private var timeUpdateErrorMessage: String = ""
    
    // Allergies & Kitchen Note
    let allergenOptions: [String] = [
        "None", "Milk", "Eggs", "Wheat",
        "Soy", "Peanuts", "Treenuts", "Sesame",
        "Fish", "Shellfish"
    ]
    @State private var selectedAllergens: Set<String> = []
    @State private var kitchenNote: String = ""
    
    // Tip
    @State private var selectedTip: CheckoutTipSelection = .percent(18)
    @State private var customTipAmount: Double = 0.0
    @State private var showCustomTipInput: Bool = false
    @State private var customTipString: String = ""
    
    // MOD Rewards Opt-Out Checkboxes
    @State private var optOutFreePizza: Bool = false
    @State private var optOutFullPrice: Bool = false
    @State private var optOutSecretDeals: Bool = false
    
    // Payment
    @State private var selectedPayment: CheckoutPaymentMethod = .card
    @State private var useServiceCredit: Bool = false
    @State private var useGiftWalletFunds: Bool = false
    
    private var availablePaymentMethods: [CheckoutPaymentMethod] {
        if accountManager.isGuestUser {
            return [.card, .applePay, .googlePay]
        } else {
            return [.card, .applePay, .googlePay, .modWallet]
        }
    }
    
    // Promo Code
    @State private var showPromoSection: Bool = false
    @State private var promoCodeInput: String = ""
    @State private var appliedDiscount: Double = 0.0
    @State private var promoSuccessMessage: String? = nil
    
    // Order Placement & Feedback
    @State private var isPlacingOrder: Bool = false
    @State private var showSuccessModal: Bool = false
    @State private var showTrackingView: Bool = false
    @State private var placedOrderId: String = "MOD-628250"
    @State private var capturedCartItems: [CartItem] = []
    
    // MARK: - Computed Pricing
    
    private var subtotal: Double {
        if let group = groupOrder, group.totalFoodSubtotal > 0 {
            return group.totalFoodSubtotal
        }
        if let basketSubtotal = cartViewModel.createdBasket?.subtotal {
            return basketSubtotal
        }
        return cartManager.totalPrice > 0 ? cartManager.totalPrice : 11.99
    }
    
    private var estimatedTax: Double {
        if let basketTax = cartViewModel.createdBasket?.salestax {
            return basketTax
        }
        return subtotal * 0.0875
    }
    
    private var calculatedTip: Double {
        switch selectedTip {
        case .noTip:
            return 0.0
        case .percent(let p):
            return subtotal * (Double(p) / 100.0)
        case .custom(let val):
            return max(0.0, val)
        }
    }
    
    private var appliedServiceCredit: Double {
        if !accountManager.isGuestUser && useServiceCredit {
            return min(walletManager.serviceCredit, max(0.0, subtotal - appliedDiscount))
        }
        return 0.0
    }
    
    private var appliedGiftFunds: Double {
        if !accountManager.isGuestUser && useGiftWalletFunds {
            let remaining = max(0.0, subtotal - appliedDiscount - appliedServiceCredit)
            return min(walletManager.giftWalletFunds, remaining)
        }
        return 0.0
    }
    
    private var totalAmount: Double {
        let base = max(0.0, subtotal - appliedDiscount - appliedServiceCredit - appliedGiftFunds)
        return max(0.0, base + estimatedTax + calculatedTip)
    }
    
    private var rewardsEarnedPoints: Int {
        max(10, Int(subtotal * 10))
    }

    // MARK: - Order Time Helpers

    private var activeBasket: CreateBasketResponse? {
        cartViewModel.createdBasket
    }

    private var activeVendorId: Int64? {
        if let basketVendor = activeBasket?.vendorid, basketVendor > 0 {
            return basketVendor
        }
        if let selectedId = homeViewModel.selectedRestaurantId, selectedId > 0 {
            return Int64(selectedId)
        }
        if let nearestId = homeViewModel.nearestRestaurant?.id, nearestId > 0 {
            return Int64(nearestId)
        }
        return nil
    }

    private var activeRestaurant: Restaurant? {
        if let vendorId = activeVendorId,
           let matched = homeViewModel.nearbyResturants.first(where: { Int64($0.id ?? 0) == vendorId }) {
            return matched
        }
        return homeViewModel.selectedRestaurant
    }

    private var isDeliveryOrder: Bool {
        if let mode = activeBasket?.deliverymode?.lowercased() {
            return mode == "delivery" || mode == "dispatch"
        }
        return homeViewModel.selectedOrderType == 1
    }

    private var activeOrderTypeInt: Int {
        isDeliveryOrder ? 1 : 0
    }

    private var resolvedStoreDisplayName: String {
        if let restaurant = activeRestaurant {
            let name = restaurant.storename ?? restaurant.name ?? ""
            if !name.isEmpty {
                let street = restaurant.streetaddress ?? ""
                return street.isEmpty ? restaurant.displayName : "\(name) · \(street)"
            }
        }
        return storeName
    }

    private var resolvedStoreCityZipText: String {
        if let restaurant = activeRestaurant {
            let city = restaurant.city ?? ""
            let state = restaurant.state ?? ""
            let zip = restaurant.zip ?? ""
            let cityState = [city, state].filter { !$0.isEmpty }.joined(separator: ", ")
            let combined = [cityState, zip].filter { !$0.isEmpty }.joined(separator: " ")
            if !combined.isEmpty {
                return combined
            }
        }
        return storeCityZip
    }

    private var activeStoreTimeZone: TimeZone {
        AppTimeManager.shared.resolveTimeZone(
            identifier: activeRestaurant?.timezone,
            storeName: activeRestaurant?.name ?? storeName
        )
    }

    private var activeStoreItem: OrderStoreItem? {
        let items = homeViewModel.orderStoreItems(userLocation: LSLocationManager.shared.location)
        if let vendorId = activeVendorId,
           let matched = items.first(where: { Int64($0.id) == vendorId }) {
            return matched
        }
        return items.first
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

    private var timeOperatingHoursFetchKey: String {
        "\(activeVendorId ?? 0)_\(selectedScheduleDateString)"
    }

    private var hasLoadedHoursForSelectedDay: Bool {
        guard let vendorId = activeVendorId else { return false }
        if operatingHoursVM.loadedRestaurantId == vendorId,
           operatingHoursVM.loadedFromDate == selectedScheduleDateString {
            return true
        }
        if let activeStoreItem,
           operatingHoursVM.processedHours(
               for: activeStoreItem,
               orderType: activeOrderTypeInt,
               on: selectedScheduleDate
           ) != nil {
            return true
        }
        return false
    }

    private var hasLoadedHoursForToday: Bool {
        guard let vendorId = activeVendorId else { return false }
        let todayStr = AppTimeManager.shared.apiDateString(for: Date(), in: activeStoreTimeZone)
        if operatingHoursVM.loadedRestaurantId == vendorId,
           operatingHoursVM.loadedFromDate == todayStr {
            return true
        }
        if let activeStoreItem,
           operatingHoursVM.processedHours(
               for: activeStoreItem,
               orderType: activeOrderTypeInt,
               on: Date()
           ) != nil {
            return true
        }
        return false
    }

    private var activeOperatingHours: ProcessedOperatingHours {
        if let activeStoreItem,
           let cached = operatingHoursVM.processedHours(
               for: activeStoreItem,
               orderType: activeOrderTypeInt,
               on: selectedScheduleDate
           ) {
            return cached
        }
        return operatingHoursVM.processedHoursForOrderType(
            activeOrderTypeInt,
            on: selectedScheduleDate,
            in: activeStoreTimeZone
        )
    }

    private var todayOperatingHours: ProcessedOperatingHours {
        if let activeStoreItem,
           let cached = operatingHoursVM.processedHours(
               for: activeStoreItem,
               orderType: activeOrderTypeInt,
               on: Date()
           ) {
            return cached
        }
        return operatingHoursVM.processedHoursForOrderType(
            activeOrderTypeInt,
            on: Date(),
            in: activeStoreTimeZone
        )
    }

    private var availableDays: [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = activeStoreTimeZone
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
                formatter.timeZone = activeStoreTimeZone
                formatter.locale = Locale(identifier: "en_US")
                formatter.dateFormat = "EEE M/d"
                days.append(formatter.string(from: date))
            }
        }
        return days
    }

    private let fallbackScheduleTimes: [String] = [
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

    private var effectiveScheduleTimes: [String] {
        if hasLoadedHoursForSelectedDay {
            let apiSlots = activeOperatingHours.timeSlotStrings(intervalMinutes: 15)
            if !apiSlots.isEmpty {
                return apiSlots
            }
        }
        return fallbackScheduleTimes
    }

    private var resolvedWhenSummaryText: String {
        if let activeBasket {
            return CartViewModel.orderSetupWhenText(for: activeBasket, storeTimeZone: activeStoreTimeZone)
        }
        if selectedWhenOption == 1 {
            return "\(selectedDay) · \(selectedScheduleTime)"
        }
        return "ASAP · ~15 min"
    }

    private func resolvedActiveBasketId() -> String? {
        if let id = activeBasket?.id?.trimmingCharacters(in: .whitespacesAndNewlines),
           !id.isEmpty {
            return id
        }
        if let record = SavedBasketStore.shared.loadRecord(),
           let validId = SavedBasketStore.shared.validBasketId(for: record.vendorId) {
            return validId
        }
        return nil
    }
    
    // MARK: - Body
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                Color("app_background")
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // 1. Navigation Bar
                    customNavigationBar
                        .frame(width: geometry.size.width)
                    
                    // 2. Scrollable Checkout Content
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 20) {
                            // Big Screen Title: CHECKOUT / GROUP CHECKOUT
                            Text(customHeaderTitle ?? "CHECKOUT")
                                .font(.oswaldBold(size: customHeaderTitle != nil ? 22 : 28))
                                .tracking(0.6)
                                .foregroundColor(Color("app_black"))
                                .padding(.horizontal, 16)
                                .padding(.top, 4)
                            
                            // 1. CONTACT Card
                            contactCard
                                .padding(.horizontal, 16)
                            
                            // 2. PICKUP Card
                            pickupCard
                                .padding(.horizontal, 16)
                            
                            // 2b. DELIVERY / PICKUP TIME Card
                            orderTimeCard
                                .padding(.horizontal, 16)
                            
                            // 3. ALLERGIES & KITCHEN NOTE Card
                            allergiesCard
                                .padding(.horizontal, 16)
                            
                            // 4. TIP THE TEAM Card
                            tipCard
                                .padding(.horizontal, 16)
                            
                            // 5. MOD REWARDS Card
                            rewardsCard
                                .padding(.horizontal, 16)
                            
                            // 6. PAYMENT Card
                            paymentCard
                                .padding(.horizontal, 16)
                            
                            // 7. ORDER SUMMARY Card
                            orderSummaryCard
                                .padding(.horizontal, 16)
                            
                            // Bottom Spacer
                            Spacer()
                                .frame(height: 60)
                        }
                        .frame(width: geometry.size.width, alignment: .leading)
                    }
                    .frame(width: geometry.size.width)
                    .clipped()
                }
                
                // Success Confirmation Overlay
                if showSuccessModal {
                    successOverlay
                        .transition(.opacity)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .sheet(isPresented: $showStoreSetupSheet) {
            let activeVendorIdString = cartViewModel.createdBasket?.vendorid.map(String.init)
                ?? homeViewModel.selectedRestaurantId.map(String.init)
            OrderSetupView(
                currentStoreId: activeVendorIdString,
                currentStoreName: resolvedStoreDisplayName,
                currentDeliveryAddress: "Seattle, WA 98122",
                storesList: homeViewModel.orderStoreItems(userLocation: LSLocationManager.shared.location),
                isLoadingStores: homeViewModel.isLoading,
                onDoneWithStore: { newOrderType, newStoreId, newStoreName, _, newAddress, _ in
                    storeName = newStoreName
                    storeCityZip = newAddress
                    showStoreSetupSheet = false
                    Task {
                        await homeViewModel.selectStore(
                            idString: newStoreId,
                            storeName: newStoreName,
                            orderType: newOrderType
                        )
                        syncTimeSelectionFromBasket()
                        if let basketId = resolvedActiveBasketId() {
                            await checkoutViewModel.fetchBillingSchemes(basketId: basketId, forceRefresh: true)
                        }
                    }
                }
            )
        }
        .fullScreenCover(isPresented: $showTrackingView) {
            OrderTrackingView(
                orderId: placedOrderId,
                storeName: "Capitol Hill",
                storeAddress: "1302 Pine St, Seattle, WA 98101",
                fulfillmentText: selectedPickup.rawValue,
                scheduledTimeText: "Tue, Nov 17, 9:15\nPM PST",
                preparationTimeText: "Tue, Nov 17, 9:00 PM PST",
                customerName: fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Logan" : fullName,
                customerPhone: phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "7580880463" : phone,
                customerEmail: email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "risabhputta213@gmail.com" : email,
                allergensText: selectedAllergens.isEmpty ? "Peanuts" : selectedAllergens.joined(separator: ", "),
                items: capturedCartItems.isEmpty ? [
                    TrackOrderItem(title: "Build Your Pizza", quantity: 1, price: 11.99)
                ] : capturedCartItems.map {
                    TrackOrderItem(title: $0.title, quantity: $0.quantity, price: $0.price)
                },
                subtotal: subtotal,
                tax: estimatedTax,
                tip: calculatedTip > 0 ? calculatedTip : 2.40,
                total: totalAmount,
                earnedPoints: rewardsEarnedPoints,
                onBack: {
                    showTrackingView = false
                    if let onOrderPlaced = onOrderPlaced {
                        onOrderPlaced()
                    } else {
                        dismiss()
                    }
                }
            )
        }
        .onAppear {
            accountManager.refreshGuestStatus()
            if accountManager.isGuestUser && selectedPayment == .modWallet {
                selectedPayment = .card
            }
            if let initial = initialStoreName, !initial.isEmpty {
                storeName = initial
            }
            syncTimeSelectionFromBasket()
        }
        .task(id: timeOperatingHoursFetchKey) {
            await loadOperatingHoursForActiveStore()
        }
        .task(id: resolvedActiveBasketId() ?? "") {
            if let basketId = resolvedActiveBasketId() {
                await checkoutViewModel.fetchBillingSchemes(basketId: basketId)
            }
        }
        .alert("Unable to Update Time", isPresented: $showTimeUpdateErrorAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(timeUpdateErrorMessage)
        }
    }
    
    // MARK: - Navigation Bar
    
    private var customNavigationBar: some View {
        HStack(alignment: .center) {
            // Left: Red < Back Button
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
            
            // Center: Screen Title
            Text(customNavTitle ?? "Checkout")
                .font(.oswaldMedium(size: customNavTitle != nil ? 16 : 18))
                .foregroundColor(Color("app_black"))
                .lineLimit(1)
            
            Spacer()
            
            // Right: Profile/Star & Cart Icons
            HStack(spacing: 16) {
                TopProfileOrStarButton(iconSize: 18)
                
                TopCartButton(action: {})
            }
            .frame(width: 70, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(Color("app_background"))
    }
    
    // MARK: - 1. CONTACT Card
    
    private var contactCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header Row
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color("Button_red"))
                
                Text("CONTACT")
                    .font(.oswaldMedium(size: 16))
                    .tracking(0.8)
                    .foregroundColor(Color("app_black"))
            }
            
            // Description
            Text("Ordering as a guest. We'll remember these details on this device for next time.")
                .font(.barlowRegular(size: 13))
                .foregroundColor(Color("text_gary"))
                .lineSpacing(2)
            
            // Input Fields
            VStack(alignment: .leading, spacing: 12) {
                // Full name
                VStack(alignment: .leading, spacing: 5) {
                    Text("Full name")
                        .font(.barlowSemiBold(size: 13.5))
                        .foregroundColor(Color("app_black"))
                    
                    TextField("", text: $fullName)
                        .font(.barlowRegular(size: 14))
                        .foregroundColor(Color("app_black"))
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
                        )
                }
                
                // Email
                VStack(alignment: .leading, spacing: 5) {
                    Text("Email")
                        .font(.barlowSemiBold(size: 13.5))
                        .foregroundColor(Color("app_black"))
                    
                    TextField("", text: $email)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .font(.barlowRegular(size: 14))
                        .foregroundColor(Color("app_black"))
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
                        )
                }
                
                // Phone (10-11 digits)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Phone (10-11 digits)")
                        .font(.barlowSemiBold(size: 13.5))
                        .foregroundColor(Color("app_black"))
                    
                    TextField("", text: $phone)
                        .keyboardType(.phonePad)
                        .font(.barlowRegular(size: 14))
                        .foregroundColor(Color("app_black"))
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
                        )
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        )
    }
    
    // MARK: - 2. PICKUP Card
    
    private var pickupCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header Row
            HStack(spacing: 8) {
                Image(systemName: "bag")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color("Button_red"))
                
                Text("PICKUP")
                    .font(.oswaldMedium(size: 16))
                    .tracking(0.8)
                    .foregroundColor(Color("app_black"))
            }
            
            // Store Location Details Box
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(resolvedStoreDisplayName)
                        .font(.barlowBold(size: 14))
                        .foregroundColor(Color("app_black"))
                    
                    Text(resolvedStoreCityZipText)
                        .font(.barlowRegular(size: 12.5))
                        .foregroundColor(Color("text_gary"))
                    
                    Text(resolvedWhenSummaryText)
                        .font(.barlowRegular(size: 11.5))
                        .foregroundColor(Color("text_gary"))
                        .padding(.top, 1)
                }
                
                Spacer()
                
                Button(action: {
                    showStoreSetupSheet = true
                }) {
                    Text("CHANGE")
                        .font(.barlowBold(size: 11))
                        .tracking(0.6)
                        .foregroundColor(Color("app_black"))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .stroke(Color(red: 0xD8 / 255.0, green: 0xD1 / 255.0, blue: 0xC6 / 255.0), lineWidth: 1.0)
                                .background(Capsule().fill(Color.white))
                        )
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(red: 0xFA / 255.0, green: 0xF7 / 255.0, blue: 0xF2 / 255.0))
            )
            
            // Pickup option label
            Text("Pickup option")
                .font(.barlowSemiBold(size: 13.5))
                .foregroundColor(Color("app_black"))
            
            // Pickup Option List
            VStack(spacing: 8) {
                ForEach(CheckoutPickupOption.allCases) { option in
                    let isSelected = selectedPickup == option
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            selectedPickup = option
                        }
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: option.systemIcon)
                                .font(.system(size: 18))
                                .foregroundColor(isSelected ? Color("Button_red") : Color("app_black"))
                                .frame(width: 28)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.rawValue)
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
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0) : Color.white)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? Color("Button_red") : Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: isSelected ? 1.6 : 1.2)
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            
            // Blue Pickup Instruction Info Banner
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle")
                    .font(.system(size: 15))
                    .foregroundColor(Color(red: 0x3E / 255.0, green: 0x86 / 255.0, blue: 0x9E / 255.0))
                    .padding(.top, 1)
                
                Text("Pickup instruction: For all the ordering sources, tell us your order name at counter.")
                    .font(.barlowRegular(size: 12.5))
                    .foregroundColor(Color(red: 0x24 / 255.0, green: 0x58 / 255.0, blue: 0x6E / 255.0))
                    .lineSpacing(2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0xEE / 255.0, green: 0xF6 / 255.0, blue: 0xFA / 255.0))
            )
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        )
    }

    // MARK: - 2b. DELIVERY / PICKUP TIME Card

    private var orderTimeCard: some View {
        let isASAPSelected = selectedWhenOption == 0
        let isScheduleSelected = selectedWhenOption == 1
        let isASAPOpen = hasLoadedHoursForToday && todayOperatingHours.isOpen(at: Date())
        let leadMinutes = activeVendorId.flatMap { operatingHoursVM.estimatedLeadTimeMinutes(for: $0) }
        let hasLeadQuote = activeVendorId.map { operatingHoursVM.hasLeadTimeQuote(for: $0) } ?? false

        let asapDetailText: String = {
            if isASAPOpen {
                if let leadMinutes {
                    return "Ready in ~\(leadMinutes) min · \(todayOperatingHours.formattedHoursText)"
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

        return VStack(alignment: .leading, spacing: 14) {
            // Header Row
            HStack(spacing: 8) {
                Image(systemName: "clock")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color("Button_red"))

                Text(isDeliveryOrder ? "DELIVERY TIME" : "PICKUP TIME")
                    .font(.oswaldMedium(size: 16))
                    .tracking(0.8)
                    .foregroundColor(Color("app_black"))

                Spacer()

                if cartViewModel.isUpdatingTimeWanted {
                    ProgressView()
                        .scaleEffect(0.8)
                        .tint(Color("Button_red"))
                }
            }

            Text("WHEN WOULD YOU LIKE YOUR ORDER?")
                .font(.oswaldBold(size: 15))
                .tracking(0.5)
                .foregroundColor(Color("app_black"))

            // 1. ASAP Option
            Button(action: {
                selectASAPMode()
            }) {
                HStack(alignment: .top, spacing: 14) {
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
                        .stroke(isASAPSelected ? Color("Button_red") : Color(red: 0xEA / 255.0, green: 0xE6 / 255.0, blue: 0xDE / 255.0), lineWidth: isASAPSelected ? 1.6 : 1.0)
                )
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(cartViewModel.isUpdatingTimeWanted)

            // 2. Schedule for later Option
            Button(action: {
                selectScheduleForLaterMode()
            }) {
                HStack(alignment: .top, spacing: 14) {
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

                        Text(isDeliveryOrder ? "Choose a delivery time" : "Choose a pickup time")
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
                        .stroke(isScheduleSelected ? Color("Button_red") : Color(red: 0xEA / 255.0, green: 0xE6 / 255.0, blue: 0xDE / 255.0), lineWidth: isScheduleSelected ? 1.6 : 1.0)
                )
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(cartViewModel.isUpdatingTimeWanted)

            // 3. Day & Time Dropdowns when Schedule for later is active
            if isScheduleSelected {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Day")
                            .font(.barlowBold(size: 14))
                            .foregroundColor(Color("app_black"))

                        Menu {
                            ForEach(availableDays, id: \.self) { day in
                                Button(action: {
                                    handleScheduleDayChange(day)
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
                            .frame(height: 46)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.gray.opacity(0.35), lineWidth: 1)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
                            )
                        }
                        .buttonStyle(PlainButtonStyle())
                        .disabled(cartViewModel.isUpdatingTimeWanted)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(isDeliveryOrder ? "Select delivery time" : "Select pickup time")
                            .font(.barlowBold(size: 14))
                            .foregroundColor(Color("app_black"))

                        Menu {
                            ForEach(effectiveScheduleTimes, id: \.self) { time in
                                Button(action: {
                                    selectedScheduleTime = time
                                    applyScheduledTime(day: selectedDay, time: time)
                                }) {
                                    HStack {
                                        Text(time)
                                        if selectedScheduleTime == time {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack {
                                Text(selectedScheduleTime)
                                    .font(.barlowMedium(size: 14.5))
                                    .foregroundColor(Color("app_black"))
                                Spacer()
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Color("app_black"))
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 46)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.gray.opacity(0.35), lineWidth: 1)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
                            )
                        }
                        .buttonStyle(PlainButtonStyle())
                        .disabled(cartViewModel.isUpdatingTimeWanted)
                    }

                    Text("Times shown in store time (\(activeStoreTimeZone.identifier)).")
                        .font(.barlowRegular(size: 12))
                        .foregroundColor(Color("text_gary"))
                }
                .padding(.top, 2)
            }

            if let resetNotice = cartViewModel.timeWantedResetNotice, !resetNotice.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: 14))
                        .foregroundColor(Color("Button_red"))
                        .padding(.top, 1)
                    Text(resetNotice)
                        .font(.barlowRegular(size: 12.5))
                        .foregroundColor(Color("app_black"))
                        .lineSpacing(2)
                    Spacer()
                    Button("Dismiss") {
                        cartViewModel.timeWantedResetNotice = nil
                    }
                    .font(.barlowBold(size: 12))
                    .foregroundColor(Color("Button_red"))
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0))
                )
            } else if isASAPSelected {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 14))
                        .foregroundColor(Color(red: 0xB2 / 255.0, green: 0x72 / 255.0, blue: 0x22 / 255.0))
                        .padding(.top, 1)

                    Text("Select \"Schedule for later\" to choose the next available time.")
                        .font(.barlowRegular(size: 12.5))
                        .foregroundColor(Color(red: 0x8F / 255.0, green: 0x5D / 255.0, blue: 0x1E / 255.0))
                        .lineSpacing(2)
                }
                .padding(.top, 2)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        )
    }

    private func syncTimeSelectionFromBasket() {
        guard let basket = activeBasket else {
            selectedWhenOption = 0
            return
        }

        if let rawTimeWanted = basket.timewanted?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawTimeWanted.isEmpty,
           let parsedDate = AppTimeManager.shared.parseCalendarDateTime(rawTimeWanted, in: activeStoreTimeZone) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = activeStoreTimeZone
            let now = Date()

            let dayTitle: String
            if calendar.isDate(parsedDate, inSameDayAs: now) {
                dayTitle = "Today"
            } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
                      calendar.isDate(parsedDate, inSameDayAs: tomorrow) {
                dayTitle = "Tomorrow"
            } else {
                let dayFormatter = DateFormatter()
                dayFormatter.calendar = calendar
                dayFormatter.timeZone = activeStoreTimeZone
                dayFormatter.locale = Locale(identifier: "en_US")
                dayFormatter.dateFormat = "EEE M/d"
                dayTitle = dayFormatter.string(from: parsedDate)
            }

            let timeFormatter = DateFormatter()
            timeFormatter.calendar = calendar
            timeFormatter.timeZone = activeStoreTimeZone
            timeFormatter.locale = Locale(identifier: "en_US")
            timeFormatter.dateFormat = "h:mm a"

            selectedWhenOption = 1
            selectedDay = dayTitle
            selectedScheduleTime = timeFormatter.string(from: parsedDate)
        } else {
            selectedWhenOption = 0
        }
    }

    private func loadOperatingHoursForActiveStore() async {
        guard let vendorId = activeVendorId, vendorId > 0 else { return }

        await operatingHoursVM.fetchOperatingHours(
            for: vendorId,
            date: Date(),
            timeZone: activeStoreTimeZone
        )

        if selectedScheduleDateString != AppTimeManager.shared.apiDateString(for: Date(), in: activeStoreTimeZone) {
            await operatingHoursVM.fetchOperatingHours(
                for: vendorId,
                date: selectedScheduleDate,
                timeZone: activeStoreTimeZone
            )
        }

        if let storeItem = activeStoreItem {
            await operatingHoursVM.fetchEstimatedLeadTimes(for: [storeItem])
        }

        if hasLoadedHoursForSelectedDay {
            let slots = activeOperatingHours.timeSlotStrings(intervalMinutes: 15)
            if !slots.isEmpty, !slots.contains(selectedScheduleTime) {
                selectedScheduleTime = slots[0]
            }
        }
    }

    private func selectASAPMode() {
        guard !cartViewModel.isUpdatingTimeWanted else { return }
        selectedWhenOption = 0

        guard let basketId = resolvedActiveBasketId() else { return }
        Task {
            await cartViewModel.setTimeModeToASAP(basketId: basketId)
            if let errorMsg = cartViewModel.timeWantedErrorMessage {
                syncTimeSelectionFromBasket()
                timeUpdateErrorMessage = errorMsg
                showTimeUpdateErrorAlert = true
            }
        }
    }

    private func selectScheduleForLaterMode() {
        guard !cartViewModel.isUpdatingTimeWanted else { return }
        selectedWhenOption = 1

        if !availableDays.contains(selectedDay), let firstDay = availableDays.first {
            selectedDay = firstDay
        }
        let slots = effectiveScheduleTimes
        if !slots.contains(selectedScheduleTime), let firstSlot = slots.first {
            selectedScheduleTime = firstSlot
        }

        applyScheduledTime(day: selectedDay, time: selectedScheduleTime)
    }

    private func handleScheduleDayChange(_ newDay: String) {
        selectedDay = newDay
        Task {
            if let vendorId = activeVendorId, vendorId > 0 {
                let targetDate = AppTimeManager.shared.dateForScheduleDayTitle(newDay, in: activeStoreTimeZone)
                await operatingHoursVM.fetchOperatingHours(
                    for: vendorId,
                    date: targetDate,
                    timeZone: activeStoreTimeZone
                )
            }
            let slots = effectiveScheduleTimes
            if !slots.contains(selectedScheduleTime), let firstSlot = slots.first {
                selectedScheduleTime = firstSlot
            }
            applyScheduledTime(day: newDay, time: selectedScheduleTime)
        }
    }

    private func applyScheduledTime(day: String, time: String) {
        guard let basketId = resolvedActiveBasketId() else { return }
        guard let request = CartViewModel.buildScheduledTimeWantedRequest(
            dayTitle: day,
            timeString: time,
            timeZone: activeStoreTimeZone
        ) else { return }

        Task {
            await cartViewModel.setTimeWanted(basketId: basketId, request: request)
            if let errorMsg = cartViewModel.timeWantedErrorMessage {
                syncTimeSelectionFromBasket()
                timeUpdateErrorMessage = errorMsg
                showTimeUpdateErrorAlert = true
            } else if cartViewModel.timeWantedResetNotice != nil {
                selectedWhenOption = 0
            }
        }
    }
    
    // MARK: - 3. ALLERGIES & KITCHEN NOTE Card
    
    private var allergiesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header Row
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color("Button_red"))
                
                Text("ALLERGIES & KITCHEN NOTE")
                    .font(.oswaldMedium(size: 16))
                    .tracking(0.8)
                    .foregroundColor(Color("app_black"))
            }
            
            // Subtitle 1: Allergens to flag
            HStack(spacing: 6) {
                Text("Allergens to flag")
                    .font(.barlowSemiBold(size: 13.5))
                    .foregroundColor(Color("app_black"))
                
                Text("optional")
                    .font(.barlowRegular(size: 12))
                    .foregroundColor(Color("text_gary"))
            }
            
            // Allergen Pills Flow (Rows 1, 2, 3 matching snapshot)
            VStack(alignment: .leading, spacing: 8) {
                // Row 1: None, Milk, Eggs, Wheat
                HStack(spacing: 6) {
                    ForEach(["None", "Milk", "Eggs", "Wheat"], id: \.self) { allergen in
                        allergenPill(allergen)
                    }
                }
                
                // Row 2: Soy, Peanuts, Treenuts, Sesame
                HStack(spacing: 6) {
                    ForEach(["Soy", "Peanuts", "Treenuts", "Sesame"], id: \.self) { allergen in
                        allergenPill(allergen)
                    }
                }
                
                // Row 3: Fish, Shellfish
                HStack(spacing: 6) {
                    ForEach(["Fish", "Shellfish"], id: \.self) { allergen in
                        allergenPill(allergen)
                    }
                }
            }
            
            // Subtitle 2: Kitchen note
            HStack(spacing: 6) {
                Text("Kitchen note")
                    .font(.barlowSemiBold(size: 13.5))
                    .foregroundColor(Color("app_black"))
                
                Text("optional")
                    .font(.barlowRegular(size: 12))
                    .foregroundColor(Color("text_gary"))
            }
            
            // Multiline Kitchen Note Input
            ZStack(alignment: .topLeading) {
                if kitchenNote.isEmpty {
                    Text("e.g. Please change gloves for my order")
                        .font(.barlowRegular(size: 13.5))
                        .foregroundColor(Color("text_gary").opacity(0.8))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                }
                
                TextEditor(text: $kitchenNote)
                    .font(.barlowRegular(size: 13.5))
                    .foregroundColor(Color("app_black"))
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(minHeight: 74)
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
            )
            
            // Orange Disclaimer Row
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 14))
                    .foregroundColor(Color(red: 0xC8 / 255.0, green: 0x6E / 255.0, blue: 0x24 / 255.0))
                    .padding(.top, 1)
                
                Text("Always notice here our team take care like our kitchens share equipment and ingredients. We can't guarantee an allergen free meal.")
                    .font(.barlowRegular(size: 12))
                    .foregroundColor(Color(red: 0x9B / 255.0, green: 0x58 / 255.0, blue: 0x1E / 255.0))
                    .lineSpacing(2)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        )
    }
    
    private func allergenPill(_ name: String) -> some View {
        let isSelected = selectedAllergens.contains(name)
        
        return Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                if name == "None" {
                    selectedAllergens.removeAll()
                    selectedAllergens.insert("None")
                } else {
                    selectedAllergens.remove("None")
                    if isSelected {
                        selectedAllergens.remove(name)
                    } else {
                        selectedAllergens.insert(name)
                    }
                }
            }
        }) {
            Text(name)
                .font(isSelected ? .barlowBold(size: 13) : .barlowMedium(size: 13))
                .foregroundColor(isSelected ? Color("Button_red") : Color("app_black"))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(isSelected ? Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0) : Color.white)
                )
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Color("Button_red") : Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: isSelected ? 1.4 : 1.0)
                )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - 4. TIP THE TEAM Card
    
    private var tipCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header Row
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color("Button_red"))
                
                Text("TIP THE TEAM")
                    .font(.oswaldMedium(size: 16))
                    .tracking(0.8)
                    .foregroundColor(Color("app_black"))
            }
            
            // Tip Segmented Container
            VStack(spacing: 6) {
                // Top Row: No tip | 15% | 18% | 20% | 25%
                HStack(spacing: 3) {
                    tipOptionButton(.noTip, title: "No tip")
                    tipOptionButton(.percent(15), title: "15%")
                    tipOptionButton(.percent(18), title: "18%")
                    tipOptionButton(.percent(20), title: "20%")
                    tipOptionButton(.percent(25), title: "25%")
                }
                
                // Bottom Row: Custom Button
                HStack {
                    tipCustomButton
                    Spacer()
                }
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(red: 0xF3 / 255.0, green: 0xEE / 255.0, blue: 0xE4 / 255.0))
            )
            
            // Custom Tip Input if active
            if showCustomTipInput {
                HStack(spacing: 8) {
                    Text("$")
                        .font(.barlowBold(size: 15))
                        .foregroundColor(Color("app_black"))
                    
                    TextField("0.00", text: $customTipString)
                        .keyboardType(.decimalPad)
                        .font(.barlowMedium(size: 14))
                        .foregroundColor(Color("app_black"))
                        .onChange(of: customTipString) { newValue in
                            if let val = Double(newValue.replacingOccurrences(of: "$", with: "")) {
                                customTipAmount = val
                                selectedTip = .custom(val)
                            }
                        }
                    
                    Spacer()
                }
                .padding(.horizontal, 12)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color("Button_red"), lineWidth: 1.2)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                )
            }
            
            // Caption
            Text("Percentages figure calculated on menu order subtotal, before tax and delivery fees.")
                .font(.barlowRegular(size: 12))
                .foregroundColor(Color("text_gary"))
                .lineSpacing(2)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        )
    }
    
    private func tipOptionButton(_ tip: CheckoutTipSelection, title: String) -> some View {
        let isSelected: Bool = {
            switch (selectedTip, tip) {
            case (.noTip, .noTip): return true
            case (.percent(let a), .percent(let b)): return a == b
            default: return false
            }
        }()
        
        return Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                selectedTip = tip
                showCustomTipInput = false
            }
        }) {
            Text(title)
                .font(isSelected ? .barlowBold(size: 13) : .barlowMedium(size: 13))
                .foregroundColor(Color("app_black"))
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.white : Color.clear)
                        .shadow(color: isSelected ? Color.black.opacity(0.08) : Color.clear, radius: 2, x: 0, y: 1)
                )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var tipCustomButton: some View {
        let isSelected: Bool = {
            if case .custom = selectedTip { return true }
            return showCustomTipInput
        }()
        
        return Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                showCustomTipInput.toggle()
                if showCustomTipInput {
                    selectedTip = .custom(customTipAmount)
                }
            }
        }) {
            Text("Custom")
                .font(isSelected ? .barlowBold(size: 13) : .barlowMedium(size: 13))
                .foregroundColor(Color("app_black"))
                .padding(.horizontal, 16)
                .frame(height: 34)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.white : Color.clear)
                        .shadow(color: isSelected ? Color.black.opacity(0.08) : Color.clear, radius: 2, x: 0, y: 1)
                )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - 5. MOD REWARDS Card
    
    private var rewardsCard: some View {
        ZStack(alignment: .leading) {
            VStack(alignment: .leading, spacing: 14) {
                // Header Row
                HStack(spacing: 8) {
                    Image(systemName: "star")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Color("Button_red"))
                    
                    Text("MOD REWARDS")
                        .font(.oswaldMedium(size: 16))
                        .tracking(0.8)
                        .foregroundColor(Color("app_black"))
                }
                
                // Description
                Text("You're in. This order earns you pts. 10 pts per $1, and a free pizza at 1,000 pts. Your contact details above become your rewards account.")
                    .font(.barlowRegular(size: 13.5))
                    .foregroundColor(Color("app_black"))
                    .lineSpacing(2)
                
                // 3 Opt-Out Checkboxes
                VStack(alignment: .leading, spacing: 10) {
                    checkboxRow(title: "No thanks, I'll pass on free pizza.", isChecked: $optOutFreePizza)
                    checkboxRow(title: "No thanks, I love paying full price.", isChecked: $optOutFullPrice)
                    checkboxRow(title: "No thanks, I'd rather miss the secret deals.", isChecked: $optOutSecretDeals)
                }
                .padding(.top, 2)
            }
            .padding(16)
            .padding(.leading, 6)
            
            // Red Accent Strip along the left border
            RoundedRectangle(cornerRadius: 3)
                .fill(Color("Button_red"))
                .frame(width: 4)
                .padding(.vertical, 8)
                .padding(.leading, 0)
        }
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
    
    private func checkboxRow(title: String, isChecked: Binding<Bool>) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
                isChecked.wrappedValue.toggle()
            }
        }) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 3.5)
                        .stroke(Color(red: 0xD8 / 255.0, green: 0xD1 / 255.0, blue: 0xC6 / 255.0), lineWidth: 1.4)
                        .frame(width: 18, height: 18)
                        .background(RoundedRectangle(cornerRadius: 3.5).fill(Color.white))
                    
                    if isChecked.wrappedValue {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Color("Button_red"))
                    }
                }
                
                Text(title)
                    .font(.barlowRegular(size: 13))
                    .foregroundColor(Color("app_black"))
                    .lineLimit(1)
                
                Spacer()
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - 6. PAYMENT Card

    private var selectedPaymentDisplayName: String {
        if resolvedActiveBasketId() != nil, let scheme = checkoutViewModel.selectedBillingScheme {
            if let accountId = checkoutViewModel.selectedBillingAccountId,
               let account = scheme.activeAccounts.first(where: { $0.accountid == accountId }) {
                return account.displayTitle
            }
            return scheme.displayName
        }
        return selectedPayment.rawValue
    }

    private var paymentCard: some View {
        let hasActiveBasket = resolvedActiveBasketId() != nil

        return VStack(alignment: .leading, spacing: 14) {
            // Header Row
            HStack(spacing: 8) {
                Image(systemName: "creditcard")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color("Button_red"))
                
                Text("PAYMENT")
                    .font(.oswaldMedium(size: 16))
                    .tracking(0.8)
                    .foregroundColor(Color("app_black"))
                
                if !hasActiveBasket || checkoutViewModel.billingSchemes.isEmpty {
                    // SIMULATED Tag
                    Text("SIMULATED")
                        .font(.barlowBold(size: 10))
                        .tracking(0.6)
                        .foregroundColor(Color("text_gary"))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule()
                                .fill(Color(red: 0xF3 / 255.0, green: 0xEE / 255.0, blue: 0xE4 / 255.0))
                        )
                }

                Spacer()

                if checkoutViewModel.isLoadingBillingSchemes {
                    ProgressView()
                        .scaleEffect(0.8)
                        .tint(Color("Button_red"))
                }
            }
            
            if !accountManager.isGuestUser {
                // Member Wallet / Service Credit Toggles Box (Snap 2)
                VStack(spacing: 0) {
                    // Row 1: Use service credit
                    HStack(alignment: .center, spacing: 14) {
                        Toggle("", isOn: $useServiceCredit)
                            .labelsHidden()
                            .tint(Color("Button_red"))
                            .scaleEffect(0.85)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Use service credit")
                                .font(.barlowBold(size: 14.5))
                                .foregroundColor(Color("app_black"))
                            
                            Text(String(format: "$%.2f available · applied first", walletManager.serviceCredit))
                                .font(.barlowRegular(size: 12.5))
                                .foregroundColor(Color("text_gary"))
                        }
                        
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    
                    Divider()
                        .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
                        .padding(.horizontal, 14)
                    
                    // Row 2: Use gift-wallet funds
                    HStack(alignment: .center, spacing: 14) {
                        Toggle("", isOn: $useGiftWalletFunds)
                            .labelsHidden()
                            .tint(Color("Button_red"))
                            .scaleEffect(0.85)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Use gift-wallet funds")
                                .font(.barlowBold(size: 14.5))
                                .foregroundColor(Color("app_black"))
                            
                            Text(String(format: "$%.2f available · pay the rest another way", walletManager.giftWalletFunds))
                                .font(.barlowRegular(size: 12.5))
                                .foregroundColor(Color("text_gary"))
                        }
                        
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(red: 0xF9 / 255.0, green: 0xF7 / 255.0, blue: 0xF2 / 255.0))
                )
            } else {
                // Description (Snap 1)
                Text("Guests can pay by card, Apple Pay or Google Pay. Points, wallet funds and service credit are for members.")
                    .font(.barlowRegular(size: 13.5))
                    .foregroundColor(Color("text_gary"))
                    .lineSpacing(2)
            }
            
            // Payment Option Cells: Live OLO Billing Schemes when basket exists
            if hasActiveBasket && checkoutViewModel.isLoadingBillingSchemes && checkoutViewModel.billingSchemes.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(Color("Button_red"))
                    Text("Loading payment methods...")
                        .font(.barlowMedium(size: 13.5))
                        .foregroundColor(Color("text_gary"))
                }
                .padding(.vertical, 10)
            } else if hasActiveBasket, let errorMsg = checkoutViewModel.billingSchemesErrorMessage,
                      checkoutViewModel.billingSchemes.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(errorMsg)
                        .font(.barlowRegular(size: 13))
                        .foregroundColor(Color("Button_red"))
                    Button("Retry") {
                        if let basketId = resolvedActiveBasketId() {
                            Task {
                                await checkoutViewModel.fetchBillingSchemes(basketId: basketId, forceRefresh: true)
                            }
                        }
                    }
                    .font(.barlowBold(size: 13))
                    .foregroundColor(Color("Button_red"))
                }
                .padding(.vertical, 6)
            } else if hasActiveBasket && !checkoutViewModel.billingSchemes.isEmpty {
                VStack(spacing: 8) {
                    ForEach(checkoutViewModel.billingSchemes) { scheme in
                        billingSchemeRow(scheme)
                    }
                }
            } else {
                // Fallback static cells when no OLO basket is attached (e.g. Preview / Group Order)
                VStack(spacing: 8) {
                    ForEach(availablePaymentMethods) { method in
                        let isSelected = selectedPayment == method
                        
                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                selectedPayment = method
                            }
                        }) {
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .stroke(isSelected ? Color("Button_red") : Color(red: 0xBE / 255.0, green: 0xB9 / 255.0, blue: 0xB0 / 255.0), lineWidth: 1.5)
                                        .frame(width: 19, height: 19)
                                    
                                    if isSelected {
                                        Circle()
                                            .fill(Color("Button_red"))
                                            .frame(width: 8.5, height: 8.5)
                                    }
                                }
                                
                                Image(systemName: method.systemIcon)
                                    .font(.system(size: 17, weight: .regular))
                                    .foregroundColor(Color("app_black"))
                                    .frame(width: 24, height: 24)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(method.rawValue)
                                        .font(.barlowBold(size: 15))
                                        .foregroundColor(Color("app_black"))
                                    
                                    Text(method.subtitle(walletBalance: walletManager.giftWalletFunds))
                                        .font(.barlowRegular(size: 13))
                                        .foregroundColor(Color("text_gary"))
                                }
                                
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(isSelected ? Color(red: 0xFD / 255.0, green: 0xF5 / 255.0, blue: 0xF6 / 255.0) : Color.white)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(isSelected ? Color("Button_red") : Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: isSelected ? 1.5 : 1.2)
                            )
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            
            // Caption
            Text(hasActiveBasket && !checkoutViewModel.billingSchemes.isEmpty
                 ? "Payment options loaded for \(resolvedStoreDisplayName)."
                 : "No real charge is made. This prototype never collects card numbers.")
                .font(.barlowRegular(size: 12))
                .foregroundColor(Color("text_gary"))
                .lineSpacing(2)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        )
    }

    private func billingSchemeRow(_ scheme: BillingScheme) -> some View {
        let isSelected = checkoutViewModel.selectedBillingSchemeId == scheme.id
        let isRefreshing = checkoutViewModel.refreshingBillingSchemeIds.contains(scheme.id)
        let activeAccounts = scheme.activeAccounts

        let subtitleText: String = {
            if let firstActive = activeAccounts.first {
                if let bal = firstActive.balance?.balance, firstActive.balance?.success == true {
                    return "\(firstActive.displayTitle) · Balance $\(String(format: "%.2f", bal))"
                }
                return firstActive.displayTitle
            }
            if scheme.supportsolopay == true {
                return "Olo Pay supported"
            }
            if let firstFieldLabel = scheme.fields?.first?.label, !firstFieldLabel.isEmpty {
                return "Enter \(firstFieldLabel)"
            }
            return scheme.type?.capitalized ?? "Available for this order"
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        checkoutViewModel.selectScheme(scheme)
                    }
                    if let basketId = resolvedActiveBasketId() {
                        Task {
                            await checkoutViewModel.fetchBillingScheme(
                                basketId: basketId,
                                billingSchemeId: scheme.id
                            )
                        }
                    }
                }) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .stroke(isSelected ? Color("Button_red") : Color(red: 0xBE / 255.0, green: 0xB9 / 255.0, blue: 0xB0 / 255.0), lineWidth: 1.5)
                                .frame(width: 19, height: 19)

                            if isSelected {
                                Circle()
                                    .fill(Color("Button_red"))
                                    .frame(width: 8.5, height: 8.5)
                            }
                        }

                        Image(systemName: scheme.systemIcon)
                            .font(.system(size: 17, weight: .regular))
                            .foregroundColor(Color("app_black"))
                            .frame(width: 24, height: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(scheme.displayName)
                                .font(.barlowBold(size: 15))
                                .foregroundColor(Color("app_black"))

                            Text(subtitleText)
                                .font(.barlowRegular(size: 13))
                                .foregroundColor(Color("text_gary"))
                                .lineLimit(1)
                        }

                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())

                if isRefreshing {
                    ProgressView()
                        .scaleEffect(0.75)
                        .tint(Color("Button_red"))
                } else if isSelected, let basketId = resolvedActiveBasketId() {
                    Button(action: {
                        Task {
                            await checkoutViewModel.fetchBillingScheme(
                                basketId: basketId,
                                billingSchemeId: scheme.id
                            )
                        }
                    }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color("Button_red"))
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Color(red: 0xFD / 255.0, green: 0xF5 / 255.0, blue: 0xF6 / 255.0) : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? Color("Button_red") : Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: isSelected ? 1.5 : 1.2)
            )

            if isSelected {
                if !activeAccounts.isEmpty {
                    VStack(spacing: 6) {
                        ForEach(activeAccounts) { account in
                            let isAccountSelected = checkoutViewModel.selectedBillingAccountId == account.accountid
                            Button(action: {
                                withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
                                    checkoutViewModel.selectedBillingAccountId = account.accountid
                                }
                            }) {
                                HStack(spacing: 10) {
                                    Image(systemName: isAccountSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 15))
                                        .foregroundColor(isAccountSelected ? Color("Button_red") : Color("text_gary"))

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(account.displayTitle)
                                            .font(.barlowSemiBold(size: 13.5))
                                            .foregroundColor(Color("app_black"))

                                        if let exp = account.expiration, !exp.isEmpty {
                                            Text("Exp \(exp)")
                                                .font(.barlowRegular(size: 11.5))
                                                .foregroundColor(Color("text_gary"))
                                        }
                                    }

                                    Spacer()

                                    if let bal = account.balance?.balance, account.balance?.success == true {
                                        Text(String(format: "$%.2f", bal))
                                            .font(.barlowBold(size: 13))
                                            .foregroundColor(Color("kale_green"))
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color(red: 0xFA / 255.0, green: 0xF7 / 255.0, blue: 0xF2 / 255.0))
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.leading, 18)
                }

                if scheme.requiresCvvRevalidation {
                    Text("CVV verification required before placing order.")
                        .font(.barlowRegular(size: 11.5))
                        .foregroundColor(Color("text_gary"))
                        .padding(.leading, 18)
                }

                if let detailError = checkoutViewModel.billingSchemeDetailErrorMessage, !detailError.isEmpty {
                    Text(detailError)
                        .font(.barlowRegular(size: 11.5))
                        .foregroundColor(Color("Button_red"))
                        .padding(.leading, 18)
                }
            }
        }
    }
    
    // MARK: - 7. ORDER SUMMARY Card
    
    private var orderSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            Text("ORDER SUMMARY")
                .font(.oswaldMedium(size: 18))
                .tracking(0.6)
                .foregroundColor(Color("app_black"))
            
            // Dynamic Item Rows (Matching Snap 1)
            VStack(spacing: 12) {
                if let group = groupOrder, !group.participants.flatMap({ $0.items }).isEmpty {
                    ForEach(group.participants) { participant in
                        if !participant.items.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("\(participant.name.uppercased()) (\(participant.isHost ? "Host" : "Member"))")
                                    .font(.barlowBold(size: 12))
                                    .foregroundColor(Color("Button_red"))
                                    .padding(.top, 4)
                                
                                ForEach(participant.items) { food in
                                    itemSummaryRow(quantity: 1, title: food.title, subtitle: nil, price: food.price)
                                }
                            }
                        }
                    }
                } else if cartManager.items.isEmpty {
                    // Fallback matching snapshot 1
                    VStack(alignment: .leading, spacing: 12) {
                        itemSummaryRow(quantity: 1, title: "Carnivore", subtitle: nil, price: 13.99)
                        itemSummaryRow(
                            quantity: 1,
                            title: "Build Your Pizza",
                            subtitle: "Sauce: Frank's Buffalo · Add Pepperoni (Extra) · Add Jalapeños (Right 1/2) · Add Red onion (Light)",
                            price: 11.99
                        )
                        itemSummaryRow(quantity: 2, title: "No Name Cake", subtitle: nil, price: 7.98)
                        itemSummaryRow(quantity: 2, title: "House-Made Lemonade", subtitle: nil, price: 5.98)
                    }
                } else {
                    ForEach(cartManager.items) { item in
                        itemSummaryRow(
                            quantity: item.quantity,
                            title: item.title,
                            subtitle: item.details,
                            price: item.price * Double(item.quantity)
                        )
                    }
                }
            }
            
            // Promo code accordion
            VStack(alignment: .leading, spacing: 8) {
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        showPromoSection.toggle()
                    }
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "tag")
                            .font(.system(size: 14))
                            .foregroundColor(Color("Button_red"))
                        
                        Text("Add promo code or reward")
                            .font(.barlowSemiBold(size: 14))
                            .foregroundColor(Color("app_black"))
                        
                        Spacer()
                        
                        Image(systemName: showPromoSection ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color("text_gary"))
                    }
                }
                .buttonStyle(PlainButtonStyle())
                
                if showPromoSection {
                    HStack(spacing: 8) {
                        TextField("Enter code", text: $promoCodeInput)
                            .font(.barlowRegular(size: 13.5))
                            .autocapitalization(.allCharacters)
                            .padding(.horizontal, 10)
                            .frame(height: 38)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.0)
                            )
                        
                        Button(action: {
                            if !promoCodeInput.isEmpty {
                                withAnimation {
                                    appliedDiscount = 2.00
                                    promoSuccessMessage = "Promo applied! (-$2.00)"
                                }
                            }
                        }) {
                            Text("APPLY")
                                .font(.oswaldMedium(size: 13))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .frame(height: 38)
                                .background(Capsule().fill(Color("Button_red")))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.top, 4)
                    
                    if let msg = promoSuccessMessage {
                        Text(msg)
                            .font(.barlowMedium(size: 12))
                            .foregroundColor(Color(red: 0x2E / 255.0, green: 0x7D / 255.0, blue: 0x32 / 255.0))
                    }
                }
            }
            .padding(.vertical, 4)
            
            Divider()
                .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
            
            // Price Breakdown Table
            VStack(spacing: 8) {
                summaryRow(title: "Subtotal", amount: String(format: "$%.2f", subtotal))
                
                if appliedDiscount > 0 {
                    summaryRow(title: "Discount", amount: String(format: "-$%.2f", appliedDiscount), isDiscount: true)
                }
                
                if appliedServiceCredit > 0 {
                    summaryRow(title: "Service credit", amount: String(format: "-$%.2f", appliedServiceCredit), isDiscount: true)
                }
                
                if appliedGiftFunds > 0 {
                    summaryRow(title: "Gift-wallet funds", amount: String(format: "-$%.2f", appliedGiftFunds), isDiscount: true)
                }
                
                summaryRow(title: "Estimated tax", amount: String(format: "$%.2f", estimatedTax))
                
                summaryRow(title: "Tip", amount: String(format: "$%.2f", calculatedTip))
            }
            
            Divider()
                .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
            
            // Total Row
            HStack {
                Text("Total")
                    .font(.barlowBold(size: 15))
                    .foregroundColor(Color("app_black"))
                
                Spacer()
                
                Text(String(format: "$%.2f", totalAmount))
                    .font(.oswaldBold(size: 16))
                    .foregroundColor(Color("app_black"))
            }
            
            // Remaining due Row
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Remaining due")
                        .font(.barlowBold(size: 14.5))
                        .foregroundColor(Color("app_black"))
                    
                    Text(selectedPaymentDisplayName)
                        .font(.barlowRegular(size: 12))
                        .foregroundColor(Color("text_gary"))
                }
                
                Spacer()
                
                Text(String(format: "$%.2f", totalAmount))
                    .font(.oswaldBold(size: 16))
                    .foregroundColor(Color("app_black"))
            }
            .padding(.top, 2)
            
            // Rewards Points Banner
            HStack(spacing: 8) {
                Image(systemName: "star")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Color(red: 0x8C / 255.0, green: 0x64 / 255.0, blue: 0x1E / 255.0))
                
                Text("You'll earn about \(rewardsEarnedPoints) pts with MOD Rewards once this order is completed.")
                    .font(.barlowMedium(size: 12.5))
                    .foregroundColor(Color(red: 0x5C / 255.0, green: 0x44 / 255.0, blue: 0x14 / 255.0))
                    .lineSpacing(1.5)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0xFD / 255.0, green: 0xF6 / 255.0, blue: 0xE2 / 255.0))
            )
            .padding(.top, 4)
            
            // PLACE ORDER Button
            Button(action: {
                handlePlaceOrder()
            }) {
                HStack {
                    if isPlacingOrder {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .padding(.trailing, 6)
                    }
                    
                    Text("PLACE ORDER — $\(String(format: "%.2f", totalAmount))")
                        .font(.oswaldBold(size: 16))
                        .tracking(0.8)
                        .foregroundColor(.white)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    Capsule()
                        .fill(Color("Button_red"))
                        .shadow(color: Color("Button_red").opacity(0.35), radius: 6, x: 0, y: 3)
                )
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(isPlacingOrder)
            .padding(.top, 6)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
        )
    }
    
    private func summaryRow(title: String, amount: String, isDiscount: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(.barlowRegular(size: 13.5))
                .foregroundColor(Color("app_black"))
            
            Spacer()
            
            Text(amount)
                .font(.barlowMedium(size: 13.5))
                .foregroundColor(isDiscount ? Color(red: 0x2E / 255.0, green: 0x7D / 255.0, blue: 0x32 / 255.0) : Color("app_black"))
        }
    }
    
    private func itemSummaryRow(quantity: Int, title: String, subtitle: String? = nil, price: Double) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(quantity)×")
                .font(.barlowBold(size: 14.5))
                .foregroundColor(Color("Button_red"))
                .frame(width: 24, alignment: .leading)
            
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.barlowSemiBold(size: 15))
                    .foregroundColor(Color("app_black"))
                
                if let sub = subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.barlowRegular(size: 12.5))
                        .foregroundColor(Color("text_gary"))
                        .lineSpacing(2)
                }
            }
            
            Spacer()
            
            Text(String(format: "$%.2f", price))
                .font(.barlowBold(size: 15))
                .foregroundColor(Color("app_black"))
        }
    }
    
    // MARK: - Place Order Action
    
    private func handlePlaceOrder() {
        withAnimation {
            isPlacingOrder = true
        }
        
        capturedCartItems = cartManager.items
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isPlacingOrder = false
                showSuccessModal = true
            }
            
            // Clear cart
            cartManager.clearCart()
            
            // Post order placed notification
            NotificationCenter.default.post(name: NSNotification.Name("OrderPlacedNotification"), object: nil)
            
            // Transition directly to the Order Tracking screen after brief confirmation
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                showSuccessModal = false
                showTrackingView = true
            }
        }
    }
    
    // MARK: - Success Modal Overlay
    
    private var successOverlay: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color(red: 0x2E / 255.0, green: 0x7D / 255.0, blue: 0x32 / 255.0))
                        .frame(width: 68, height: 68)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.top, 10)
                
                Text("ORDER PLACED!")
                    .font(.oswaldBold(size: 24))
                    .foregroundColor(Color("app_black"))
                
                Text("Your order has been sent to Capitol Hill.\nEstimated pickup: 15–20 mins.")
                    .font(.barlowRegular(size: 14))
                    .foregroundColor(Color("text_gary"))
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .padding(.horizontal, 16)
                
                Text("Total Paid: $\(String(format: "%.2f", totalAmount))")
                    .font(.oswaldMedium(size: 16))
                    .foregroundColor(Color("Button_red"))
                    .padding(.top, 4)
            }
            .padding(.vertical, 28)
            .padding(.horizontal, 24)
            .frame(maxWidth: 320)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.2), radius: 16, x: 0, y: 8)
            )
        }
    }
}

// MARK: - Preview

struct CheckoutView_Previews: PreviewProvider {
    static var previews: some View {
        CheckoutView()
    }
}
