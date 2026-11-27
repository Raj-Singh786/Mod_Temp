//
//  ViewModel.swift
//  MOD
//
//  Created by Rajpal singh on 25/11/26.
//

import SwiftUI
import Combine


@MainActor
final class MenuViewModel: ObservableObject {
    @Published var productModifiers: ProductModifiersResponse?
    @Published var isModifierLoading = false
    @Published var modifierErrorMessage: String?
    @Published var modifierProductID: String?
    
    
    
    // MARK: - Basket Properties

    @Published var createdBasket: CreateBasketResponse?
    @Published var isCreatingBasket = false
    @Published var basketErrorMessage: String?
    
    
    // MARK: - Fetch Product Modifiers

    func fetchModifiers(
        for productId: String,
        deliveryMode: RestaurantDeliveryMode
    ) async {

        guard !isModifierLoading else { return }

        let trimmedId = productId.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !trimmedId.isEmpty else {
            modifierErrorMessage = "Invalid product."
            return
        }

        isModifierLoading = true
        modifierErrorMessage = nil

        defer {
            isModifierLoading = false
        }

        do {

            // MARK: - Query Parameters

            let parameters: [String: String] = [
                "deliverymode": deliveryMode.rawValue
            ]

            // MARK: - API Call

            let response: ProductModifiersResponse =
                try await LSNetworkManager.shared.get(
                    LSAPIEndpoints.getModifierForProduct(
                        for: trimmedId
                    ),
                    parameters: parameters,
                    apiType: .olo,
                    requiresAuth: false
                )

            // Ignore result if request was cancelled

            guard !Task.isCancelled else { return }

            // MARK: - Store Response

            productModifiers = response
            modifierProductID = trimmedId

            let optionGroupCount = response.optionGroups?.count ?? 0

            let optionCount = response.optionGroups?.reduce(0) {
                $0 + ($1.options?.count ?? 0)
            } ?? 0

            LSLogger.info(
                """
                Modifiers loaded:
                Product ID: \(trimmedId)
                Delivery Mode: \(deliveryMode.rawValue)
                Option Groups: \(optionGroupCount)
                Options: \(optionCount)
                """
            )

        } catch is CancellationError {

            return

        } catch {

            if let networkError = error as? LSNetworkError {

                modifierErrorMessage = networkError.customerDisplayMessage

                LSLogger.error(
                    """
                    Modifier API Error:
                    Status: \(networkError.statusCode.map(String.init) ?? "n/a")
                    OLO Error Number: \(networkError.oloErrorNumber.map(String.init) ?? "none")
                    """
                )

            } else if let urlError = error as? URLError,
                      urlError.code == .notConnectedToInternet {

                modifierErrorMessage = "No internet connection."

                LSLogger.error("Modifier API Error: offline")

            } else {

                modifierErrorMessage = error.localizedDescription

                LSLogger.error(
                    "Modifier API Error: \(error.localizedDescription)"
                )
            }
        }
    }
    
    
    
    // MARK: - Create Basket

    func createBasket(for vendorId: Int64) async {

        guard !isCreatingBasket else { return }

        guard vendorId > 0 else {
            basketErrorMessage = "Invalid restaurant ID."
            return
        }

        isCreatingBasket = true
        basketErrorMessage = nil

        defer {
            isCreatingBasket = false
        }

        do {

            // MARK: - Request Body

            let requestBody = CreateBasketRequest(
                vendorid: vendorId
            )

            // MARK: - API Call

            let response: CreateBasketResponse =
                try await LSNetworkManager.shared.post(
                    LSAPIEndpoints.createBasket(),
                    body: requestBody,
                    parameters: nil,
                    apiType: .olo
                )

            // Ignore result if task was cancelled

            guard !Task.isCancelled else { return }

            // MARK: - Store Response

            createdBasket = response

            LSLogger.info(
                """
                Basket Created Successfully:
                Basket ID: \(response.id ?? "N/A")
                Vendor ID: \(response.vendorid.map(String.init) ?? "N/A")
                Delivery Mode: \(response.deliverymode ?? "N/A")
                Subtotal: \(response.subtotal ?? 0)
                Total: \(response.total ?? 0)
                """
            )

        } catch is CancellationError {

            return

        } catch {

            if let networkError = error as? LSNetworkError {

                basketErrorMessage = networkError.customerDisplayMessage

                LSLogger.error(
                    """
                    Create Basket API Error:
                    Status: \(networkError.statusCode.map(String.init) ?? "n/a")
                    OLO Error Number: \(networkError.oloErrorNumber.map(String.init) ?? "none")
                    """
                )

            } else if let urlError = error as? URLError,
                      urlError.code == .notConnectedToInternet {

                basketErrorMessage = "No internet connection."

                LSLogger.error("Create Basket API Error: offline")

            } else {

                basketErrorMessage = error.localizedDescription

                LSLogger.error(
                    "Create Basket API Error: \(error.localizedDescription)"
                )
            }
        }
    }

    
    
    
    
    

    
}
