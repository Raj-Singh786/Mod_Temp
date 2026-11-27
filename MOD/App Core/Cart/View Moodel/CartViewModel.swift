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

    // MARK: - Properties

    @Published var createdBasket: AddProductToBasketResponse?

    @Published var isAddingProductToBasket = false
    @Published var addProductErrorMessage: String?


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
