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
    
}
