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

    @Published var refreshingBillingSchemeIds: Set<Int64> = []
    @Published var billingSchemeDetailErrorMessage: String?
    @Published var activeBillingSchemeDetail: BillingScheme?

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

    // MARK: - Retrieve Single Billing Scheme

    @discardableResult
    func fetchBillingScheme(
        basketId: String,
        billingSchemeId: Int64
    ) async -> BillingScheme? {
        let trimmedBasketId = basketId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBasketId.isEmpty else {
            billingSchemeDetailErrorMessage = "Invalid basket ID."
            return nil
        }

        guard billingSchemeId > 0 else {
            billingSchemeDetailErrorMessage = "Invalid billing scheme ID."
            return nil
        }

        guard !refreshingBillingSchemeIds.contains(billingSchemeId) else { return nil }

        refreshingBillingSchemeIds.insert(billingSchemeId)
        billingSchemeDetailErrorMessage = nil

        defer {
            refreshingBillingSchemeIds.remove(billingSchemeId)
        }

        do {
            let refreshedScheme = try await LSNetworkManager.shared.retrieveBillingScheme(
                basketId: trimmedBasketId,
                billingSchemeId: billingSchemeId
            )

            guard !Task.isCancelled else { return nil }

            activeBillingSchemeDetail = refreshedScheme
            billingSchemeDetailErrorMessage = nil

            if let existingIndex = billingSchemes.firstIndex(where: { $0.id == refreshedScheme.id }) {
                billingSchemes[existingIndex] = refreshedScheme
            } else {
                billingSchemes.append(refreshedScheme)
            }

            if selectedBillingSchemeId == refreshedScheme.id {
                let activeAccounts = refreshedScheme.activeAccounts
                if let currentAccountId = selectedBillingAccountId,
                   activeAccounts.contains(where: { $0.accountid == currentAccountId }) {
                    // Preserve the user's current active account selection
                } else {
                    selectedBillingAccountId = (
                        activeAccounts.first(where: { $0.isdefault == true }) ?? activeAccounts.first
                    )?.accountid
                }
            }

            LSLogger.info(
                """
                Billing Scheme Loaded:
                Basket ID: \(trimmedBasketId)
                Scheme ID: \(refreshedScheme.id)
                Name: \(refreshedScheme.displayName)
                Accounts: \(refreshedScheme.accounts?.count ?? 0)
                """
            )

            return refreshedScheme
        } catch is CancellationError {
            return nil
        } catch let error as LSNetworkError {
            billingSchemeDetailErrorMessage = error.customerDisplayMessage
            LSLogger.error(
                "Retrieve Billing Scheme API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
            )
            return nil
        } catch is URLError {
            billingSchemeDetailErrorMessage = "Please check your internet connection."
            LSLogger.error("Retrieve Billing Scheme API Error: offline")
            return nil
        } catch {
            billingSchemeDetailErrorMessage = error.localizedDescription
            LSLogger.error("Retrieve Billing Scheme API Error: \(error.localizedDescription)")
            return nil
        }
    }

    func selectScheme(_ scheme: BillingScheme) {
        selectedBillingSchemeId = scheme.id
        activeBillingSchemeDetail = scheme
        billingSchemeDetailErrorMessage = nil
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
        refreshingBillingSchemeIds.removeAll()
        billingSchemeDetailErrorMessage = nil
        activeBillingSchemeDetail = nil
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
