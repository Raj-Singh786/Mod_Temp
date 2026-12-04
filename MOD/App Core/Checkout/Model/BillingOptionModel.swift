//
//  BillingOptionModel.swift
//  MOD
//
//  Created by Rajpal singh on 04/12/26.
//

import Foundation

// MARK: - Retrieve All Billing Schemes Response

struct BillingOptionModel: Codable {
    let billingschemes: [BillingScheme]?
}

// MARK: - Billing Scheme

struct BillingScheme: Codable, Identifiable, Equatable {
    let id: Int64
    let name: String?
    let type: String?
    let cancheckbalance: Bool?
    let supportsfulladdresscollection: Bool?
    let supportssaveonfile: Bool?
    let supportstokens: Bool?
    let supportsolopay: Bool?
    let fields: [BillingSchemeField]?
    let accounts: [BillingAccount]?
    let billingsettings: [BillingSetting]?

    var displayName: String {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { return trimmed }
        return type?.capitalized ?? "Payment Method"
    }

    var activeAccounts: [BillingAccount] {
        (accounts ?? []).filter { $0.isdeactivated != true }
    }

    var requiresCvvRevalidation: Bool {
        (billingsettings ?? []).contains {
            $0.name?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "docvvrevalidation"
                && $0.value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "always"
        }
    }

    var systemIcon: String {
        switch (type ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "giftcard":
            return "giftcard"
        case "cash":
            return "banknote"
        case "payinstore":
            return "storefront"
        case "applepay":
            return "apple.logo"
        case "googlepay":
            return "g.circle"
        default:
            return "creditcard"
        }
    }
}

// MARK: - Billing Scheme Field

struct BillingSchemeField: Codable, Equatable {
    let name: String?
    let type: String?
    let label: String?
    let minlength: Int?
    let maxlength: Int?
    let isMandatory: Bool?
}

// MARK: - Billing Account

struct BillingAccount: Codable, Identifiable, Equatable {
    let accountid: Int64?
    let accountidstring: String?
    let accounttype: String?
    let cardtype: String?
    let cardsuffix: String?
    let description: String?
    let removable: Bool?
    let expiration: String?
    let balance: BillingAccountBalance?
    let isdefault: Bool?
    let isdeactivated: Bool?
    let cateringaccountid: String?

    var id: String {
        if let accountid { return String(accountid) }
        if let accountidstring, !accountidstring.isEmpty { return accountidstring }
        if let description, !description.isEmpty { return description }
        return "\(accounttype ?? "acct")-\(cardsuffix ?? "")"
    }

    var displayTitle: String {
        let base = (cardtype?.isEmpty == false ? cardtype : accounttype)
            ?? description
            ?? "Saved Account"
        if let suffix = cardsuffix, !suffix.isEmpty {
            return "\(base) •••• \(suffix)"
        }
        return base
    }
}

// MARK: - Billing Account Balance

struct BillingAccountBalance: Codable, Equatable {
    let balance: Double?
    let success: Bool?
    let message: String?
    let supportstip: Bool?
}

// MARK: - Billing Setting

struct BillingSetting: Codable, Equatable {
    let name: String?
    let value: String?
}
