//
//  NearByResturentsModel.swift
//  MOD
//
//  Created by Rajpal singh on 23/11/26.
//

import Foundation

// MARK: - NearBy Resturent Model
struct NearByResturentsModel: Codable {
    var restaurants: [Restaurant]?

    enum CodingKeys: String, CodingKey {
        case restaurants = "restaurants"
    }
}

// MARK: - Restaurant
struct Restaurant: Codable {
    var id: Int?
    var name: String?
    var brand: String?
    var storename: String?
    var telephone: String?
    var streetaddress: String?
    var streetaddress2: String?
    var crossstreet: String?
    var city: String?
    var contextualpricing: Contextualpricing?
    var state: String?
    var zip: String?
    var country: String?
    var latitude: Double?
    var longitude: Double?
    var locationid: String?
    var timezone: String?
    var utcoffset: Int?
    var url: String?
    var mobileurl: String?
    var distance: Double?
    var extref: String?
    var advanceonly: Bool?
    var advanceorderdays: Int?
    var allowstaxexemption: Bool?
    var iscatering: Bool?
    var taxexemptionaccountmanagementenabled: Bool?
    var supportscoupons: Bool?
    var supportsloyalty: Bool?
    var supportsforyou: Bool?
    var supportslocalfavorites: Bool?
    var supportedcardtypes: String?
    var supportsmanualfire: Bool?
    var candeliver: Bool?
    var canpickup: Bool?
    var supportscurbside: Bool?
    var supportsdispatch: Bool?
    var supportsdinein: Bool?
    var hasolopass: Bool?
    var deliveryarea: String?
    var minimumdeliveryorder: Double?
    var maximumdeliveryorder: Double?
    var minimumpickuporder: Double?
    var maximumpayinstoreorder: Double?
    var deliveryfee: Double?
    var deliveryfeetiers: [Deliveryfeetier]?
    var supportstip: Bool?
    var supportsspecialinstructions: Bool?
    var specialinstructionsmaxlength: Int?
    var supportsguestordering: Bool?
    var requiresphonenumber: Bool?
    var supportsonlineordering: Bool?
    var supportsnationalmenu: Bool?
    var supportsfeedback: Bool?
    var supportssplitpayments: Bool?
    var slug: String?
    var isavailable: Bool?
    var iscurrentlyopen: Bool?
    var deliverydelayalertenabled: Bool?
    var deliverydelayalertmessage: String?
    var supportsgrouporders: Bool?
    var supportsproductrecipientnames: Bool?
    var supportsbaskettransfers: Bool?
    var allowhandoffchoiceatmanualfire: Bool?
    var orderingurls: [Label]?
    var productrecipientnamelabel: String?
    var customerfacingmessage: String?
    var availabilitymessage: String?
    var supportsdrivethru: Bool?
    var showcalories: Bool?
    var acceptsordersuntilclosing: Bool?
    var acceptsordersbeforeopening: Bool?
    var suggestedtippercentage: Int?
    var cateringleadtimeminutes: Int?
    var customfields: [Customfield]?
    var labels: [Label]?
    var metadata: [Label]?
    var supportedtimemodes: [String]?
    var attributes: [String]?
    var supportedcountries: [String]?
    var supportedarrivalmessagehandoffmodes: [String]?
    var calendars: [Calendars]?

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case name = "name"
        case brand = "brand"
        case storename = "storename"
        case telephone = "telephone"
        case streetaddress = "streetaddress"
        case streetaddress2 = "streetaddress2"
        case crossstreet = "crossstreet"
        case city = "city"
        case contextualpricing = "contextualpricing"
        case state = "state"
        case zip = "zip"
        case country = "country"
        case latitude = "latitude"
        case longitude = "longitude"
        case locationid = "locationid"
        case timezone = "timezone"
        case utcoffset = "utcoffset"
        case url = "url"
        case mobileurl = "mobileurl"
        case distance = "distance"
        case extref = "extref"
        case advanceonly = "advanceonly"
        case advanceorderdays = "advanceorderdays"
        case allowstaxexemption = "allowstaxexemption"
        case iscatering = "iscatering"
        case taxexemptionaccountmanagementenabled = "taxexemptionaccountmanagementenabled"
        case supportscoupons = "supportscoupons"
        case supportsloyalty = "supportsloyalty"
        case supportsforyou = "supportsforyou"
        case supportslocalfavorites = "supportslocalfavorites"
        case supportedcardtypes = "supportedcardtypes"
        case supportsmanualfire = "supportsmanualfire"
        case candeliver = "candeliver"
        case canpickup = "canpickup"
        case supportscurbside = "supportscurbside"
        case supportsdispatch = "supportsdispatch"
        case supportsdinein = "supportsdinein"
        case hasolopass = "hasolopass"
        case deliveryarea = "deliveryarea"
        case minimumdeliveryorder = "minimumdeliveryorder"
        case maximumdeliveryorder = "maximumdeliveryorder"
        case minimumpickuporder = "minimumpickuporder"
        case maximumpayinstoreorder = "maximumpayinstoreorder"
        case deliveryfee = "deliveryfee"
        case deliveryfeetiers = "deliveryfeetiers"
        case supportstip = "supportstip"
        case supportsspecialinstructions = "supportsspecialinstructions"
        case specialinstructionsmaxlength = "specialinstructionsmaxlength"
        case supportsguestordering = "supportsguestordering"
        case requiresphonenumber = "requiresphonenumber"
        case supportsonlineordering = "supportsonlineordering"
        case supportsnationalmenu = "supportsnationalmenu"
        case supportsfeedback = "supportsfeedback"
        case supportssplitpayments = "supportssplitpayments"
        case slug = "slug"
        case isavailable = "isavailable"
        case iscurrentlyopen = "iscurrentlyopen"
        case deliverydelayalertenabled = "deliverydelayalertenabled"
        case deliverydelayalertmessage = "deliverydelayalertmessage"
        case supportsgrouporders = "supportsgrouporders"
        case supportsproductrecipientnames = "supportsproductrecipientnames"
        case supportsbaskettransfers = "supportsbaskettransfers"
        case allowhandoffchoiceatmanualfire = "allowhandoffchoiceatmanualfire"
        case orderingurls = "orderingurls"
        case productrecipientnamelabel = "productrecipientnamelabel"
        case customerfacingmessage = "customerfacingmessage"
        case availabilitymessage = "availabilitymessage"
        case supportsdrivethru = "supportsdrivethru"
        case showcalories = "showcalories"
        case acceptsordersuntilclosing = "acceptsordersuntilclosing"
        case acceptsordersbeforeopening = "acceptsordersbeforeopening"
        case suggestedtippercentage = "suggestedtippercentage"
        case cateringleadtimeminutes = "cateringleadtimeminutes"
        case customfields = "customfields"
        case labels = "labels"
        case metadata = "metadata"
        case supportedtimemodes = "supportedtimemodes"
        case attributes = "attributes"
        case supportedcountries = "supportedcountries"
        case supportedarrivalmessagehandoffmodes = "supportedarrivalmessagehandoffmodes"
        case calendars = "calendars"
    }
}

// MARK: - Calendar
struct Calendars: Codable {
    var label: String?
    var type: String?
    var ranges: [Range]?

    enum CodingKeys: String, CodingKey {
        case label = "label"
        case type = "type"
        case ranges = "ranges"
    }
}

// MARK: - Range
struct Range: Codable {
    var start: String?
    var end: String?
    var weekday: String?

    enum CodingKeys: String, CodingKey {
        case start = "start"
        case end = "end"
        case weekday = "weekday"
    }
}

// MARK: - Contextualpricing
struct Contextualpricing: Codable {
    var isposvalidated: Bool?
    var issyndicated: Bool?

    enum CodingKeys: String, CodingKey {
        case isposvalidated = "isposvalidated"
        case issyndicated = "issyndicated"
    }
}

// MARK: - Customfield
struct Customfield: Codable {
    var id: Int?
    var label: String?
    var customfieldRequired: Bool?
    var validationregex: String?
    var qualificationcriteria: String?

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case label = "label"
        case customfieldRequired = "required"
        case validationregex = "validationregex"
        case qualificationcriteria = "qualificationcriteria"
    }
}

// MARK: - Deliveryfeetier
struct Deliveryfeetier: Codable {
    var feetype: String?
    var amount: Double?
    var subtotalminimum: Double?

    enum CodingKeys: String, CodingKey {
        case feetype = "feetype"
        case amount = "amount"
        case subtotalminimum = "subtotalminimum"
    }
}

// MARK: - Label
struct Label: Codable {
    var key: String?
    var value: String?

    enum CodingKeys: String, CodingKey {
        case key = "key"
        case value = "value"
    }
}

// MARK: - Restaurant Extensions
extension Restaurant {
    var displayName: String {
        let store = storename ?? name ?? "MOD Pizza"
        let cityPart = city ?? ""
        if !cityPart.isEmpty && !store.lowercased().contains(cityPart.lowercased()) {
            return "\(store), \(cityPart)"
        }
        return store
    }
    
    var fullAddress: String {
        let parts = [streetaddress, city, state, zip].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.joined(separator: ", ")
    }
}
