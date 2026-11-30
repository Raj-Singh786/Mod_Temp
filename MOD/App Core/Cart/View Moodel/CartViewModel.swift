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

    /// Total item count derived from the sum of product quantities in `createdBasket`.
    var basketItemCount: Int {
        createdBasket?.products?.reduce(0) { $0 + ($1.quantity ?? 0) } ?? 0
    }

    /// Clears the persisted basket ID and resets in-memory basket state (for order submit or logout).
    func clearSavedBasket() {
        SavedBasketStore.shared.clearSavedBasket()
        createdBasket = nil
        addProductErrorMessage = nil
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
}
