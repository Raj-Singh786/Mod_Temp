//
//  CartModel.swift
//  MOD
//
//  Created by Rajpal singh on 24/11/26.
//

//Add Single Product to cart Request Model for response model Use Create Basket Response
import Foundation

struct AddProductToBasketRequest: Encodable {

    let productId: Int64
    let quantity: Int

    var options: String?
    var specialInstructions: String?
    var recipient: String?
    var customData: String?
    var choiceCustomFields: [BasketChoiceCustomFieldRequest]?
    var isUpsell: Bool?
    var source: String?

    enum CodingKeys: String, CodingKey {
        case productId = "productid"
        case quantity
        case options
        case specialInstructions = "specialinstructions"
        case recipient
        case customData = "customdata"
        case choiceCustomFields = "choicecustomfields"
        case isUpsell = "isupsell"
        case source
    }

    init(
        productId: Int64,
        quantity: Int,
        options: String? = nil,
        specialInstructions: String? = nil,
        recipient: String? = nil,
        customData: String? = nil,
        choiceCustomFields: [BasketChoiceCustomFieldRequest]? = nil,
        isUpsell: Bool? = nil,
        source: String? = nil
    ) {
        self.productId = productId
        self.quantity = quantity
        self.options = options
        self.specialInstructions = specialInstructions
        self.recipient = recipient
        self.customData = customData
        self.choiceCustomFields = choiceCustomFields
        self.isUpsell = isUpsell
        self.source = source
    }
}

// MARK: - Choice Custom Fields

struct BasketChoiceCustomFieldRequest: Encodable {

    let choiceId: Int64
    let quantity: Int
    let customFields: [BasketProductCustomFieldRequest]

    enum CodingKeys: String, CodingKey {
        case choiceId = "choiceid"
        case quantity
        case customFields = "customfields"
    }
}

// MARK: - Product Custom Fields

struct BasketProductCustomFieldRequest: Encodable {

    let fieldId: Int64
    let value: String

    enum CodingKeys: String, CodingKey {
        case fieldId = "fieldid"
        case value
    }
}

// MARK: - Update Single Product in Basket Request

struct UpdateProductInBasketRequest: Encodable {

    let productId: Int64
    let quantity: Int
    var options: String
    var specialInstructions: String?
    var recipient: String?
    var customData: String?
    var choiceCustomFields: [BasketChoiceCustomFieldRequest]?

    enum CodingKeys: String, CodingKey {
        case productId = "productid"
        case quantity
        case options
        case specialInstructions = "specialinstructions"
        case recipient
        case customData = "customdata"
        case choiceCustomFields = "choicecustomfields"
    }

    init(
        productId: Int64,
        quantity: Int,
        options: String = "",
        specialInstructions: String? = nil,
        recipient: String? = nil,
        customData: String? = nil,
        choiceCustomFields: [BasketChoiceCustomFieldRequest]? = nil
    ) {
        self.productId = productId
        self.quantity = quantity
        self.options = options
        self.specialInstructions = specialInstructions
        self.recipient = recipient
        self.customData = customData
        self.choiceCustomFields = choiceCustomFields
    }
}

// MARK: - Set Time Wanted Request

struct SetBasketTimeWantedRequest: Encodable, Equatable {

    let isManualFire: Bool
    var year: Int?
    var month: Int?
    var day: Int?
    var hour: Int?
    var minute: Int?

    enum CodingKeys: String, CodingKey {
        case isManualFire = "ismanualfire"
        case year
        case month
        case day
        case hour
        case minute
    }

    static func scheduled(
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int
    ) -> SetBasketTimeWantedRequest {
        SetBasketTimeWantedRequest(
            isManualFire: false,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        )
    }

    static var manualFire: SetBasketTimeWantedRequest {
        SetBasketTimeWantedRequest(isManualFire: true)
    }
}

// MARK: - Transfer Basket Request & Response

struct TransferBasketRequest: Encodable {
    let vendorId: Int64

    enum CodingKeys: String, CodingKey {
        case vendorId = "vendorid"
    }
}

struct TransferBasketResponse: Codable {
    let basket: CreateBasketResponse?
    let itemsNotTransferred: [String]?
    let handoffModeApplied: Bool?
    let deliveryAddressApplied: Bool?
    let timeWantedApplied: Bool?

    enum CodingKeys: String, CodingKey {
        case basket
        case itemsNotTransferred = "itemsnottransferred"
        case handoffModeApplied = "handoffmodeapplied"
        case deliveryAddressApplied = "deliveryaddressapplied"
        case timeWantedApplied = "timewantedapplied"
    }
}


