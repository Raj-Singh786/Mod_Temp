//
//  CheckoutViewModel.swift
//  MOD
//
//  Created by Rajpal singh on 04/12/26.
//

import Foundation
import Combine

@MainActor
final class CheckoutViewModel: ObservableObject {

    static let shared = CheckoutViewModel()

    // MARK: - Published Properties

    @Published var billingSchemes: [BillingScheme] = []
    @Published var selectedBillingSchemeId: Int64?
    @Published var selectedBillingAccountId: Int64?

    @Published var isLoadingBillingSchemes = false
    @Published var billingSchemesErrorMessage: String?
    @Published private(set) var loadedBasketId: String?

    var selectedBillingScheme: BillingScheme? {
        guard let selectedBillingSchemeId else { return billingSchemes.first }
        return billingSchemes.first(where: { $0.id == selectedBillingSchemeId }) ?? billingSchemes.first
    }

    // MARK: - Retrieve All Billing Schemes & Accounts

    func fetchBillingSchemes(
        basketId: String,
        forceRefresh: Bool = false
    ) async {
        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            billingSchemesErrorMessage = "Invalid basket ID."
            return
        }

        guard !isLoadingBillingSchemes else { return }
        if !forceRefresh, loadedBasketId == trimmedBasketId, !billingSchemes.isEmpty {
            return
        }

        isLoadingBillingSchemes = true
        billingSchemesErrorMessage = nil

        defer {
            isLoadingBillingSchemes = false
        }

        do {
            let response = try await LSNetworkManager.shared.retriveBillingScheme(
                basketId: trimmedBasketId
            )

            guard !Task.isCancelled else { return }

            let schemes = response.billingschemes ?? []
            billingSchemes = schemes
            loadedBasketId = trimmedBasketId
            billingSchemesErrorMessage = nil
            syncDefaultSelection(from: schemes)

            LSLogger.info(
                """
                Billing Schemes Loaded:
                Basket ID: \(trimmedBasketId)
                Schemes Count: \(schemes.count)
                """
            )
        } catch is CancellationError {
            return
        } catch let error as LSNetworkError {
            billingSchemesErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Retrieve Billing Schemes API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
        } catch is URLError {
            billingSchemesErrorMessage = "Please check your internet connection."
            LSLogger.error("Retrieve Billing Schemes API Error: offline")
        } catch {
            billingSchemesErrorMessage = error.localizedDescription
            LSLogger.error("Retrieve Billing Schemes API Error: \(error.localizedDescription)")
        }
    }

    func selectScheme(_ scheme: BillingScheme) {
        selectedBillingSchemeId = scheme.id
        if let activeDefault = scheme.activeAccounts.first(where: { $0.isdefault == true }) ?? scheme.activeAccounts.first {
            selectedBillingAccountId = activeDefault.accountid
        } else {
            selectedBillingAccountId = nil
        }
    }

    func clearBillingSchemes() {
        billingSchemes = []
        selectedBillingSchemeId = nil
        selectedBillingAccountId = nil
        isLoadingBillingSchemes = false
        billingSchemesErrorMessage = nil
        loadedBasketId = nil
    }

    private func syncDefaultSelection(from schemes: [BillingScheme]) {
        guard !schemes.isEmpty else {
            selectedBillingSchemeId = nil
            selectedBillingAccountId = nil
            return
        }

        if let currentSchemeId = selectedBillingSchemeId,
           let existingScheme = schemes.first(where: { $0.id == currentSchemeId }) {
            if let currentAccountId = selectedBillingAccountId,
               existingScheme.activeAccounts.contains(where: { $0.accountid == currentAccountId }) {
                return
            }
            selectedBillingAccountId = (existingScheme.activeAccounts.first(where: { $0.isdefault == true }) ?? existingScheme.activeAccounts.first)?.accountid
            return
        }

        if let defaultScheme = schemes.first(where: { $0.activeAccounts.contains(where: { $0.isdefault == true }) }) ?? schemes.first {
            selectScheme(defaultScheme)
        }
    }
}
