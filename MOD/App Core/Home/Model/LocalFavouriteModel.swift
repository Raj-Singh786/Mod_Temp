//
//  LocalFavouriteModel.swift
//  MOD
//
//  Created by Rajpal singh on 27/11/26.
//

import Foundation

// MARK: - Local Favorites Response

struct LocalFavoritesResponse: Codable {
    let displayName: String?
    let imagePath: String?
    let products: [LocalFavoriteProduct]?

    enum CodingKeys: String, CodingKey {
        case displayName = "displayname"
        case imagePath = "imagepath"
        case products
    }
}

// MARK: - Local Favorite Product

struct LocalFavoriteProduct: Codable {
    let id: Int64?
    let chainProductId: Int64?
    let name: String?
    let description: String?
    let cost: Double?

    let baseCalories: String?
    let maxCalories: String?
    let caloriesSeparator: String?

    let displayId: String?

    let startHour: Int?
    let endHour: Int?

    let imageFileName: String?

    let maximumQuantity: String?
    let minimumQuantity: String?
    let maximumBasketQuantity: String?
    let minimumBasketQuantity: String?
    let quantityIncrement: String?

    let shortDescription: String?
    let source: String?
    let rank: Int?

    let metadata: [LocalFavoriteMetadata]?

    let alcoholStatus: String?

    let images: [LocalFavoriteImage]?

    let availability: LocalFavoriteAvailability?

    let unavailableHandoffModes: [String]?

    let menuItemLabels: [LocalFavoriteMenuItemLabel]?

    let hasConsolidatedQuantities: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case chainProductId = "chainproductid"
        case name
        case description
        case cost
        case baseCalories = "basecalories"
        case maxCalories = "maxcalories"
        case caloriesSeparator = "caloriesseparator"
        case displayId = "displayid"
        case startHour = "starthour"
        case endHour = "endhour"
        case imageFileName = "imagefilename"
        case maximumQuantity = "maximumquantity"
        case minimumQuantity = "minimumquantity"
        case maximumBasketQuantity = "maximumbasketquantity"
        case minimumBasketQuantity = "minimumbasketquantity"
        case quantityIncrement = "quantityincrement"
        case shortDescription = "shortdescription"
        case source
        case rank
        case metadata
        case alcoholStatus = "alcoholstatus"
        case images
        case availability
        case unavailableHandoffModes = "unavailablehandoffmodes"
        case menuItemLabels = "menuitemlabels"
        case hasConsolidatedQuantities = "hasconsolidatedquantities"
    }
}

// MARK: - Metadata

struct LocalFavoriteMetadata: Codable {
    let key: String?
    let value: String?
}

// MARK: - Product Image

struct LocalFavoriteImage: Codable {
    let groupName: String?
    let description: String?
    let isDefault: Bool?
    let fileName: String?
    let url: String?

    enum CodingKeys: String, CodingKey {
        case groupName = "groupname"
        case description
        case isDefault = "isdefault"
        case fileName = "filename"
        case url
    }
}

// MARK: - Product Availability

struct LocalFavoriteAvailability: Codable {
    let always: Bool?
    let now: Bool?
    let description: String?
    let startDate: String?
    let endDate: String?
    let times: [LocalFavoriteAvailabilityTime]?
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

// MARK: - Availability Time

struct LocalFavoriteAvailabilityTime: Codable {
    let from: LocalFavoriteDayTime?
    let to: LocalFavoriteDayTime?
}

// MARK: - Day and Time

struct LocalFavoriteDayTime: Codable {
    let day: String?
    let time: String?
}

// MARK: - Menu Item Label

struct LocalFavoriteMenuItemLabel: Codable {
    let name: String?
    let code: String?
    let images: [LocalFavoriteImage]?
}
