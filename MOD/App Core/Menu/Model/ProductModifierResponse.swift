//
//  ProductModifierResponse.swift
//  MOD
//
//  Created by Rajpal singh on 25/11/26.
//


import Foundation

// MARK: - Product Modifiers Response

struct ProductModifiersResponse: Codable {

    let imagePath: String?
    let optionGroups: [ModifierOptionGroup]?
    let supportsDynamicPricing: Bool?

    enum CodingKeys: String, CodingKey {
        case imagePath = "imagepath"
        case optionGroups = "optiongroups"
        case supportsDynamicPricing = "supportsdynamicpricing"
    }
}

// MARK: - Modifier Option Group

struct ModifierOptionGroup: Codable {

    let id: Int64?
    let chainModifierID: Int64?
    let description: String?
    let mandatory: Bool?

    let options: [ModifierOption]?
    let parentChoiceID: Int64?

    let minSelects: String?
    let maxSelects: String?

    let minAggregateQuantity: String?
    let maxAggregateQuantity: String?

    let minChoiceQuantity: String?
    let maxChoiceQuantity: String?

    let supportsChoiceQuantities: Bool?
    let choiceQuantityIncrement: String?

    let availability: ModifierAvailability?
    let metadata: [ModifierMetadata]?

    let explanationText: String?
    let hideChoiceCost: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case chainModifierID = "chainmodifierid"
        case description
        case mandatory
        case options
        case parentChoiceID = "parentchoiceid"
        case minSelects = "minselects"
        case maxSelects = "maxselects"
        case minAggregateQuantity = "minaggregatequantity"
        case maxAggregateQuantity = "maxaggregatequantity"
        case minChoiceQuantity = "minchoicequantity"
        case maxChoiceQuantity = "maxchoicequantity"
        case supportsChoiceQuantities = "supportschoicequantities"
        case choiceQuantityIncrement = "choicequantityincrement"
        case availability
        case metadata
        case explanationText = "explanationtext"
        case hideChoiceCost = "hidechoicecost"
    }
}

// MARK: - Modifier Option

struct ModifierOption: Codable {

    let id: Int64?
    let chainOptionID: Int64?
    let displayID: Int64?

    let name: String?
    let isDefault: Bool?
    let cost: Double?
    let children: Bool?

    let modifiers: [ModifierChild]?
    let fields: [ModifierField]?

    let menuItemLabels: [ModifierMenuItemLabel]?

    let baseCalories: String?
    let maxCalories: String?
    let caloriesSeparator: String?

    let adjustsParentPrice: Bool?
    let adjustsParentCalories: Bool?

    let availability: ModifierAvailability?

    let metadata: [ModifierMetadata]?
    let images: [ModifierImage]?
    let tags: [ModifierTag]?

    enum CodingKeys: String, CodingKey {
        case id
        case chainOptionID = "chainoptionid"
        case displayID = "displayid"
        case name
        case isDefault = "isdefault"
        case cost
        case children
        case modifiers
        case fields
        case menuItemLabels = "menuitemlabels"
        case baseCalories = "basecalories"
        case maxCalories = "maxcalories"
        case caloriesSeparator = "caloriesseparator"
        case adjustsParentPrice = "adjustsparentprice"
        case adjustsParentCalories = "adjustsparentcalories"
        case availability
        case metadata
        case images
        case tags
    }
}

// MARK: - Nested Modifier

struct ModifierChild: Codable {
    let id: Int64?
    let chainModifierID: Int64?
    let description: String?
    let mandatory: Bool?
    let options: [ModifierOption]?
    let parentChoiceID: Int64?
    let minSelects: String?
    let maxSelects: String?
    let supportsChoiceQuantities: Bool?
    let availability: ModifierAvailability?
    let explanationText: String?
    let hideChoiceCost: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case chainModifierID = "chainmodifierid"
        case description
        case mandatory
        case options
        case parentChoiceID = "parentchoiceid"
        case minSelects = "minselects"
        case maxSelects = "maxselects"
        case supportsChoiceQuantities = "supportschoicequantities"
        case availability
        case explanationText = "explanationtext"
        case hideChoiceCost = "hidechoicecost"
    }

    func asOptionGroup() -> ModifierOptionGroup? {
        guard let options, !options.isEmpty else { return nil }
        return ModifierOptionGroup(
            id: id,
            chainModifierID: chainModifierID,
            description: description,
            mandatory: mandatory,
            options: options,
            parentChoiceID: parentChoiceID,
            minSelects: minSelects,
            maxSelects: maxSelects,
            minAggregateQuantity: nil,
            maxAggregateQuantity: nil,
            minChoiceQuantity: nil,
            maxChoiceQuantity: nil,
            supportsChoiceQuantities: supportsChoiceQuantities,
            choiceQuantityIncrement: nil,
            availability: availability,
            metadata: nil,
            explanationText: explanationText,
            hideChoiceCost: hideChoiceCost
        )
    }
}

// MARK: - Modifier Field

struct ModifierField: Codable {

    let id: Int64?
    let isRequired: Bool?
    let label: String?
    let maxLength: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case isRequired = "isrequired"
        case label
        case maxLength = "maxlength"
    }
}

// MARK: - Modifier Menu Item Label

struct ModifierMenuItemLabel: Codable {

    let name: String?
    let code: String?
    let images: [ModifierImage]?
}

// MARK: - Modifier Image

struct ModifierImage: Codable {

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

// MARK: - Modifier Availability

struct ModifierAvailability: Codable {

    let always: Bool?
    let now: Bool?
    let description: String?
    let startDate: String?
    let endDate: String?
    let times: [ModifierAvailabilityTime]?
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

// MARK: - Modifier Availability Time

struct ModifierAvailabilityTime: Codable {

    let start: ModifierDayTime?
    let end: ModifierDayTime?

    enum CodingKeys: String, CodingKey {
        case start = "from"
        case end = "to"
    }
}

// MARK: - Modifier Day Time

struct ModifierDayTime: Codable {

    let day: String?
    let time: String?
}

// MARK: - Modifier Metadata

struct ModifierMetadata: Codable {

    let key: String?
    let value: String?
}

// MARK: - Modifier Tag

struct ModifierTag: Codable {

    let name: String?
    let description: String?
    let category: String?
}



///********************************************************************************************************************************


//MARK: - Add to Basket Model


struct CreateBasketResponse: Codable {

    let id: String?
    let timewanted: String?
    let earliestreadytime: String?

    let subtotal: Double?
    let minimumsubtotal: Double?
    let salestax: Double?
    let taxes: [BasketTax]?

    let taxexemption: BasketTaxExemption?

    let suggestedtipamount: Double?
    let suggestedtippercentage: Double?
    let suggestedtips: [BasketSuggestedTip]?

    let discount: Double?
    let total: Double?
    let tip: Double?

    let coupon: BasketCoupon?
    let coupons: [BasketCoupon]?
    let coupondiscount: Double?

    let vendorid: Int64?
    let vendoronline: Bool?
    let deliverymode: String?

    let isupsellenabled: Bool?
    let wasupsold: Bool?
    let customerhandoffcharge: Double?
    let leadtimeestimateminutes: Int?

    let timemode: String?
    let mode: String?

    let deliveryaddress: BasketDeliveryAddress?

    let appliedrewards: [BasketAppliedReward]?

    let fees: [BasketFee]?
    let totalfees: Double?
    let totaldonations: Double?

    let donations: [BasketDonation]?

    let contactnumber: String?
    let contextualpricing: BasketContextualPricing?

    let customfields: [BasketCustomField]?
    let validationmessages: [BasketValidationMessage]?

    let allowsmsorderupdates: Bool?
    let allowstip: Bool?

    let discounts: [BasketDiscount]?
    let products: [BasketProduct]?

    let onpremisedetails: BasketOnPremiseDetails?
    let dispatchoptions: BasketDispatchOptions?

    let cateringaccountid: String?
    let grouporderid: String?
}

typealias AddProductToBasketResponse = CreateBasketResponse

// MARK: - Basket Tax

struct BasketTax: Codable {
    let label: String?
    let tax: Double?
}

// MARK: - Tax Exemption

struct BasketTaxExemption: Codable {
    let taxexemptaccountid: String?
    let taxexemptaccountidentifier: String?
}

// MARK: - Suggested Tip

struct BasketSuggestedTip: Codable {
    let `default`: Bool?
    let value: Double?
}

// MARK: - Coupon

struct BasketCoupon: Codable {
    let couponcode: String?
    let description: String?
}

// MARK: - Delivery Address

struct BasketDeliveryAddress: Codable {
    let id: Int64?
    let building: String?
    let streetaddress: String?
    let city: String?
    let zipcode: String?
    let phonenumber: String?
    let specialinstructions: String?
    let isdefault: Bool?
    let latitude: Double?
    let longitude: Double?
}

// MARK: - Applied Reward

struct BasketAppliedReward: Codable {

    let membershipid: Int64?
    let reference: String?
    let label: String?
    let type: String?
    let value: Double?
    let rewardid: Int64?

    let applied: Bool?
    let quantityavailable: Int?
    let quantityapplied: Int?

    let description: String?
    let fineprint: String?
    let imageurl: String?

    let validminutes: Int?
    let availableonline: Bool?
    let availableoffline: Bool?

    let expirationdate: String?
    let externalreference: String?

    let vendorrefs: [String]?
    let items: [Int64]?
    let categories: [Int64]?
}

// MARK: - Basket Fee

struct BasketFee: Codable {
    let amount: Double?
    let description: String?
    let note: String?
}

// MARK: - Basket Donation

struct BasketDonation: Codable {
    let id: Int64?
    let amount: Double?
    let description: String?
    let note: String?
    let detailednote: String?
    let imagepath: String?
    let isroundingup: Bool?
    let isroundupdonation: Bool?
}

// MARK: - Contextual Pricing

struct BasketContextualPricing: Codable {
    let isposvalidated: Bool?
    let issyndicated: Bool?
}

// MARK: - Basket Custom Field

struct BasketCustomField: Codable {
    let id: Int64?
    let label: String?
    let value: String?
    let isrequired: Bool?
    let validationregex: String?
    let scope: String?
}

// MARK: - Validation Message

struct BasketValidationMessage: Codable {
    let key: String?
    let message: String?
    let category: String?
}

// MARK: - Basket Discount

struct BasketDiscount: Codable {
    let description: String?
    let amount: Double?
    let type: String?
}

// MARK: - Basket Product

struct BasketProduct: Codable {

    let chainproductid: Int64?
    let id: Int64?
    let productId: Int64?

    let name: String?
    let quantity: Int?

    let basecost: Double?
    let totalcost: Double?

    let specialinstructions: String?
    let customdata: BasketJSONValue?
    let recipient: String?

    let choices: [BasketProductChoice]?
    let source: String?

    enum CodingKeys: String, CodingKey {
        case chainproductid
        case id
        case productId
        case name
        case quantity
        case basecost
        case totalcost
        case specialinstructions
        case customdata
        case recipient
        case choices
        case source
    }
}

// MARK: - Basket Product Choice

struct BasketProductChoice: Codable {

    let chainchoiceid: Int64?
    let id: Int64?
    let optionid: Int64?

    let name: String?
    let metric: Int?
    let indent: Int?

    let cost: Double?
    let quantity: Int?

    let customfields: [BasketChoiceCustomField]?
}

// MARK: - Choice Custom Field

struct BasketChoiceCustomField: Codable {
    let fieldid: Int64?
    let value: String?
}

// MARK: - On Premise Details

struct BasketOnPremiseDetails: Codable {
    let tableposref: String?
}

// MARK: - Dispatch Options

struct BasketDispatchOptions: Codable {
    let contactlessdelivery: Bool?
}

// MARK: - Flexible JSON Value

enum BasketJSONValue: Codable {

    case string(String)
    case integer(Int64)
    case double(Double)
    case boolean(Bool)
    case object([String: BasketJSONValue])
    case array([BasketJSONValue])
    case null

    init(from decoder: Decoder) throws {

        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .boolean(value)
        } else if let value = try? container.decode(Int64.self) {
            self = .integer(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([String: BasketJSONValue].self) {
            self = .object(value)
        } else if let value = try? container.decode([BasketJSONValue].self) {
            self = .array(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported JSON value"
            )
        }
    }

    func encode(to encoder: Encoder) throws {

        var container = encoder.singleValueContainer()

        switch self {
        case .string(let value):
            try container.encode(value)
        case .integer(let value):
            try container.encode(value)
        case .double(let value):
            try container.encode(value)
        case .boolean(let value):
            try container.encode(value)
        case .object(let value):
            try container.encode(value)
        case .array(let value):
            try container.encode(value)
        case .null:
            try container.encodeNil()
        }
    }
}


struct CreateBasketRequest: Codable {
    let vendorid: Int64
}


