//
//  CartView.swift
//  MOD
//
//  Created by Rajpal singh on 17/11/26.
//

import SwiftUI

// MARK: - Cart Promo Item Model

struct CartPromoItem: Identifiable, Equatable {
    let id: String
    let code: String
    let discount: Double
    let description: String
}

// MARK: - CartView

struct CartView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var cartManager = CartManager.shared
    @ObservedObject private var cartViewModel = CartViewModel.shared
    @ObservedObject private var homeViewModel = HomeViewModel.shared
    
    // MARK: - State
    
    @State private var showEditPizza: Bool = false
    @State private var itemToEdit: CartItem? = nil
    @State private var basketProductToEdit: BasketProduct? = nil
    @State private var selectedCrossSellForCustomization: CrossSellItem? = nil
    @State private var showUpdateErrorAlert: Bool = false
    @State private var updateErrorAlertMessage: String = ""
    @State private var showCheckoutSuccess: Bool = false
    @State private var showStoreFulfillmentSheet: Bool = false
    @State private var showCheckoutView: Bool = false
    
    // Store & Fulfillment States
    @State private var selectedOrderType: Int = 0 // 0: Pickup, 1: Delivery
    @State private var selectedStoreName: String = "Capitol Hill, Seattle"
    @State private var selectedPickupOption: String = "In-store pickup"
    @State private var deliveryAddress: String = "1302 Pine St, Seattle, WA 98101"
    @State private var selectedWhenText: String = "ASAP · ~15 min"
    
    // Promo / Rewards States
    @State private var isPromoExpanded: Bool = false
    @State private var promoCodeInput: String = ""
    @State private var appliedPromo: String? = nil
    @State private var appliedPromoDiscount: Double = 0.0
    @State private var showAllOffersSheet: Bool = false
    
    // Available Promos (matches snap & deals)
    private let availablePromos: [CartPromoItem] = [
        CartPromoItem(id: "1", code: "SWEETDEAL", discount: 3.99, description: "Free dessert with any pizza"),
        CartPromoItem(id: "2", code: "2PIZZA25", discount: 0.98, description: "Any 2 pizzas for $25"),
        CartPromoItem(id: "3", code: "WELCOME20", discount: 7.99, description: "20% off welcome deal"),
        CartPromoItem(id: "4", code: "PICKUP5", discount: 5.00, description: "$5 off pickup orders")
    ]
    
    // MARK: - Computed Totals

    private var activeBasket: CreateBasketResponse? {
        cartViewModel.createdBasket
    }

    private var serverProducts: [BasketProduct] {
        activeBasket?.products ?? []
    }

    private var isCartEmpty: Bool {
        if activeBasket != nil {
            return serverProducts.isEmpty
        }
        return cartManager.items.isEmpty
    }

    private var resolvedOrderType: Int {
        if let mode = activeBasket?.deliverymode?.lowercased() {
            return mode == "delivery" ? 1 : 0
        }
        return selectedOrderType
    }

    private var resolvedFullStoreName: String {
        if let vendorId = activeBasket?.vendorid,
           let matched = homeViewModel.nearbyResturants.first(where: { Int64($0.id ?? 0) == vendorId }) {
            return matched.displayName
        }
        let vmName = homeViewModel.selectedStoreName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !vmName.isEmpty {
            return vmName
        }
        return selectedStoreName
    }

    private var resolvedStoreTimeZone: TimeZone {
        let vendorId = activeBasket?.vendorid
        let matchedTZId = homeViewModel.nearbyResturants.first(where: { Int64($0.id ?? 0) == vendorId })?.timezone
        return AppTimeManager.shared.resolveTimeZone(
            identifier: matchedTZId,
            storeName: resolvedFullStoreName
        )
    }

    private var resolvedWhenText: String {
        if let basket = activeBasket {
            if let timeWanted = basket.timewanted?.trimmingCharacters(in: .whitespacesAndNewlines),
               !timeWanted.isEmpty {
                return Self.formatTimeWantedDisplay(timeWanted)
            }
            if let mins = basket.leadtimeestimateminutes, mins > 0 {
                return "ASAP · ~\(mins) min"
            }
            return "ASAP · ~15 min"
        }
        return selectedWhenText
    }
    
    private var subtotal: Double {
        if let basket = activeBasket {
            return basket.subtotal ?? 0.0
        }
        return cartManager.totalPrice
    }
    
    private var rewardDiscount: Double {
        cartManager.appliedReward?.discount ?? 0.0
    }

    private var serverDiscountAmount: Double {
        guard let basket = activeBasket else { return 0.0 }
        return (basket.discount ?? 0.0) + (basket.coupondiscount ?? 0.0)
    }

    private var serverFeesAmount: Double {
        activeBasket?.totalfees ?? 0.0
    }
    
    private var discount: Double {
        if activeBasket != nil {
            return serverDiscountAmount
        }
        return appliedPromoDiscount + rewardDiscount
    }
    
    private var discountedSubtotal: Double {
        max(0.0, subtotal - discount)
    }
    
    private var estimatedTax: Double {
        if let basket = activeBasket {
            return basket.salestax ?? 0.0
        }
        return discountedSubtotal * 0.0875
    }
    
    private var estimatedTotal: Double {
        if let basket = activeBasket {
            return basket.total ?? max(0.0, discountedSubtotal + serverFeesAmount + estimatedTax)
        }
        return discountedSubtotal + estimatedTax
    }
    
    private var earnedRewardsPoints: Int {
        max(10, Int(discountedSubtotal * 10))
    }
    
    private var displayStoreName: String {
        resolvedFullStoreName.components(separatedBy: ",").first ?? resolvedFullStoreName
    }

    private static func formatTimeWantedDisplay(_ raw: String) -> String {
        let inputFormatter = DateFormatter()
        inputFormatter.locale = Locale(identifier: "en_US_POSIX")
        inputFormatter.dateFormat = "yyyyMMdd HH:mm"

        if let date = inputFormatter.date(from: raw) {
            let outputFormatter = DateFormatter()
            outputFormatter.locale = Locale(identifier: "en_US_POSIX")
            outputFormatter.dateFormat = "MMM d · h:mm a"
            return "Scheduled · \(outputFormatter.string(from: date))"
        }
        return "Scheduled · \(raw)"
    }

    private func refreshBasketFromServer() async {
        guard let record = SavedBasketStore.shared.loadRecord(),
              let validId = SavedBasketStore.shared.validBasketId(for: record.vendorId) else {
            return
        }
        await cartViewModel.retrieveBasket(basketId: validId, clearIfInvalid: true)
        if let basket = cartViewModel.createdBasket,
           basket.isupsellenabled != false,
           !(basket.products ?? []).isEmpty {
            await cartViewModel.retrieveCrossSellItems(basketId: validId)
        }
    }

    private func selectedChoiceIds(for product: BasketProduct) -> [Int64] {
        var seen = Set<Int64>()
        var ids: [Int64] = []
        for choice in product.choices ?? [] {
            guard let choiceId = choice.optionid ?? choice.id, choiceId > 0 else { continue }
            if seen.insert(choiceId).inserted {
                ids.append(choiceId)
            }
        }
        return ids
    }

    private func customDataString(for product: BasketProduct) -> String? {
        if case let .string(value) = product.customdata {
            return value
        }
        return nil
    }

    private func choiceCustomFieldsRequests(for product: BasketProduct) -> [BasketChoiceCustomFieldRequest]? {
        let mapped: [BasketChoiceCustomFieldRequest] = (product.choices ?? []).compactMap { choice in
            guard let choiceId = choice.optionid ?? choice.id,
                  let fields = choice.customfields, !fields.isEmpty else { return nil }
            let mappedFields: [BasketProductCustomFieldRequest] = fields.compactMap { field in
                guard let fieldId = field.fieldid, let value = field.value else { return nil }
                return BasketProductCustomFieldRequest(fieldId: fieldId, value: value)
            }
            guard !mappedFields.isEmpty else { return nil }
            return BasketChoiceCustomFieldRequest(
                choiceId: choiceId,
                quantity: max(1, choice.quantity ?? 1),
                customFields: mappedFields
            )
        }
        return mapped.isEmpty ? nil : mapped
    }

    private func resolvedActiveBasketId() -> String? {
        let activeId = activeBasket?.id?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let activeId, !activeId.isEmpty {
            return activeId
        }
        let savedRecord = SavedBasketStore.shared.loadRecord()
        return savedRecord.flatMap { SavedBasketStore.shared.validBasketId(for: $0.vendorId) }
    }

    private func updateBasketProductQuantity(_ product: BasketProduct, newQuantity: Int) {
        guard newQuantity > 0,
              let basketProductId = product.id, basketProductId > 0,
              let menuProductId = product.productId, menuProductId > 0,
              let basketId = resolvedActiveBasketId() else { return }

        let optionsString = selectedChoiceIds(for: product).map(String.init).joined(separator: ",")
        let request = UpdateProductInBasketRequest(
            productId: menuProductId,
            quantity: newQuantity,
            options: optionsString,
            specialInstructions: product.specialinstructions,
            recipient: product.recipient,
            customData: customDataString(for: product),
            choiceCustomFields: choiceCustomFieldsRequests(for: product)
        )

        Task {
            await cartViewModel.updateProductInBasket(
                basketId: basketId,
                basketProductId: basketProductId,
                request: request
            )
            if let errorMsg = cartViewModel.updateProductErrorMessage {
                updateErrorAlertMessage = errorMsg
                showUpdateErrorAlert = true
            } else if let basket = cartViewModel.createdBasket,
                      basket.isupsellenabled != false,
                      !(basket.products ?? []).isEmpty {
                await cartViewModel.retrieveCrossSellItems(basketId: basketId)
            }
        }
    }

    private func removeBasketProduct(_ product: BasketProduct) {
        guard let basketProductId = product.id, basketProductId > 0,
              let basketId = resolvedActiveBasketId() else { return }

        Task {
            await cartViewModel.removeProductFromBasket(
                basketId: basketId,
                basketProductId: basketProductId
            )
            if let errorMsg = cartViewModel.removeProductErrorMessage {
                updateErrorAlertMessage = errorMsg
                showUpdateErrorAlert = true
            } else if let basket = cartViewModel.createdBasket,
                      basket.isupsellenabled != false,
                      !(basket.products ?? []).isEmpty {
                await cartViewModel.retrieveCrossSellItems(basketId: basketId)
            }
        }
    }

    private func handleCrossSellTap(_ item: CrossSellItem) {
        if item.requiresCustomizationForPrice {
            selectedCrossSellForCustomization = item
            return
        }

        guard let basketId = resolvedActiveBasketId() else { return }
        Task {
            await cartViewModel.addCrossSellItemToBasket(basketId: basketId, item: item)
            if let errorMsg = cartViewModel.addProductErrorMessage {
                updateErrorAlertMessage = errorMsg
                showUpdateErrorAlert = true
            }
        }
    }
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            Color("app_background")
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top Custom Navigation Bar
                customNavigationBar

                if let retrieveError = cartViewModel.retrieveBasketErrorMessage,
                   !cartViewModel.isRetrievingBasket {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(Color("Button_red"))
                            .font(.system(size: 14))
                        Text(retrieveError)
                            .font(.barlowRegular(size: 12.5))
                            .foregroundColor(Color("app_black"))
                            .lineLimit(2)
                        Spacer()
                        Button("Retry") {
                            Task {
                                await refreshBasketFromServer()
                            }
                        }
                        .font(.barlowBold(size: 12.5))
                        .foregroundColor(Color("Button_red"))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0))
                }
                
                if cartViewModel.isRetrievingBasket && activeBasket == nil && cartManager.items.isEmpty {
                    VStack(spacing: 14) {
                        Spacer()
                        ProgressView()
                            .tint(Color("Button_red"))
                        Text("Loading your cart...")
                            .font(.barlowMedium(size: 14))
                            .foregroundColor(Color("text_gary"))
                        Spacer()
                    }
                } else if isCartEmpty {
                    // Empty Cart View
                    emptyCartState
                } else {
                    // Main Scrollable Cart Content
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            // 1. Header: YOUR CART + Item Count + Selected Store
                            headerSection
                            
                            // 2. Cart Items List Cards (Server basket if present, else local fallback)
                            if activeBasket != nil {
                                ForEach(Array(serverProducts.enumerated()), id: \.offset) { _, product in
                                    basketProductCard(product, vendorId: activeBasket?.vendorid)
                                }
                            } else {
                                ForEach(cartManager.items) { item in
                                    cartItemCard(item)
                                }
                            }
                            
                            // 3. "+ ADD MORE" & "CHANGE STORE OR FULFILLMENT" Actions
                            cartActionsSection
                            
                            // 4. Cross-Sell / Upsell Section ("GOES GREAT WITH YOUR ORDER")
                            goesGreatWithOrderSection
                            
                            // 5. SUMMARY Card
                            orderSummaryCard
                            
                            // Bottom padding
                            Spacer()
                                .frame(height: 40)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                    }
                }
            }
            
            // Checkout Success Notification
            if showCheckoutSuccess {
                VStack {
                    Spacer()
                    Text("Order placed successfully!")
                        .font(.barlowBold(size: 14))
                        .foregroundColor(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 14)
                        .background(
                            Capsule()
                                .fill(Color("app_black").opacity(0.95))
                                .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
                        )
                        .padding(.bottom, 60)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .animation(.easeInOut(duration: 0.25), value: showCheckoutSuccess)
            }
        }
        .task {
            await refreshBasketFromServer()
        }
        .alert("Unable to Update Item", isPresented: $showUpdateErrorAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(updateErrorAlertMessage)
        }
        .fullScreenCover(isPresented: $showEditPizza) {
            if let product = basketProductToEdit {
                let title = product.name ?? "Build Your Pizza"
                let isBuildYourPizza = title.uppercased().contains("BUILD YOUR PIZZA")
                let isSalad = title.uppercased().contains("SALAD")
                let unitPrice = (product.totalcost ?? product.basecost ?? 0.0) / Double(max(1, product.quantity ?? 1))
                let detailsText = product.choices?.compactMap(\.name).joined(separator: " · ")
                MenuCustomizationView(
                    productId: product.productId,
                    vendorId: activeBasket?.vendorid,
                    editingBasketProductId: product.id,
                    initialQuantity: max(1, product.quantity ?? 1),
                    initialSelectedChoiceIds: Set(selectedChoiceIds(for: product)),
                    initialSpecialInstructions: product.specialinstructions ?? "",
                    initialRecipient: product.recipient,
                    initialCustomData: customDataString(for: product),
                    initialChoiceCustomFields: choiceCustomFieldsRequests(for: product),
                    pizzaTitle: title,
                    pizzaCategory: isSalad ? "SALADS" : "PIZZAS",
                    pizzaDescription: detailsText?.isEmpty == false ? (detailsText ?? "") : (isSalad ? "Customized salad recipe" : "Customized pizza recipe"),
                    pizzaImageName: isSalad ? "salad" : "PizzaOn",
                    itemPrice: String(format: "$%.2f", unitPrice),
                    showRecipeStyle: isBuildYourPizza,
                    onBack: {
                        showEditPizza = false
                        basketProductToEdit = nil
                    }
                )
            } else if let item = itemToEdit {
                let isBuildYourPizza = item.title.uppercased().contains("BUILD YOUR PIZZA")
                let isSalad = item.title.uppercased().contains("SALAD")
                MenuCustomizationView(
                    pizzaTitle: item.title,
                    pizzaCategory: isSalad ? "SALADS" : "PIZZAS",
                    pizzaDescription: item.details ?? (isSalad ? "Customized salad recipe" : "Customized pizza recipe"),
                    pizzaImageName: item.imageName ?? (isSalad ? "salad" : "PizzaOn"),
                    itemPrice: String(format: "$%.2f", item.price),
                    showRecipeStyle: isBuildYourPizza,
                    onBack: {
                        showEditPizza = false
                        itemToEdit = nil
                    }
                )
            } else {
                MenuCustomizationView(onBack: {
                    showEditPizza = false
                })
            }
        }
        .fullScreenCover(item: $selectedCrossSellForCustomization) { item in
            let imageURL = item.resolvedImageURL(baseImagePath: cartViewModel.crossSellResponse?.imagePath)
            MenuCustomizationView(
                productId: item.id,
                vendorId: activeBasket?.vendorid,
                isUpsell: true,
                source: item.source,
                pizzaTitle: item.displayTitle.uppercased(),
                pizzaCategory: "SUGGESTED",
                pizzaDescription: item.displayDescription,
                pizzaImageName: "",
                productImageURL: imageURL,
                itemPrice: item.displayCostText.isEmpty ? nil : item.displayCostText,
                showRecipeStyle: false,
                onBack: {
                    selectedCrossSellForCustomization = nil
                },
                onAddToCart: { _, _, _ in
                    if let basketId = resolvedActiveBasketId() {
                        Task {
                            await cartViewModel.retrieveCrossSellItems(basketId: basketId)
                        }
                    }
                }
            )
        }
        .fullScreenCover(isPresented: $showCheckoutView) {
            CheckoutView(
                onBack: {
                    showCheckoutView = false
                },
                onOrderPlaced: {
                    showCheckoutView = false
                    dismiss()
                },
                initialStoreName: resolvedFullStoreName
            )
        }
        .sheet(isPresented: $showStoreFulfillmentSheet) {
            let activeVendorId = activeBasket?.vendorid
            let activeVendorIdString = activeVendorId.map(String.init)
                ?? homeViewModel.selectedRestaurantId.map(String.init)
            let initialSetupWhenText = activeBasket != nil
                ? CartViewModel.orderSetupWhenText(for: activeBasket, storeTimeZone: resolvedStoreTimeZone)
                : selectedWhenText

            StoreLocationView(
                initialOrderType: resolvedOrderType,
                currentStoreId: activeVendorIdString,
                currentStoreName: resolvedFullStoreName,
                currentDeliveryAddress: deliveryAddress,
                currentPickupOption: selectedPickupOption,
                currentWhenText: initialSetupWhenText,
                storesList: homeViewModel.orderStoreItems(userLocation: LSLocationManager.shared.location),
                isLoadingStores: homeViewModel.isLoading,
                onDoneWithStore: { newOrderType, newStoreId, newStoreName, newPickupOption, newAddress, newWhen in
                    selectedOrderType = newOrderType
                    selectedStoreName = newStoreName
                    selectedPickupOption = newPickupOption
                    deliveryAddress = newAddress
                    selectedWhenText = newWhen
                    showStoreFulfillmentSheet = false

                    let newVendorId = Int64(newStoreId.trimmingCharacters(in: .whitespacesAndNewlines))
                    let storeChanged = (activeVendorId != nil && newVendorId != activeVendorId)
                    if storeChanged {
                        cartViewModel.clearSavedBasket()
                        CartManager.shared.clearCart()
                    }

                    Task {
                        await homeViewModel.selectStore(
                            idString: newStoreId,
                            storeName: newStoreName,
                            orderType: newOrderType
                        )
                        await cartViewModel.syncWhenSelection(
                            storeIdString: newStoreId,
                            storeName: newStoreName,
                            whenText: newWhen
                        )
                        if let errorMsg = cartViewModel.timeWantedErrorMessage {
                            updateErrorAlertMessage = errorMsg
                            showUpdateErrorAlert = true
                        } else if let notice = cartViewModel.timeWantedResetNotice {
                            updateErrorAlertMessage = notice
                            showUpdateErrorAlert = true
                        }
                    }
                }
            )
        }
        .sheet(isPresented: $showAllOffersSheet) {
            SaveDealsView(
                showHeader: true,
                onBack: {
                    showAllOffersSheet = false
                },
                onApplyDeal: { deal in
                    appliedPromo = deal.code
                    if let matched = availablePromos.first(where: { $0.code.uppercased() == deal.code.uppercased() }) {
                        appliedPromoDiscount = matched.discount
                    } else {
                        appliedPromoDiscount = 3.99
                    }
                    promoCodeInput = deal.code
                    showAllOffersSheet = false
                }
            )
        }
    }
    
    // MARK: - Top Navigation Bar
    
    private var customNavigationBar: some View {
        HStack(alignment: .center) {
            // Left: Red < Back Button
            Button(action: {
                dismiss()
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
            Text("Cart")
                .font(.barlowBold(size: 18))
                .foregroundColor(Color("app_black"))
            
            Spacer()
            
            // Right: Profile/Star + Cart with Live Badge
            HStack(spacing: 16) {
                TopProfileOrStarButton(iconSize: 18)
                
                TopCartButton(action: nil)
            }
            .frame(width: 75, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(Color("app_background"))
    }
    
    // MARK: - 1. Header Section
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("YOUR CART")
                .font(.oswaldBold(size: 28))
                .tracking(0.6)
                .foregroundColor(Color("app_black"))
            
            Text("\(cartManager.totalItemCount) \(cartManager.totalItemCount == 1 ? "item" : "items") · \(displayStoreName)")
                .font(.barlowRegular(size: 14))
                .foregroundColor(Color("text_gary"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - 2. Cart Item Card

    private func basketProductCard(_ product: BasketProduct, vendorId: Int64?) -> some View {
        let qty = max(1, product.quantity ?? 1)
        let lineTotal = product.totalcost ?? ((product.basecost ?? 0.0) * Double(qty))
        let unitPrice = lineTotal / Double(qty)
        let choicesSummary = (product.choices ?? [])
            .compactMap { $0.name?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        let instructions = product.specialinstructions?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let imageAsset = (product.name ?? "").uppercased().contains("SALAD") ? "salad" : "PizzaOn"
        let basketProductId = product.id
        let isUpdatingThisRow = basketProductId.map { cartViewModel.updatingBasketProductIds.contains($0) } ?? false
        let isRemovingThisRow = basketProductId.map { cartViewModel.removingBasketProductIds.contains($0) } ?? false
        let isBusyThisRow = isUpdatingThisRow || isRemovingThisRow
        let canModifyRow = !isBusyThisRow && basketProductId != nil

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color("pizza_found"))
                        .frame(width: 60, height: 60)

                    Image(imageAsset)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text((product.name ?? "Custom Item").uppercased())
                        .font(.oswaldBold(size: 17))
                        .tracking(0.4)
                        .foregroundColor(Color("app_black"))
                        .lineLimit(1)

                    if !choicesSummary.isEmpty {
                        Text(choicesSummary)
                            .font(.barlowRegular(size: 12.5))
                            .foregroundColor(Color("text_gary"))
                            .lineLimit(2)
                    }

                    if !instructions.isEmpty {
                        Text("Note: \(instructions)")
                            .font(.barlowItalic(size: 12))
                            .foregroundColor(Color("text_gary"))
                            .lineLimit(2)
                    }

                    HStack(spacing: 10) {
                        HStack(spacing: 8) {
                            Button(action: {
                                if qty > 1 {
                                    updateBasketProductQuantity(product, newQuantity: qty - 1)
                                } else {
                                    removeBasketProduct(product)
                                }
                            }) {
                                Image(systemName: "minus")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(canModifyRow ? Color("app_black") : Color("text_gary"))
                                    .frame(width: 24, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            .disabled(!canModifyRow)

                            if isBusyThisRow {
                                ProgressView()
                                    .scaleEffect(0.75)
                                    .frame(minWidth: 20, alignment: .center)
                            } else {
                                Text("\(qty)")
                                    .font(.barlowBold(size: 15))
                                    .foregroundColor(Color("app_black"))
                                    .frame(minWidth: 20, alignment: .center)
                            }

                            Button(action: {
                                updateBasketProductQuantity(product, newQuantity: qty + 1)
                            }) {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(canModifyRow ? Color("app_black") : Color("text_gary"))
                                    .frame(width: 24, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            .disabled(!canModifyRow)
                        }
                        .padding(.horizontal, 8)
                        .background(
                            Capsule()
                                .stroke(Color(red: 0xD8 / 255.0, green: 0xD1 / 255.0, blue: 0xC6 / 255.0), lineWidth: 1.0)
                                .background(Capsule().fill(Color.white))
                        )

                        Text("$\(String(format: "%.2f", unitPrice)) each")
                            .font(.barlowRegular(size: 13))
                            .foregroundColor(Color("text_gary"))
                    }
                }

                Spacer()

                Text(String(format: "$%.2f", lineTotal))
                    .font(.oswaldBold(size: 17))
                    .foregroundColor(Color("app_black"))
            }

            HStack(spacing: 28) {
                Button(action: {
                    basketProductToEdit = product
                    showEditPizza = true
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "pencil")
                            .font(.system(size: 13, weight: .semibold))
                        Text("EDIT")
                            .font(.oswaldMedium(size: 14))
                            .tracking(0.8)
                    }
                    .foregroundColor(canModifyRow ? Color("app_black") : Color("text_gary"))
                }
                .buttonStyle(PlainButtonStyle())
                .disabled(!canModifyRow)

                Button(action: {
                    removeBasketProduct(product)
                }) {
                    HStack(spacing: 6) {
                        if isRemovingThisRow {
                            ProgressView()
                                .scaleEffect(0.75)
                        } else {
                            Image(systemName: "trash")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        Text(isRemovingThisRow ? "REMOVING..." : "REMOVE")
                            .font(.oswaldMedium(size: 14))
                            .tracking(0.8)
                    }
                    .foregroundColor(canModifyRow ? Color("Button_red") : Color("text_gary"))
                }
                .buttonStyle(PlainButtonStyle())
                .disabled(!canModifyRow)

                Spacer()
            }
            .padding(.leading, 72)
            .padding(.top, 2)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.02), radius: 4, x: 0, y: 1)
        )
    }
    
    private func cartItemCard(_ item: CartItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Row 1: Image + Title + Stepper + Price
            HStack(alignment: .top, spacing: 12) {
                // Item Image in Light Tan Container
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color("pizza_found"))
                        .frame(width: 60, height: 60)
                    
                    Image(item.imageName ?? "PizzaOn")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    // Item Title
                    Text(item.title)
                        .font(.oswaldBold(size: 17))
                        .tracking(0.4)
                        .foregroundColor(Color("app_black"))
                        .lineLimit(1)
                    
                    // Stepper: [ - 1 + ] + "$11.99 each"
                    HStack(spacing: 10) {
                        // Capsule Stepper
                        HStack(spacing: 8) {
                            Button(action: {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    cartManager.updateQuantity(for: item.id, quantity: item.quantity - 1)
                                }
                            }) {
                                Image(systemName: "minus")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Color("app_black"))
                                    .frame(width: 24, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            
                            Text("\(item.quantity)")
                                .font(.barlowBold(size: 15))
                                .foregroundColor(Color("app_black"))
                                .frame(minWidth: 20, alignment: .center)
                            
                            Button(action: {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    cartManager.updateQuantity(for: item.id, quantity: item.quantity + 1)
                                }
                            }) {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Color("app_black"))
                                    .frame(width: 24, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding(.horizontal, 8)
                        .background(
                            Capsule()
                                .stroke(Color(red: 0xD8 / 255.0, green: 0xD1 / 255.0, blue: 0xC6 / 255.0), lineWidth: 1.0)
                                .background(Capsule().fill(Color.white))
                        )
                        
                        // Price each label
                        Text("$\(String(format: "%.2f", item.price)) each")
                            .font(.barlowRegular(size: 13))
                            .foregroundColor(Color("text_gary"))
                    }
                }
                
                Spacer()
                
                // Total Price on Top Right
                Text(item.formattedItemTotal)
                    .font(.oswaldBold(size: 17))
                    .foregroundColor(Color("app_black"))
            }
            
            // Row 2: EDIT and REMOVE Action Buttons with Leading Space like Snap
            HStack(spacing: 28) {
                // EDIT Button
                Button(action: {
                    itemToEdit = item
                    showEditPizza = true
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "pencil")
                            .font(.system(size: 13, weight: .semibold))
                        Text("EDIT")
                            .font(.oswaldMedium(size: 14))
                            .tracking(0.8)
                    }
                    .foregroundColor(Color("app_black"))
                }
                .buttonStyle(PlainButtonStyle())
                
                // REMOVE Button
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        cartManager.removeItem(id: item.id)
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .semibold))
                        Text("REMOVE")
                            .font(.oswaldMedium(size: 14))
                            .tracking(0.8)
                    }
                    .foregroundColor(Color("Button_red"))
                }
                .buttonStyle(PlainButtonStyle())
                
                Spacer()
            }
            .padding(.leading, 72)
            .padding(.top, 2)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.02), radius: 4, x: 0, y: 1)
        )
    }
    
    // MARK: - 3. "+ ADD MORE" & "CHANGE STORE" Section
    
    private var cartActionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // "+ ADD MORE" Capsule Button
            Button(action: {
                dismiss()
                NotificationCenter.default.post(name: .selectMenuTabWithCategory, object: nil)
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("ADD MORE")
                        .font(.oswaldMedium(size: 13.5))
                        .tracking(0.8)
                }
                .foregroundColor(Color("app_black"))
                .padding(.horizontal, 18)
                .frame(height: 38)
                .background(
                    Capsule()
                        .stroke(Color(red: 0xD8 / 255.0, green: 0xD1 / 255.0, blue: 0xC6 / 255.0), lineWidth: 1.2)
                        .background(Capsule().fill(Color.white))
                )
            }
            .buttonStyle(PlainButtonStyle())
            
            // "CHANGE STORE OR FULFILLMENT" Link
            Button(action: {
                showStoreFulfillmentSheet = true
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "storefront")
                        .font(.system(size: 13))
                    Text("CHANGE STORE OR FULFILLMENT")
                        .font(.oswaldMedium(size: 13))
                        .tracking(0.8)
                }
                .foregroundColor(Color("app_black"))
            }
            .buttonStyle(PlainButtonStyle())
            .padding(.top, 2)
        }
    }
    
    // MARK: - 4. "GOES GREAT WITH YOUR ORDER" Cross-Sell Section

    @ViewBuilder
    private var goesGreatWithOrderSection: some View {
        if activeBasket != nil {
            if activeBasket?.isupsellenabled == false {
                EmptyView()
            } else if cartViewModel.isLoadingCrossSell && cartViewModel.crossSellResponse == nil {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(Color("Button_red"))
                    Text("Loading recommendations...")
                        .font(.barlowMedium(size: 13))
                        .foregroundColor(Color("text_gary"))
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color(red: 0xF5 / 255.0, green: 0xEE / 255.0, blue: 0xF0 / 255.0), lineWidth: 1.2)
                        )
                )
            } else {
                let entries = cartViewModel.visibleCrossSellItems(for: activeBasket?.deliverymode)
                if entries.isEmpty {
                    EmptyView()
                } else if entries.count == 1, let single = entries.first {
                    crossSellItemCard(single.item, groupTitle: single.groupTitle, imageURL: single.imageURL)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(entries, id: \.item.id) { entry in
                                crossSellItemCard(entry.item, groupTitle: entry.groupTitle, imageURL: entry.imageURL)
                                    .frame(width: 315)
                            }
                        }
                    }
                }
            }
        } else {
            goesGreatWithOrderCard
        }
    }

    private func crossSellItemCard(
        _ item: CrossSellItem,
        groupTitle: String?,
        imageURL: URL?
    ) -> some View {
        let isAdding = cartViewModel.addingCrossSellItemIds.contains(item.id)
        let eyebrowTitle = (groupTitle?.isEmpty == false)
            ? "GOES GREAT WITH YOUR ORDER · \((groupTitle ?? "").uppercased())"
            : "GOES GREAT WITH\nYOUR ORDER"
        let buttonTitle: String = {
            if item.requiresCustomizationForPrice {
                return "CUSTOMIZE"
            }
            let priceText = item.displayCostText
            return priceText.isEmpty ? "+ ADD" : "+ ADD \(priceText)"
        }()

        return HStack(alignment: .center, spacing: 12) {
            crossSellThumbnail(imageURL: imageURL)

            VStack(alignment: .leading, spacing: 3) {
                Text(eyebrowTitle)
                    .font(.oswaldMedium(size: 11))
                    .tracking(0.6)
                    .foregroundColor(Color("Button_red"))
                    .lineLimit(2)
                    .lineSpacing(1.5)

                Text(item.displayTitle.uppercased())
                    .font(.oswaldBold(size: 15.5))
                    .tracking(0.4)
                    .foregroundColor(Color("app_black"))
                    .lineLimit(1)

                if !item.displayDescription.isEmpty {
                    Text(item.displayDescription)
                        .font(.barlowRegular(size: 11.5))
                        .foregroundColor(Color("text_gary"))
                        .lineLimit(3)
                        .lineSpacing(1.5)
                }
            }

            Spacer(minLength: 4)

            crossSellActionButton(item: item, buttonTitle: buttonTitle, isAdding: isAdding)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xF5 / 255.0, green: 0xEE / 255.0, blue: 0xF0 / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.02), radius: 4, x: 0, y: 1)
        )
    }

    private func crossSellThumbnail(imageURL: URL?) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color("pizza_found"))
                .frame(width: 64, height: 64)

            if let imageURL {
                AsyncImage(url: imageURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Image(systemName: "fork.knife")
                            .font(.system(size: 20))
                            .foregroundColor(Color("text_gary"))
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(Circle())
            } else {
                Image("Desert")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(Circle())
            }
        }
    }

    private func crossSellActionButton(
        item: CrossSellItem,
        buttonTitle: String,
        isAdding: Bool
    ) -> some View {
        Button(action: {
            handleCrossSellTap(item)
        }) {
            Group {
                if isAdding {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Text(buttonTitle)
                        .font(.oswaldMedium(size: 13))
                        .tracking(0.6)
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 12)
            .frame(minWidth: 74, minHeight: 36)
            .background(
                Capsule()
                    .fill(Color("Button_red"))
                    .shadow(color: Color("Button_red").opacity(0.35), radius: 5, x: 0, y: 2)
            )
        }
        .disabled(isAdding)
        .buttonStyle(PlainButtonStyle())
    }
    
    private var goesGreatWithOrderCard: some View {
        HStack(alignment: .center, spacing: 12) {
            // Dessert Thumbnail in Tan Box
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color("pizza_found"))
                    .frame(width: 64, height: 64)
                
                Image("Desert")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(Circle())
            }
            
            // Middle Details
            VStack(alignment: .leading, spacing: 3) {
                // Red 2-line Subtitle
                Text("GOES GREAT WITH\nYOUR ORDER")
                    .font(.oswaldMedium(size: 11))
                    .tracking(0.6)
                    .foregroundColor(Color("Button_red"))
                    .lineSpacing(1.5)
                
                // Product Title
                Text("NO NAME CAKE")
                    .font(.oswaldBold(size: 15.5))
                    .tracking(0.4)
                    .foregroundColor(Color("app_black"))
                
                // Description
                Text("Chocolate cake with a vanilla buttercream center and chocolate glaze.")
                    .font(.barlowRegular(size: 11.5))
                    .foregroundColor(Color("text_gary"))
                    .lineLimit(3)
                    .lineSpacing(1.5)
            }
            
            Spacer(minLength: 4)
            
            // "+ ADD $3.99" Red Capsule Button
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    cartManager.addItem(
                        id: "no_name_cake",
                        title: "NO NAME CAKE",
                        price: 3.99,
                        quantity: 1,
                        details: "Chocolate cake with vanilla buttercream center",
                        calories: 380,
                        imageName: "Desert"
                    )
                }
            }) {
                Text("+ ADD $3.99")
                    .font(.oswaldMedium(size: 13))
                    .tracking(0.6)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        Capsule()
                            .fill(Color("Button_red"))
                            .shadow(color: Color("Button_red").opacity(0.35), radius: 5, x: 0, y: 2)
                    )
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xF5 / 255.0, green: 0xEE / 255.0, blue: 0xF0 / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.02), radius: 4, x: 0, y: 1)
        )
    }
    
    // MARK: - 5. SUMMARY Card
    
    private var orderSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            Text("SUMMARY")
                .font(.oswaldLight(size: 18))
                .tracking(0.8)
                .foregroundColor(Color("app_black"))
            
            // Pickup / Delivery Info Row
            HStack(spacing: 10) {
                Image(systemName: resolvedOrderType == 0 ? "bag" : "car.fill")
                    .font(.system(size: 15))
                    .foregroundColor(Color("Button_red"))
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(resolvedOrderType == 0 ? "Pickup" : "Delivery") · \(displayStoreName)")
                        .font(.barlowSemiBold(size: 13.5))
                        .foregroundColor(Color("app_black"))
                    
                    Text(resolvedWhenText)
                        .font(.barlowRegular(size: 12))
                        .foregroundColor(Color("text_gary"))
                }
                
                Spacer()
                
                if cartViewModel.isUpdatingTimeWanted {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Button(action: {
                        showStoreFulfillmentSheet = true
                    }) {
                        Text("Change")
                            .font(.barlowBold(size: 13))
                            .foregroundColor(Color("Button_red"))
                            .underline()
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0xFA / 255.0, green: 0xF7 / 255.0, blue: 0xF2 / 255.0))
            )

            if let notice = cartViewModel.timeWantedResetNotice, !notice.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "clock.badge.exclamationmark")
                        .font(.system(size: 13))
                        .foregroundColor(Color("Button_red"))
                        .padding(.top, 2)
                    Text(notice)
                        .font(.barlowRegular(size: 12))
                        .foregroundColor(Color("app_black"))
                    Spacer()
                    Button("Dismiss") {
                        cartViewModel.timeWantedResetNotice = nil
                    }
                    .font(.barlowBold(size: 12))
                    .foregroundColor(Color("Button_red"))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0))
                )
            }

            if let transferNotice = cartViewModel.transferBasketNotice, !transferNotice.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "arrow.triangle.swap")
                        .font(.system(size: 13))
                        .foregroundColor(Color("Button_red"))
                        .padding(.top, 2)
                    Text(transferNotice)
                        .font(.barlowRegular(size: 12))
                        .foregroundColor(Color("app_black"))
                    Spacer()
                    Button("Dismiss") {
                        cartViewModel.transferBasketNotice = nil
                    }
                    .font(.barlowBold(size: 12))
                    .foregroundColor(Color("Button_red"))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0))
                )
            }

            if let messages = activeBasket?.validationmessages, !messages.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(messages.enumerated()), id: \.offset) { _, msg in
                        if let text = msg.message, !text.isEmpty {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "info.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(Color("Button_red"))
                                    .padding(.top, 2)
                                Text(text)
                                    .font(.barlowRegular(size: 12))
                                    .foregroundColor(Color("app_black"))
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(red: 0xFD / 255.0, green: 0xF2 / 255.0, blue: 0xF4 / 255.0))
                )
            }
            
            // Applied Reward Card (Matching Snap 1)
            if let reward = cartManager.appliedReward {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "star")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(Color(red: 0x8C / 255.0, green: 0x6E / 255.0, blue: 0x25 / 255.0))
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text(reward.title)
                            .font(.barlowBold(size: 14.5))
                            .foregroundColor(Color("app_black"))
                        
                        Text(reward.subtitle)
                            .font(.barlowRegular(size: 12))
                            .foregroundColor(Color("text_gary"))
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            cartManager.removeReward()
                        }
                    }) {
                        Text("Remove")
                            .font(.barlowBold(size: 13))
                            .foregroundColor(Color("Button_red"))
                            .underline()
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(red: 0xFD / 255.0, green: 0xF7 / 255.0, blue: 0xE8 / 255.0))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color(red: 0xF2 / 255.0, green: 0xE4 / 255.0, blue: 0xC8 / 255.0), lineWidth: 1.0)
                        )
                )
            }
            
            Divider()
                .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
            
            // Collapsible Promo Section Header Row
            Button(action: {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isPromoExpanded.toggle()
                }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "tag")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Color("Button_red"))
                    
                    Text(cartManager.appliedReward != nil ? "Change offer or reward" : (appliedPromo != nil ? "Promo applied: \(appliedPromo!)" : "Add promo code or reward"))
                        .font(.barlowBold(size: 15))
                        .foregroundColor(Color("app_black"))
                    
                    Spacer()
                    
                    Image(systemName: isPromoExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color("app_black"))
                }
            }
            .buttonStyle(PlainButtonStyle())
            
            // Collapsible Promo View (Matches Snap)
            if isPromoExpanded {
                promoCollapsibleSection
            }
            
            Divider()
                .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
            
            // Subtotal, Discount & Tax Rows
            VStack(spacing: 8) {
                HStack {
                    Text("Subtotal")
                        .font(.barlowRegular(size: 14))
                        .foregroundColor(Color("app_black"))
                    Spacer()
                    Text(String(format: "$%.2f", subtotal))
                        .font(.barlowMedium(size: 14))
                        .foregroundColor(Color("app_black"))
                }
                
                if activeBasket != nil {
                    if serverDiscountAmount > 0 {
                        HStack {
                            Text("Discount")
                                .font(.barlowRegular(size: 14))
                                .foregroundColor(Color(red: 0x3E / 255.0, green: 0x59 / 255.0, blue: 0x18 / 255.0))
                            Spacer()
                            Text(String(format: "-$%.2f", serverDiscountAmount))
                                .font(.barlowMedium(size: 14))
                                .foregroundColor(Color(red: 0x3E / 255.0, green: 0x59 / 255.0, blue: 0x18 / 255.0))
                        }
                    }

                    if serverFeesAmount > 0 {
                        HStack {
                            Text("Fees")
                                .font(.barlowRegular(size: 14))
                                .foregroundColor(Color("app_black"))
                            Spacer()
                            Text(String(format: "$%.2f", serverFeesAmount))
                                .font(.barlowMedium(size: 14))
                                .foregroundColor(Color("app_black"))
                        }
                    }
                } else {
                    if rewardDiscount > 0, let reward = cartManager.appliedReward {
                        HStack {
                            Text("Reward (\(reward.title))")
                                .font(.barlowRegular(size: 14))
                                .foregroundColor(Color(red: 0x3E / 255.0, green: 0x59 / 255.0, blue: 0x18 / 255.0))
                            Spacer()
                            Text(String(format: "-$%.2f", reward.discount))
                                .font(.barlowMedium(size: 14))
                                .foregroundColor(Color(red: 0x3E / 255.0, green: 0x59 / 255.0, blue: 0x18 / 255.0))
                        }
                    }
                    
                    if appliedPromoDiscount > 0, let promo = appliedPromo {
                        HStack {
                            Text("Discount (\(promo))")
                                .font(.barlowRegular(size: 14))
                                .foregroundColor(Color(red: 0x3E / 255.0, green: 0x59 / 255.0, blue: 0x18 / 255.0))
                            Spacer()
                            Text(String(format: "-$%.2f", appliedPromoDiscount))
                                .font(.barlowMedium(size: 14))
                                .foregroundColor(Color(red: 0x3E / 255.0, green: 0x59 / 255.0, blue: 0x18 / 255.0))
                        }
                    }
                }
                
                HStack {
                    Text("Estimated tax")
                        .font(.barlowRegular(size: 14))
                        .foregroundColor(Color("app_black"))
                    Spacer()
                    Text(String(format: "$%.2f", estimatedTax))
                        .font(.barlowMedium(size: 14))
                        .foregroundColor(Color("app_black"))
                }
            }
            
            Divider()
                .background(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0))
            
            // Estimated Total Row
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Estimated total")
                        .font(.barlowBold(size: 15))
                        .foregroundColor(Color("app_black"))
                    
                    Text("before tip")
                        .font(.barlowRegular(size: 11.5))
                        .foregroundColor(Color("text_gary"))
                }
                
                Spacer()
                
                Text(String(format: "$%.2f", estimatedTotal))
                    .font(.oswaldBold(size: 20))
                    .foregroundColor(Color("app_black"))
            }
            
            // Rewards Points Earned Card
            HStack(spacing: 10) {
                Image(systemName: "star")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Color(red: 0x73 / 255.0, green: 0x2C / 255.0, blue: 0x1A / 255.0))
                
                Text("You'll earn about ")
                    .font(.barlowRegular(size: 12.5))
                    .foregroundColor(Color("app_black"))
                + Text("\(earnedRewardsPoints) pts")
                    .font(.barlowBold(size: 12.5))
                    .foregroundColor(Color("app_black"))
                + Text(" with MOD Rewards once this order is completed.")
                    .font(.barlowRegular(size: 12.5))
                    .foregroundColor(Color("app_black"))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0xF9 / 255.0, green: 0xF4 / 255.0, blue: 0xE3 / 255.0))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color(red: 0xEE / 255.0, green: 0xE2 / 255.0, blue: 0xC6 / 255.0), lineWidth: 1.0)
                    )
            )
            .padding(.top, 2)
            
            // Big Red CHECKOUT Button
            Button(action: {
                showCheckoutView = true
            }) {
                HStack(spacing: 6) {
                    Text("CHECKOUT")
                        .font(.oswaldBold(size: 16))
                        .tracking(0.8)
                    
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    Capsule()
                        .fill(Color("Button_red"))
                        .shadow(color: Color("Button_red").opacity(0.35), radius: 8, x: 0, y: 4)
                )
            }
            .buttonStyle(PlainButtonStyle())
            .padding(.top, 4)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.02), radius: 4, x: 0, y: 1)
        )
    }
    
    // MARK: - Collapsible Promo Section (Matches Snap)
    
    private var promoCollapsibleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // ENTER CODE + APPLY Row
            HStack(spacing: 10) {
                HStack {
                    TextField("ENTER CODE", text: $promoCodeInput)
                        .font(.oswaldMedium(size: 15))
                        .tracking(0.5)
                        .foregroundColor(Color("app_black"))
                        .autocapitalization(.allCharacters)
                        .disableAutocorrection(true)
                    
                    if !promoCodeInput.isEmpty {
                        Button(action: {
                            promoCodeInput = ""
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(Color("text_gary"))
                                .font(.system(size: 14))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color(red: 0xD8 / 255.0, green: 0xD1 / 255.0, blue: 0xC6 / 255.0), lineWidth: 1.2)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
                )
                
                // APPLY Button
                Button(action: {
                    applyTypedPromo()
                }) {
                    Text("APPLY")
                        .font(.oswaldBold(size: 14.5))
                        .tracking(0.8)
                        .foregroundColor(.white)
                        .padding(.horizontal, 22)
                        .frame(height: 48)
                        .background(
                            Capsule()
                                .fill(Color("app_black"))
                        )
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.top, 4)
            
            // "Eligible right now:"
            Text("Eligible right now:")
                .font(.barlowRegular(size: 13.5))
                .foregroundColor(Color("text_gary"))
                .padding(.top, 2)
            
            // Eligible Promo Pills (2x2 Grid matching snap)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(availablePromos) { promo in
                    let isSelected = appliedPromo == promo.code
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            if isSelected {
                                appliedPromo = nil
                                appliedPromoDiscount = 0.0
                            } else {
                                appliedPromo = promo.code
                                appliedPromoDiscount = promo.discount
                                promoCodeInput = promo.code
                            }
                        }
                    }) {
                        HStack(spacing: 6) {
                            Text(promo.code)
                                .font(.oswaldBold(size: 13.5))
                                .tracking(0.3)
                                .foregroundColor(Color("app_black"))
                            
                            Text("-\(String(format: "$%.2f", promo.discount))")
                                .font(.oswaldBold(size: 13.5))
                                .tracking(0.3)
                                .foregroundColor(Color(red: 0x3E / 255.0, green: 0x59 / 255.0, blue: 0x18 / 255.0))
                        }
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            Capsule()
                                .stroke(
                                    isSelected
                                        ? Color(red: 0x3E / 255.0, green: 0x59 / 255.0, blue: 0x18 / 255.0)
                                        : Color(red: 0xEE / 255.0, green: 0xE8 / 255.0, blue: 0xDC / 255.0),
                                    lineWidth: isSelected ? 1.5 : 1.2
                                )
                                .background(
                                    Capsule()
                                        .fill(isSelected ? Color(red: 0xF3 / 255.0, green: 0xF8 / 255.0, blue: 0xEE / 255.0) : Color.white)
                                )
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            
            // Footer: "One deal, coupon or points reward per order. See all offers"
            HStack(spacing: 0) {
                Text("One deal, coupon ")
                    .font(.barlowRegular(size: 12))
                    .foregroundColor(Color("text_gary"))
                + Text("or")
                    .font(.barlowItalic(size: 12))
                    .foregroundColor(Color("text_gary"))
                + Text(" points reward per order. ")
                    .font(.barlowRegular(size: 12))
                    .foregroundColor(Color("text_gary"))
                
                Button(action: {
                    showAllOffersSheet = true
                }) {
                    Text("See all offers")
                        .font(.barlowRegular(size: 12))
                        .foregroundColor(Color("Button_red"))
                        .underline()
                }
                .buttonStyle(PlainButtonStyle())
                
                Spacer()
            }
            .padding(.top, 4)
        }
    }
    
    // MARK: - Promo Action Helper
    
    private func applyTypedPromo() {
        let code = promoCodeInput.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else { return }
        
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            if let matched = availablePromos.first(where: { $0.code.uppercased() == code }) {
                appliedPromo = matched.code
                appliedPromoDiscount = matched.discount
            } else {
                appliedPromo = code
                appliedPromoDiscount = 3.99
            }
        }
    }
    
    // MARK: - Empty Cart State
    
    private var emptyCartState: some View {
        VStack(spacing: 16) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(Color(red: 0xF3 / 255.0, green: 0xEE / 255.0, blue: 0xE4 / 255.0))
                    .frame(width: 90, height: 90)
                
                Image(systemName: "cart")
                    .font(.system(size: 38, weight: .light))
                    .foregroundColor(Color("text_gary"))
            }
            
            Text("Your cart is empty")
                .font(.oswaldBold(size: 22))
                .foregroundColor(Color("app_black"))
            
            Text("Add pizzas, salads, sides, and drinks from our menu to get started.")
                .font(.barlowRegular(size: 14))
                .foregroundColor(Color("text_gary"))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            
            Button(action: {
                dismiss()
                NotificationCenter.default.post(name: .selectMenuTabWithCategory, object: nil)
            }) {
                Text("BROWSE MENU")
                    .font(.oswaldMedium(size: 15))
                    .tracking(0.8)
                    .foregroundColor(.white)
                    .padding(.horizontal, 28)
                    .frame(height: 46)
                    .background(
                        Capsule()
                            .fill(Color("Button_red"))
                            .shadow(color: Color("Button_red").opacity(0.3), radius: 6, x: 0, y: 3)
                    )
            }
            .buttonStyle(PlainButtonStyle())
            .padding(.top, 8)
            
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
    }
}
