//
//  MenuModel.swift
//  MOD
//
//  Created by Rajpal singh on 23/11/26.
//


import Foundation

// MARK: - Main Menu Response

struct MenuResponse: Codable {
    let imagepath: String?
    let categories: [MenuCategories]?
    let singleusecategories: [MenuCategories]?
    let supportsdynamicpricing: Bool?
}

// MARK: - Category

struct MenuCategories: Codable {
    let id: Int64
    let name: String?
    let description: String?
    let metadata: [MenuMetadata]?
    let containsalcohol: Bool?
    let images: [MenuImage]?
    let products: [MenuProduct]?
}

// MARK: - Product

struct MenuProduct: Codable {
    let id: Int64
    let chainproductid: Int64?
    let name: String?
    let description: String?
    let cost: Double?
    let basecalories: String?
    let maxcalories: String?
    let caloriesseparator: String?
    let displayid: String?
    let starthour: Int?
    let endhour: Int?
    let imagefilename: String?
    let maximumquantity: String?
    let minimumquantity: String?
    let maximumbasketquantity: String?
    let minimumbasketquantity: String?
    let quantityincrement: String?
    let shortdescription: String?
    let metadata: [MenuMetadata]?
    let alcoholstatus: String?
    let menuitemlabels: [MenuItemLabel]?
    let images: [MenuImage]?
    let availability: MenuAvailability?
    let unavailablehandoffmodes: [String]?
    let tags: [MenuTag]?
    let hasconsolidatedquantities: Bool?
}

// MARK: - Metadata

struct MenuMetadata: Codable {
    let key: String?
    let value: String?
}

// MARK: - Images

struct MenuImage: Codable {
    let groupname: String?
    let description: String?
    let isdefault: Bool?
    let filename: String?
    let url: String?
}

// MARK: - Menu Item Labels

struct MenuItemLabel: Codable {
    let name: String?
    let code: String?
    let images: [MenuImage]?
}

// MARK: - Availability

struct MenuAvailability: Codable {
    let always: Bool?
    let now: Bool?
    let description: String?
    let startdate: String?
    let enddate: String?
    let times: [MenuAvailabilityTime]?
    let isdisabled: Bool?
}

struct MenuAvailabilityTime: Codable {
    let from: MenuAvailabilityDayTime?
    let to: MenuAvailabilityDayTime?
}

struct MenuAvailabilityDayTime: Codable {
    let day: String?
    let time: String?
}

// MARK: - Tags

struct MenuTag: Codable {
    let name: String?
    let description: String?
    let category: String?
}
