//
//  CartViewModel.swift
//  MOD
//
//  Created by Rajpal singh on 24/11/26.
//

import Foundation
import Combine

@MainActor
final class CartViewModel: ObservableObject {

    static let shared = CartViewModel()

    // MARK: - Properties

    @Published var createdBasket: AddProductToBasketResponse? {
        didSet {
            CartManager.shared.updateBasketBadgeCount(from: createdBasket)
        }
    }

    @Published var isAddingProductToBasket = false
    @Published var addProductErrorMessage: String?

    @Published var isRetrievingBasket = false
    @Published var retrieveBasketErrorMessage: String?

    @Published var updatingBasketProductIds: Set<Int64> = []
    @Published var updateProductErrorMessage: String?

    @Published var removingBasketProductIds: Set<Int64> = []
    @Published var removeProductErrorMessage: String?

    @Published var isUpdatingTimeWanted = false
    @Published var timeWantedErrorMessage: String?
    @Published var timeWantedResetNotice: String?

    @Published var pendingTimeWantedRequest: SetBasketTimeWantedRequest?
    @Published var pendingTimeWantedVendorId: Int64?

    @Published var crossSellResponse: CrossSellResponse?
    @Published var isLoadingCrossSell = false
    @Published var crossSellErrorMessage: String?
    @Published var addingCrossSellItemIds: Set<Int64> = []

    @Published var isTransferringBasket = false
    @Published var transferBasketErrorMessage: String?
    @Published var transferBasketNotice: String?

    var isUpdatingProductInBasket: Bool {
        !updatingBasketProductIds.isEmpty
    }

    var isRemovingProductFromBasket: Bool {
        !removingBasketProductIds.isEmpty
    }

    /// Total item count derived from the sum of product quantities in `createdBasket`.
    var basketItemCount: Int {
        createdBasket?.products?.reduce(0) { $0 + ($1.quantity ?? 0) } ?? 0
    }

    /// Returns `(basketId, vendorId)` when there is an active non-empty basket (or unhydrated saved basket).
    var activeTransferableBasket: (id: String, vendorId: Int64)? {
        if let basket = createdBasket {
            let trimmedId = basket.id?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmedId.isEmpty,
                  let vendorId = basket.vendorid, vendorId > 0,
                  !(basket.products ?? []).isEmpty else {
                return nil
            }
            return (trimmedId, vendorId)
        }

        if let record = SavedBasketStore.shared.loadRecord(),
           let validId = SavedBasketStore.shared.validBasketId(for: record.vendorId) {
            return (validId, record.vendorId)
        }
        return nil
    }

    /// Clears the persisted basket ID and resets in-memory basket state (for order submit or logout).
    func clearSavedBasket() {
        SavedBasketStore.shared.clearSavedBasket()
        createdBasket = nil
        addProductErrorMessage = nil
        retrieveBasketErrorMessage = nil
        updateProductErrorMessage = nil
        updatingBasketProductIds.removeAll()
        removeProductErrorMessage = nil
        removingBasketProductIds.removeAll()
        isUpdatingTimeWanted = false
        timeWantedErrorMessage = nil
        timeWantedResetNotice = nil
        pendingTimeWantedRequest = nil
        pendingTimeWantedVendorId = nil
        crossSellResponse = nil
        isLoadingCrossSell = false
        crossSellErrorMessage = nil
        addingCrossSellItemIds.removeAll()
        isTransferringBasket = false
        transferBasketErrorMessage = nil
        transferBasketNotice = nil
        CheckoutViewModel.shared.clearBillingSchemes()
    }


    // MARK: - Add Product To Basket API

    func addProductToBasket(
        basketId: String,
        request: AddProductToBasketRequest
    ) async {

        guard !isAddingProductToBasket else { return }

        let trimmedBasketId = basketId.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !trimmedBasketId.isEmpty else {
            addProductErrorMessage = "Invalid basket ID."
            return
        }

        guard request.productId > 0, request.quantity > 0 else {
            addProductErrorMessage = "Invalid product ID or quantity."
            return
        }

        isAddingProductToBasket = true
        addProductErrorMessage = nil

        defer {
            isAddingProductToBasket = false
        }

        do {

            let response: AddProductToBasketResponse =
                try await LSNetworkManager.shared.post(
                    LSAPIEndpoints.addProductToBasket(
                        basketId: trimmedBasketId
                    ),
                    body: request,
                    parameters: nil,
                    apiType: .olo
                )

            guard !Task.isCancelled else { return }

            // Store updated basket response
            createdBasket = response

            addProductErrorMessage = nil

        } catch is CancellationError {

            return

        } catch let error as LSNetworkError {

            addProductErrorMessage = error.customerDisplayMessage

        } catch is URLError {

            addProductErrorMessage = "Please check your internet connection."

        } catch {

            addProductErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Retrieve Basket API

    /// Fetches the latest server state for `basketId` and updates `createdBasket`.
    /// When `clearIfInvalid` is true and the server reports the basket no longer exists
    /// (expired or already submitted), the saved basket record is discarded cleanly.
    func retrieveBasket(
        basketId: String,
        clearIfInvalid: Bool = true
    ) async {
        guard !isRetrievingBasket else { return }

        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            retrieveBasketErrorMessage = "Invalid basket ID."
            return
        }

        isRetrievingBasket = true
        retrieveBasketErrorMessage = nil

        defer {
            isRetrievingBasket = false
        }

        do {
            let response: CreateBasketResponse =
                try await LSNetworkManager.shared.get(
                    LSAPIEndpoints.retrieveBasket(basketId: trimmedBasketId),
                    parameters: nil,
                    apiType: .olo
                )

            guard !Task.isCancelled else { return }

            createdBasket = response
            retrieveBasketErrorMessage = nil

            LSLogger.info(
                """
                Basket Retrieved Successfully:
                Basket ID: \(response.id ?? "N/A")
                Vendor ID: \(response.vendorid.map(String.init) ?? "N/A")
                Products: \(response.products?.count ?? 0)
                Total: \(response.total ?? 0)
                """
            )
        } catch is CancellationError {
            return
        } catch let error as LSNetworkError {
            if clearIfInvalid, isBasketUnavailableError(error) {
                clearSavedBasket()
                CartManager.shared.clearCart()
            }
            retrieveBasketErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Retrieve Basket API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
        } catch is URLError {
            retrieveBasketErrorMessage = "Please check your internet connection."
            LSLogger.error("Retrieve Basket API Error: offline")
        } catch {
            retrieveBasketErrorMessage = error.localizedDescription
            LSLogger.error("Retrieve Basket API Error: \(error.localizedDescription)")
        }
    }

    /// Restores the persisted basket from `SavedBasketStore` on app launch if one is still valid.
    func restoreSavedBasketIfNeeded() async {
        guard createdBasket == nil, !isRetrievingBasket else { return }
        guard let record = SavedBasketStore.shared.loadRecord(),
              let validId = SavedBasketStore.shared.validBasketId(for: record.vendorId) else {
            return
        }

        await retrieveBasket(basketId: validId, clearIfInvalid: true)
    }

    private func isBasketUnavailableError(_ error: LSNetworkError) -> Bool {
        guard let statusCode = error.statusCode else { return false }
        // OLO returns 404 or 400 when a basket has expired or already been converted to an order.
        return statusCode == 404 || statusCode == 410 || (statusCode == 400 && error.oloErrorNumber != nil)
    }

    // MARK: - Update Single Product In Basket API

    func updateProductInBasket(
        basketId: String,
        basketProductId: Int64,
        request: UpdateProductInBasketRequest
    ) async {
        guard !updatingBasketProductIds.contains(basketProductId) else { return }

        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            updateProductErrorMessage = "Invalid basket ID."
            return
        }

        guard basketProductId > 0, request.productId > 0, request.quantity > 0 else {
            updateProductErrorMessage = "Invalid product or quantity."
            return
        }

        updatingBasketProductIds.insert(basketProductId)
        updateProductErrorMessage = nil

        defer {
            updatingBasketProductIds.remove(basketProductId)
        }

        do {
            let response: CreateBasketResponse =
                try await LSNetworkManager.shared.put(
                    LSAPIEndpoints.updateProductInBasket(
                        basketId: trimmedBasketId,
                        basketProductId: basketProductId
                    ),
                    body: request,
                    parameters: nil,
                    apiType: .olo
                )

            guard !Task.isCancelled else { return }

            createdBasket = response
            updateProductErrorMessage = nil

            LSLogger.info(
                """
                Basket Product Updated Successfully:
                Basket ID: \(response.id ?? "N/A")
                Basket Product ID: \(basketProductId)
                Quantity: \(request.quantity)
                Total: \(response.total ?? 0)
                """
            )
        } catch is CancellationError {
            return
        } catch let error as LSNetworkError {
            updateProductErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Update Basket Product API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
        } catch is URLError {
            updateProductErrorMessage = "Please check your internet connection."
            LSLogger.error("Update Basket Product API Error: offline")
        } catch {
            updateProductErrorMessage = error.localizedDescription
            LSLogger.error("Update Basket Product API Error: \(error.localizedDescription)")
        }
    }

    // MARK: - Remove Single Product From Basket API

    func removeProductFromBasket(
        basketId: String,
        basketProductId: Int64
    ) async {
        guard !removingBasketProductIds.contains(basketProductId),
              !updatingBasketProductIds.contains(basketProductId) else { return }

        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            removeProductErrorMessage = "Invalid basket ID."
            return
        }

        guard basketProductId > 0 else {
            removeProductErrorMessage = "Invalid basket product ID."
            return
        }

        removingBasketProductIds.insert(basketProductId)
        removeProductErrorMessage = nil

        defer {
            removingBasketProductIds.remove(basketProductId)
        }

        do {
            let response: CreateBasketResponse =
                try await LSNetworkManager.shared.delete(
                    LSAPIEndpoints.removeProductFromBasket(
                        basketId: trimmedBasketId,
                        basketProductId: basketProductId
                    ),
                    parameters: nil,
                    apiType: .olo
                )

            guard !Task.isCancelled else { return }

            createdBasket = response
            removeProductErrorMessage = nil

            LSLogger.info(
                """
                Basket Product Removed Successfully:
                Basket ID: \(response.id ?? "N/A")
                Removed Basket Product ID: \(basketProductId)
                Remaining Products: \(response.products?.count ?? 0)
                Total: \(response.total ?? 0)
                """
            )
        } catch is CancellationError {
            return
        } catch let error as LSNetworkError {
            removeProductErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Remove Basket Product API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
        } catch is URLError {
            removeProductErrorMessage = "Please check your internet connection."
            LSLogger.error("Remove Basket Product API Error: offline")
        } catch {
            removeProductErrorMessage = error.localizedDescription
            LSLogger.error("Remove Basket Product API Error: \(error.localizedDescription)")
        }
    }

    // MARK: - Set / Reset Time Wanted API

    func setTimeWanted(
        basketId: String,
        request: SetBasketTimeWantedRequest
    ) async {
        guard !isUpdatingTimeWanted else { return }

        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            timeWantedErrorMessage = "Invalid basket ID."
            return
        }

        isUpdatingTimeWanted = true
        timeWantedErrorMessage = nil
        timeWantedResetNotice = nil

        defer {
            isUpdatingTimeWanted = false
        }

        do {
            let response: CreateBasketResponse =
                try await LSNetworkManager.shared.put(
                    LSAPIEndpoints.timeWanted(basketId: trimmedBasketId),
                    body: request,
                    parameters: nil,
                    apiType: .olo
                )

            guard !Task.isCancelled else { return }

            createdBasket = response
            timeWantedErrorMessage = nil
            pendingTimeWantedRequest = nil
            pendingTimeWantedVendorId = nil

            let returnedTime = response.timewanted?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !request.isManualFire && returnedTime.isEmpty {
                timeWantedResetNotice = "Your selected time is no longer available due to preparation time. Time mode was switched to ASAP."
            }

            LSLogger.info(
                """
                Basket Time Wanted Updated:
                Basket ID: \(response.id ?? "N/A")
                Time Mode: \(response.timemode ?? "N/A")
                Time Wanted: \(response.timewanted ?? "ASAP")
                """
            )
        } catch is CancellationError {
            return
        } catch let error as LSNetworkError {
            timeWantedErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Set Time Wanted API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
        } catch is URLError {
            timeWantedErrorMessage = "Please check your internet connection."
            LSLogger.error("Set Time Wanted API Error: offline")
        } catch {
            timeWantedErrorMessage = error.localizedDescription
            LSLogger.error("Set Time Wanted API Error: \(error.localizedDescription)")
        }
    }

    func setTimeModeToASAP(basketId: String) async {
        guard !isUpdatingTimeWanted else { return }

        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            timeWantedErrorMessage = "Invalid basket ID."
            return
        }

        isUpdatingTimeWanted = true
        timeWantedErrorMessage = nil
        timeWantedResetNotice = nil

        defer {
            isUpdatingTimeWanted = false
        }

        do {
            let response: CreateBasketResponse =
                try await LSNetworkManager.shared.delete(
                    LSAPIEndpoints.timeWanted(basketId: trimmedBasketId),
                    parameters: nil,
                    apiType: .olo
                )

            guard !Task.isCancelled else { return }

            createdBasket = response
            timeWantedErrorMessage = nil
            pendingTimeWantedRequest = nil
            pendingTimeWantedVendorId = nil

            LSLogger.info(
                """
                Basket Time Mode Reset to ASAP:
                Basket ID: \(response.id ?? "N/A")
                Time Mode: \(response.timemode ?? "asap")
                """
            )
        } catch is CancellationError {
            return
        } catch let error as LSNetworkError {
            timeWantedErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Delete Time Wanted API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
        } catch is URLError {
            timeWantedErrorMessage = "Please check your internet connection."
            LSLogger.error("Delete Time Wanted API Error: offline")
        } catch {
            timeWantedErrorMessage = error.localizedDescription
            LSLogger.error("Delete Time Wanted API Error: \(error.localizedDescription)")
        }
    }

    // MARK: - Schedule Conversion & Sync Helpers

    static func buildScheduledTimeWantedRequest(
        dayTitle: String,
        timeString: String,
        timeZone: TimeZone,
        referenceDate: Date = Date()
    ) -> SetBasketTimeWantedRequest? {
        let trimmedTime = timeString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTime.isEmpty else { return nil }

        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")
        timeFormatter.calendar = Calendar(identifier: .gregorian)
        timeFormatter.timeZone = timeZone
        timeFormatter.dateFormat = "h:mm a"

        guard let parsedTime = timeFormatter.date(from: trimmedTime) else { return nil }

        let targetDayDate = AppTimeManager.shared.dateForScheduleDayTitle(
            dayTitle,
            referenceDate: referenceDate,
            in: timeZone
        )

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        let dateComponents = calendar.dateComponents([.year, .month, .day], from: targetDayDate)
        let timeComponents = calendar.dateComponents([.hour, .minute], from: parsedTime)

        guard let year = dateComponents.year,
              let month = dateComponents.month,
              let day = dateComponents.day,
              let hour = timeComponents.hour,
              let minute = timeComponents.minute else {
            return nil
        }

        return .scheduled(year: year, month: month, day: day, hour: hour, minute: minute)
    }

    static func orderSetupWhenText(
        for basket: CreateBasketResponse?,
        storeTimeZone: TimeZone,
        referenceDate: Date = Date()
    ) -> String {
        guard let basket else { return "ASAP · ~15 min" }

        if let rawTimeWanted = basket.timewanted?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawTimeWanted.isEmpty,
           let parsedDate = AppTimeManager.shared.parseCalendarDateTime(rawTimeWanted, in: storeTimeZone) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = storeTimeZone

            let dayTitle: String
            if calendar.isDate(parsedDate, inSameDayAs: referenceDate) {
                dayTitle = "Today"
            } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: referenceDate),
                      calendar.isDate(parsedDate, inSameDayAs: tomorrow) {
                dayTitle = "Tomorrow"
            } else {
                let dayFormatter = DateFormatter()
                dayFormatter.calendar = calendar
                dayFormatter.timeZone = storeTimeZone
                dayFormatter.locale = Locale(identifier: "en_US")
                dayFormatter.dateFormat = "EEE M/d"
                dayTitle = dayFormatter.string(from: parsedDate)
            }

            let timeFormatter = DateFormatter()
            timeFormatter.calendar = calendar
            timeFormatter.timeZone = storeTimeZone
            timeFormatter.locale = Locale(identifier: "en_US")
            timeFormatter.dateFormat = "h:mm a"

            return "\(dayTitle) · \(timeFormatter.string(from: parsedDate))"
        }

        if let mins = basket.leadtimeestimateminutes, mins > 0 {
            return "ASAP · ~\(mins) min"
        }
        return "ASAP · ~15 min"
    }

    func syncWhenSelection(
        storeIdString: String,
        storeName: String,
        whenText: String
    ) async {
        let trimmedStoreId = storeIdString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let vendorId = Int64(trimmedStoreId), vendorId > 0 else { return }

        let matchedTZId = HomeViewModel.shared.nearbyResturants
            .first(where: { Int64($0.id ?? 0) == vendorId })?.timezone
        let storeTimeZone = AppTimeManager.shared.resolveTimeZone(
            identifier: matchedTZId,
            storeName: storeName
        )

        let existingBasketId: String? = {
            if let currentId = createdBasket?.id?.trimmingCharacters(in: .whitespacesAndNewlines),
               !currentId.isEmpty,
               createdBasket?.vendorid == vendorId {
                return currentId
            }
            return SavedBasketStore.shared.validBasketId(for: vendorId)
        }()

        let lowerWhen = whenText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lowerWhen.hasPrefix("asap") {
            pendingTimeWantedRequest = nil
            pendingTimeWantedVendorId = nil
            if let existingBasketId {
                await setTimeModeToASAP(basketId: existingBasketId)
            }
            return
        }

        let parts = whenText.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard parts.count >= 2,
              let scheduledRequest = Self.buildScheduledTimeWantedRequest(
                dayTitle: parts[0],
                timeString: parts[1],
                timeZone: storeTimeZone
              ) else {
            return
        }

        if let existingBasketId {
            await setTimeWanted(basketId: existingBasketId, request: scheduledRequest)
        } else {
            pendingTimeWantedRequest = scheduledRequest
            pendingTimeWantedVendorId = vendorId
        }
    }

    // MARK: - Retrieve Cross-Sell Items API

    func retrieveCrossSellItems(basketId: String) async {
        guard !isLoadingCrossSell else { return }

        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            crossSellErrorMessage = "Invalid basket ID."
            return
        }

        isLoadingCrossSell = true
        crossSellErrorMessage = nil

        defer {
            isLoadingCrossSell = false
        }

        do {
            let response: CrossSellResponse =
                try await LSNetworkManager.shared.get(
                    LSAPIEndpoints.retrieveCrossSellItems(basketId: trimmedBasketId),
                    parameters: nil,
                    apiType: .olo
                )

            guard !Task.isCancelled else { return }

            crossSellResponse = response
            crossSellErrorMessage = nil

            let itemCount = response.groups?.reduce(0) { $0 + ($1.items?.count ?? 0) } ?? 0
            LSLogger.info(
                """
                Cross-Sell Items Loaded:
                Basket ID: \(trimmedBasketId)
                Groups: \(response.groups?.count ?? 0)
                Items: \(itemCount)
                """
            )
        } catch is CancellationError {
            return
        } catch let error as LSNetworkError {
            crossSellErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Retrieve Cross-Sell API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
        } catch is URLError {
            crossSellErrorMessage = "Please check your internet connection."
            LSLogger.error("Retrieve Cross-Sell API Error: offline")
        } catch {
            crossSellErrorMessage = error.localizedDescription
            LSLogger.error("Retrieve Cross-Sell API Error: \(error.localizedDescription)")
        }
    }

    /// Returns flattened visible cross-sell items filtered by availability and current handoff mode.
    func visibleCrossSellItems(
        for deliveryMode: String?
    ) -> [(groupTitle: String?, item: CrossSellItem, imageURL: URL?)] {
        guard let response = crossSellResponse,
              let groups = response.groups else { return [] }

        let baseImagePath = response.imagePath
        let normalizedMode = deliveryMode?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var seenItemIds = Set<Int64>()
        var results: [(groupTitle: String?, item: CrossSellItem, imageURL: URL?)] = []

        for group in groups {
            let groupTitle = group.title?.trimmingCharacters(in: .whitespacesAndNewlines)
            for item in group.items ?? [] {
                guard item.availability?.isDisabled != true else { continue }
                let trimmedName = item.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !trimmedName.isEmpty else { continue }

                if let normalizedMode, !normalizedMode.isEmpty,
                   let blocked = item.unavailableHandoffModes,
                   blocked.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedMode }) {
                    continue
                }

                if seenItemIds.insert(item.id).inserted {
                    let imgURL = item.resolvedImageURL(baseImagePath: baseImagePath)
                    results.append((groupTitle: groupTitle, item: item, imageURL: imgURL))
                }
            }
        }

        return results
    }

    func addCrossSellItemToBasket(
        basketId: String,
        item: CrossSellItem
    ) async {
        guard !addingCrossSellItemIds.contains(item.id) else { return }

        addingCrossSellItemIds.insert(item.id)
        defer {
            addingCrossSellItemIds.remove(item.id)
        }

        let trimmedSource = item.source?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasSource = trimmedSource?.isEmpty == false

        // Per OLO Personalization docs, if `source` is provided (e.g. "smart-cross-sell-product"),
        // omit `isupsell` so OLO preserves that source instead of overwriting with legacy "cross-sell-product".
        let request = AddProductToBasketRequest(
            productId: item.id,
            quantity: 1,
            options: "",
            isUpsell: hasSource ? nil : true,
            source: hasSource ? trimmedSource : nil
        )

        await addProductToBasket(basketId: basketId, request: request)

        if addProductErrorMessage == nil {
            await retrieveCrossSellItems(basketId: basketId)
        }
    }

    // MARK: - Transfer Basket To Different Restaurant API

    @discardableResult
    func transferBasket(
        basketId: String,
        toVendorId: Int64
    ) async -> TransferBasketResponse? {
        guard !isTransferringBasket else { return nil }

        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            transferBasketErrorMessage = "Invalid basket ID."
            return nil
        }

        guard toVendorId > 0 else {
            transferBasketErrorMessage = "Invalid destination restaurant."
            return nil
        }

        isTransferringBasket = true
        transferBasketErrorMessage = nil
        transferBasketNotice = nil

        defer {
            isTransferringBasket = false
        }

        do {
            let request = TransferBasketRequest(vendorId: toVendorId)
            let response: TransferBasketResponse =
                try await LSNetworkManager.shared.post(
                    LSAPIEndpoints.transferBasket(basketId: trimmedBasketId),
                    body: request,
                    parameters: nil,
                    apiType: .olo
                )

            guard !Task.isCancelled else { return nil }

            let transferredBasket = response.basket
            let resolvedBasketId = transferredBasket?.id?.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalBasketId = (resolvedBasketId?.isEmpty == false) ? resolvedBasketId! : trimmedBasketId
            let finalVendorId = transferredBasket?.vendorid ?? toVendorId

            SavedBasketStore.shared.saveBasket(id: finalBasketId, vendorId: finalVendorId)
            crossSellResponse = nil
            createdBasket = transferredBasket
            transferBasketErrorMessage = nil
            pendingTimeWantedRequest = nil
            pendingTimeWantedVendorId = nil

            var noticeParts: [String] = []
            let droppedItems = (response.itemsNotTransferred ?? [])
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if !droppedItems.isEmpty {
                noticeParts.append("Not available at this store: \(droppedItems.joined(separator: ", ")).")
            }
            if response.handoffModeApplied == false {
                noticeParts.append("Handoff mode reset to the store default.")
            }
            if response.deliveryAddressApplied == false {
                noticeParts.append("Delivery address could not be applied to this store.")
            }
            if response.timeWantedApplied == false {
                noticeParts.append("Selected time is unavailable at this store and was reset.")
            }
            transferBasketNotice = noticeParts.isEmpty ? nil : noticeParts.joined(separator: " ")

            LSLogger.info(
                """
                Basket Transferred Successfully:
                Basket ID: \(finalBasketId)
                New Vendor ID: \(finalVendorId)
                Subtotal: \(transferredBasket?.subtotal ?? 0)
                Total: \(transferredBasket?.total ?? 0)
                Items Not Transferred: \(droppedItems.count)
                """
            )

            if transferredBasket?.isupsellenabled != false,
               !(transferredBasket?.products ?? []).isEmpty {
                await retrieveCrossSellItems(basketId: finalBasketId)
            }

            return response
        } catch is CancellationError {
            return nil
        } catch let error as LSNetworkError {
            transferBasketErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Transfer Basket API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
            return nil
        } catch is URLError {
            transferBasketErrorMessage = "Please check your internet connection."
            LSLogger.error("Transfer Basket API Error: offline")
            return nil
        } catch {
            transferBasketErrorMessage = error.localizedDescription
            LSLogger.error("Transfer Basket API Error: \(error.localizedDescription)")
            return nil
        }
    }
    
}
