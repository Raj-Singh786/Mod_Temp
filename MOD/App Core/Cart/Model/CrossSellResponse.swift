//
//  CrossSellResponse.swift
//  MOD
//

import Foundation

// MARK: - Retrieve Cross-Sell Items Response

struct CrossSellResponse: Codable {
    let groups: [CrossSellGroup]?
    let imagePath: String?

    enum CodingKeys: String, CodingKey {
        case groups
        case imagePath = "imagepath"
    }
}

struct CrossSellGroup: Codable, Identifiable {
    let title: String?
    let type: String?
    let items: [CrossSellItem]?

    var id: String {
        "\(type ?? "group")_\(title ?? "")"
    }
}

struct CrossSellItem: Codable, Identifiable {
    let id: Int64
    let name: String?
    let chainProductId: Int64?
    let description: String?
    let cost: String?
    let numericCost: Double?
    let baseCalories: String?
    let maxCalories: String?
    let caloriesSeparator: String?
    let displayId: Int64?
    let startHour: Int?
    let endHour: Int?
    let imageFilename: String?
    let maxQuantity: String?
    let minQuantity: String?
    let maximumQuantity: String?
    let minimumQuantity: String?
    let maximumBasketQuantity: String?
    let minimumBasketQuantity: String?
    let quantityIncrement: String?
    let shortDescription: String?
    let source: String?
    let metadata: [CrossSellMetadata]?
    let alcoholStatus: Int?
    let images: [CrossSellImage]?
    let availability: CrossSellAvailability?
    let unavailableHandoffModes: [String]?
    let menuItemLabels: [CrossSellMenuItemLabel]?
    let tags: [CrossSellTag]?
    let hasConsolidatedQuantities: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case chainProductId = "chainproductid"
        case description
        case cost
        case numericCost = "numericcost"
        case baseCalories = "basecalories"
        case maxCalories = "maxcalories"
        case caloriesSeparator = "caloriesseparator"
        case displayId = "displayid"
        case startHour = "starthour"
        case endHour = "endhour"
        case imageFilename = "imagefilename"
        case maxQuantity = "maxquantity"
        case minQuantity = "minquantity"
        case maximumQuantity = "maximumquantity"
        case minimumQuantity = "minimumquantity"
        case maximumBasketQuantity = "maximumbasketquantity"
        case minimumBasketQuantity = "minimumbasketquantity"
        case quantityIncrement = "quantityincrement"
        case shortDescription = "shortdescription"
        case source
        case metadata
        case alcoholStatus = "alcoholstatus"
        case images
        case availability
        case unavailableHandoffModes = "unavailablehandoffmodes"
        case menuItemLabels = "menuitemlabels"
        case tags
        case hasConsolidatedQuantities = "hasconsolidatedquantities"
    }

    var displayTitle: String {
        (name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            : "Item"
    }

    var displayDescription: String {
        let shortText = shortDescription?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !shortText.isEmpty { return shortText }
        return description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    var displayCostText: String {
        if let costText = cost?.trimmingCharacters(in: .whitespacesAndNewlines), !costText.isEmpty {
            return costText
        }
        if let numericCost {
            return String(format: "$%.2f", numericCost)
        }
        return ""
    }

    var requiresCustomizationForPrice: Bool {
        (numericCost ?? 0.0) <= 0.0
    }

    func resolvedImageURL(baseImagePath: String?) -> URL? {
        if let images, !images.isEmpty {
            let preferred = images.first(where: { $0.isDefault == true }) ?? images.first
            if let urlString = preferred?.url?.trimmingCharacters(in: .whitespacesAndNewlines),
               !urlString.isEmpty,
               let directURL = URL(string: urlString),
               directURL.scheme != nil {
                return directURL
            }
            if let filename = preferred?.filename,
               let built = Self.buildImageURL(basePath: baseImagePath, filename: filename) {
                return built
            }
        }
        if let imageFilename,
           let built = Self.buildImageURL(basePath: baseImagePath, filename: imageFilename) {
            return built
        }
        return nil
    }

    private static func buildImageURL(basePath: String?, filename: String) -> URL? {
        let trimmedFile = filename.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedFile.isEmpty else { return nil }
        if trimmedFile.lowercased().hasPrefix("http://") || trimmedFile.lowercased().hasPrefix("https://") {
            return URL(string: trimmedFile)
        }
        guard let base = basePath?.trimmingCharacters(in: .whitespacesAndNewlines), !base.isEmpty else {
            return nil
        }
        let cleanBase = base.hasSuffix("/") ? String(base.dropLast()) : base
        let cleanFile = trimmedFile.hasPrefix("/") ? String(trimmedFile.dropFirst()) : trimmedFile
        return URL(string: "\(cleanBase)/\(cleanFile)")
    }
}

struct CrossSellMetadata: Codable {
    let key: String?
    let value: String?
}

struct CrossSellImage: Codable {
    let groupName: String?
    let description: String?
    let isDefault: Bool?
    let filename: String?
    let url: String?

    enum CodingKeys: String, CodingKey {
        case groupName = "groupname"
        case description
        case isDefault = "isdefault"
        case filename
        case url
    }
}

struct CrossSellAvailability: Codable {
    let always: Bool?
    let now: Bool?
    let description: String?
    let startDate: String?
    let endDate: String?
    let times: [CrossSellAvailabilityTime]?
    let isDisabled: Bool?

    enum CodingKeys: String, CodingKey {
        case always
        case now
        case description
        case startDate = "startdate"
        case endDate = "enddate"
        case times
        case isDisabled = "isdisabled"
    }
}

struct CrossSellAvailabilityTime: Codable {
    let from: CrossSellDayTime?
    let to: CrossSellDayTime?
}

struct CrossSellDayTime: Codable {
    let day: String?
    let time: String?
}

struct CrossSellMenuItemLabel: Codable {
    let name: String?
    let code: String?
    let images: [CrossSellImage]?
}

struct CrossSellTag: Codable {
    let name: String?
    let description: String?
    let category: String?
}
