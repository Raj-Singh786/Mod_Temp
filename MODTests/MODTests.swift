//
//  MODTests.swift
//  MODTests
//
//  Created by Rajpal singh on 04/11/26.
//

import XCTest
@testable import MOD

final class MODTests: XCTestCase {

    private var testDefaults: UserDefaults?
    private var suiteName: String = ""

    override func setUpWithError() throws {
        suiteName = "MODTests.\(UUID().uuidString)"
        testDefaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDownWithError() throws {
        if let testDefaults {
            testDefaults.removePersistentDomain(forName: suiteName)
        }
        testDefaults = nil
    }

    func testSavedBasketReusedWhenSameVendorAndUnderSixDaysOld() throws {
        let defaults = try XCTUnwrap(testDefaults)
        let store = SavedBasketStore(userDefaults: defaults)
        let createdAt = Date(timeIntervalSince1970: 1_700_000_000)

        store.saveBasket(id: "basket-guid-1", vendorId: 101, createdAt: createdAt)

        // 5 days, 23 hours later -> still valid
        let fiveDaysLater = createdAt.addingTimeInterval((5 * 24 + 23) * 3600)
        XCTAssertEqual(store.validBasketId(for: 101, now: fiveDaysLater), "basket-guid-1")
        XCTAssertFalse(store.isDifferentRestaurantSaved(for: 101))
    }

    func testSavedBasketExpiredAtSixDays() throws {
        let defaults = try XCTUnwrap(testDefaults)
        let store = SavedBasketStore(userDefaults: defaults)
        let createdAt = Date(timeIntervalSince1970: 1_700_000_000)

        store.saveBasket(id: "basket-guid-old", vendorId: 101, createdAt: createdAt)

        let sixDaysLater = createdAt.addingTimeInterval(SavedBasketStore.maxBasketAgeSeconds)
        XCTAssertNil(store.validBasketId(for: 101, now: sixDaysLater))
        XCTAssertNil(store.loadRecord())
    }

    func testSavedBasketDiscardedWhenRestaurantChanges() throws {
        let defaults = try XCTUnwrap(testDefaults)
        let store = SavedBasketStore(userDefaults: defaults)
        let createdAt = Date(timeIntervalSince1970: 1_700_000_000)

        store.saveBasket(id: "basket-guid-101", vendorId: 101, createdAt: createdAt)

        XCTAssertTrue(store.isDifferentRestaurantSaved(for: 202))
        XCTAssertNil(store.validBasketId(for: 202, now: createdAt.addingTimeInterval(60)))
        XCTAssertNil(store.loadRecord())
    }

    func testClearSavedBasketRemovesPersistedRecord() throws {
        let defaults = try XCTUnwrap(testDefaults)
        let store = SavedBasketStore(userDefaults: defaults)

        store.saveBasket(id: "basket-guid-1", vendorId: 101)
        XCTAssertNotNil(store.loadRecord())

        store.clearSavedBasket()
        XCTAssertNil(store.loadRecord())
    }

    @MainActor
    func testCartBadgeCountSumsQuantitiesFromCreatedBasket() throws {
        let json = """
        {
          "id": "basket-123",
          "vendorid": 101,
          "products": [
            { "id": 1, "productId": 11, "name": "Mad Dog", "quantity": 2 },
            { "id": 2, "productId": 12, "name": "Caspian", "quantity": 3 }
          ]
        }
        """
        let data = try XCTUnwrap(json.data(using: .utf8))
        let response = try JSONDecoder().decode(CreateBasketResponse.self, from: data)

        let cartVM = CartViewModel.shared
        cartVM.createdBasket = response

        XCTAssertEqual(cartVM.basketItemCount, 5)
        XCTAssertEqual(CartManager.shared.totalItemCount, 5)

        cartVM.clearSavedBasket()
        XCTAssertEqual(cartVM.basketItemCount, 0)
        XCTAssertNil(CartManager.shared.basketBadgeCount)
    }

    func testRetrieveBasketSamplePayloadDecodesAllFields() throws {
        let json = """
        {
          "id": "73d6f9c2-60cb-474c-bb36-9686bf1dea83",
          "timewanted": "20210115 09:00",
          "earliestreadytime": "20210115 08:50",
          "subtotal": 18.75,
          "minimumsubtotal": 10,
          "salestax": 2,
          "taxes": [{ "label": "Sales Tax", "tax": 1.25 }],
          "taxexemption": {
            "taxexemptaccountid": "4c334d0a-6df3-464f-820d-0b2f59c47d2c",
            "taxexemptaccountidentifier": "myaccount"
          },
          "suggestedtipamount": 4.32,
          "suggestedtippercentage": 23,
          "suggestedtips": [{ "default": true, "value": 23 }],
          "discount": 4,
          "total": 21.75,
          "tip": 2,
          "coupon": { "couponcode": "Take20", "description": "Take 20% off order" },
          "coupons": [{ "couponcode": "Take20", "description": "Take 20% off order" }],
          "coupondiscount": 1.5,
          "vendorid": 59017735014459900,
          "vendoronline": true,
          "deliverymode": "pickup",
          "isupsellenabled": true,
          "wasupsold": true,
          "customerhandoffcharge": 1.95,
          "leadtimeestimateminutes": 12,
          "timemode": "asap",
          "mode": "orderahead",
          "fees": [{ "amount": 0.75, "description": "Service fee", "note": "Necessary service fee" }],
          "totalfees": 3.25,
          "validationmessages": [{ "key": "HANDOFF_MODE_WARNING", "message": "Warning", "category": "Error" }],
          "allowsmsorderupdates": true,
          "allowstip": true,
          "discounts": [{ "description": "Customer appreciation", "amount": 2.25, "type": "Loyalty" }],
          "products": [
            {
              "chainproductid": 82996139003991250,
              "id": 97670717649495040,
              "productId": 26041706236895070,
              "name": "PB&J Sandwich",
              "quantity": 1,
              "basecost": 1.5,
              "totalcost": 1.95,
              "specialinstructions": "Please cut off crusts.",
              "customdata": null,
              "recipient": "Ron Idaho",
              "choices": [
                {
                  "chainchoiceid": 43348876725087560,
                  "id": 70655755625299210,
                  "optionid": 21491918858711036,
                  "name": "Small",
                  "metric": 1,
                  "indent": 2,
                  "cost": 0.25,
                  "quantity": 1,
                  "customfields": [{ "fieldid": 29634577246980804, "value": "Congratulations Ron!" }]
                }
              ],
              "source": "smart-cross-sell-product"
            }
          ]
        }
        """

        let data = try XCTUnwrap(json.data(using: .utf8))
        let basket = try JSONDecoder().decode(CreateBasketResponse.self, from: data)

        XCTAssertEqual(basket.id, "73d6f9c2-60cb-474c-bb36-9686bf1dea83")
        XCTAssertEqual(basket.vendorid, 59017735014459900)
        XCTAssertEqual(basket.subtotal, 18.75)
        XCTAssertEqual(basket.total, 21.75)
        XCTAssertEqual(basket.products?.count, 1)
        XCTAssertEqual(basket.products?.first?.id, 97670717649495040)
        XCTAssertEqual(basket.products?.first?.choices?.first?.name, "Small")
        XCTAssertEqual(LSAPIEndpoints.retrieveBasket(basketId: "abc-123"), "baskets/abc-123")
    }

    func testUpdateProductInBasketRequestEncodingAndEndpoint() throws {
        let request = UpdateProductInBasketRequest(
            productId: 65881526110298810,
            quantity: 2,
            options: "12394871,12093809",
            specialInstructions: "Well done.",
            recipient: "Ron Idaho",
            customData: "note",
            choiceCustomFields: [
                BasketChoiceCustomFieldRequest(
                    choiceId: 52018335250635460,
                    quantity: 2,
                    customFields: [
                        BasketProductCustomFieldRequest(
                            fieldId: 85234651240061580,
                            value: "Happy Birthday!!"
                        )
                    ]
                )
            ]
        )

        let data = try JSONEncoder().encode(request)
        let jsonObject = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(jsonObject["productid"] as? Int64, 65881526110298810)
        XCTAssertEqual(jsonObject["quantity"] as? Int, 2)
        XCTAssertEqual(jsonObject["options"] as? String, "12394871,12093809")
        XCTAssertEqual(jsonObject["specialinstructions"] as? String, "Well done.")
        XCTAssertEqual(jsonObject["recipient"] as? String, "Ron Idaho")
        XCTAssertEqual(jsonObject["customdata"] as? String, "note")
        XCTAssertNotNil(jsonObject["choicecustomfields"])

        XCTAssertEqual(
            LSAPIEndpoints.updateProductInBasket(basketId: "guid-1", basketProductId: 97670717649495040),
            "baskets/guid-1/products/97670717649495040"
        )
    }

    @MainActor
    func testRemoveProductEndpointAndEmptyBasketBadgeReset() throws {
        XCTAssertEqual(
            LSAPIEndpoints.removeProductFromBasket(basketId: "73d6f9c2-60cb-474c-bb36-9686bf1dea83", basketProductId: 78067232800643780),
            "baskets/73d6f9c2-60cb-474c-bb36-9686bf1dea83/products/78067232800643780"
        )

        let emptyProductsJson = """
        {
          "id": "73d6f9c2-60cb-474c-bb36-9686bf1dea83",
          "vendorid": 59017735014459900,
          "subtotal": 0,
          "total": 0,
          "products": []
        }
        """
        let data = try XCTUnwrap(emptyProductsJson.data(using: .utf8))
        let response = try JSONDecoder().decode(CreateBasketResponse.self, from: data)

        let cartVM = CartViewModel.shared
        cartVM.createdBasket = response

        XCTAssertEqual(cartVM.basketItemCount, 0)
        XCTAssertEqual(CartManager.shared.totalItemCount, 0)

        cartVM.clearSavedBasket()
    }

    @MainActor
    func testSetAndDeleteTimeWantedEncodingAndScheduleHelpers() throws {
        XCTAssertEqual(
            LSAPIEndpoints.timeWanted(basketId: "73d6f9c2-60cb-474c-bb36-9686bf1dea83"),
            "baskets/73d6f9c2-60cb-474c-bb36-9686bf1dea83/timewanted"
        )

        // 1. Scheduled request encodes ismanualfire=false + date/time fields
        let scheduled = SetBasketTimeWantedRequest.scheduled(
            year: 2026,
            month: 11,
            day: 30,
            hour: 18,
            minute: 45
        )
        let scheduledData = try JSONEncoder().encode(scheduled)
        let scheduledJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: scheduledData) as? [String: Any])
        XCTAssertEqual(scheduledJSON["ismanualfire"] as? Bool, false)
        XCTAssertEqual(scheduledJSON["year"] as? Int, 2026)
        XCTAssertEqual(scheduledJSON["month"] as? Int, 11)
        XCTAssertEqual(scheduledJSON["day"] as? Int, 30)
        XCTAssertEqual(scheduledJSON["hour"] as? Int, 18)
        XCTAssertEqual(scheduledJSON["minute"] as? Int, 45)

        // 2. Manual fire omits year/month/day/hour/minute per OLO spec
        let manual = SetBasketTimeWantedRequest.manualFire
        let manualData = try JSONEncoder().encode(manual)
        let manualJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: manualData) as? [String: Any])
        XCTAssertEqual(manualJSON["ismanualfire"] as? Bool, true)
        XCTAssertNil(manualJSON["year"])
        XCTAssertNil(manualJSON["month"])
        XCTAssertNil(manualJSON["day"])
        XCTAssertNil(manualJSON["hour"])
        XCTAssertNil(manualJSON["minute"])

        // 3. Schedule title conversion in store timezone
        let seattleTZ = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = seattleTZ
        let refDate = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 10, minute: 0)))

        let built = try XCTUnwrap(
            CartViewModel.buildScheduledTimeWantedRequest(
                dayTitle: "Tomorrow",
                timeString: "5:30 PM",
                timeZone: seattleTZ,
                referenceDate: refDate
            )
        )
        XCTAssertEqual(built, .scheduled(year: 2026, month: 12, day: 1, hour: 17, minute: 30))
    }

    @MainActor
    func testRetrieveCrossSellItemsDecodesAndFiltersByHandoffMode() throws {
        XCTAssertEqual(
            LSAPIEndpoints.retrieveCrossSellItems(basketId: "73d6f9c2-60cb-474c-bb36-9686bf1dea83"),
            "baskets/73d6f9c2-60cb-474c-bb36-9686bf1dea83/upsell"
        )

        let json = """
        {
          "groups": [
            {
              "title": "Desserts",
              "type": "smart",
              "items": [
                {
                  "id": 41845400937822440,
                  "name": "Cookie",
                  "chainproductid": 31485940285671584,
                  "description": "Fresh baked cookie.",
                  "cost": "$3.50",
                  "numericcost": 3.5,
                  "shortdescription": "Cookie",
                  "source": "smart-cross-sell-product",
                  "images": [
                    {
                      "groupname": "desktop-menu",
                      "isdefault": true,
                      "filename": "image15382.jpg",
                      "url": null
                    }
                  ],
                  "availability": { "always": true, "now": true, "isdisabled": false },
                  "unavailablehandoffmodes": ["drivethru"]
                },
                {
                  "id": 999999,
                  "name": "Custom Drink",
                  "cost": "$0.00",
                  "numericcost": 0.0,
                  "unavailablehandoffmodes": ["pickup"],
                  "availability": { "isdisabled": false }
                }
              ]
            }
          ],
          "imagepath": "https://menu-images.com/"
        }
        """

        let data = try XCTUnwrap(json.data(using: .utf8))
        let decoded = try JSONDecoder().decode(CrossSellResponse.self, from: data)

        let cartVM = CartViewModel.shared
        cartVM.crossSellResponse = decoded

        let pickupItems = cartVM.visibleCrossSellItems(for: "pickup")
        XCTAssertEqual(pickupItems.count, 1)
        XCTAssertEqual(pickupItems.first?.item.id, 41845400937822440)
        XCTAssertEqual(pickupItems.first?.groupTitle, "Desserts")
        XCTAssertEqual(pickupItems.first?.imageURL?.absoluteString, "https://menu-images.com/image15382.jpg")
        XCTAssertEqual(pickupItems.first?.item.requiresCustomizationForPrice, false)

        let driveThruItems = cartVM.visibleCrossSellItems(for: "drivethru")
        XCTAssertEqual(driveThruItems.count, 1)
        XCTAssertEqual(driveThruItems.first?.item.id, 999999)
        XCTAssertEqual(driveThruItems.first?.item.requiresCustomizationForPrice, true)

        cartVM.clearSavedBasket()
    }

    func testAddCrossSellViaSingleProductRequestUsesNonDeprecatedEndpoint() throws {
        XCTAssertEqual(
            LSAPIEndpoints.addProductToBasket(basketId: "73d6f9c2-60cb-474c-bb36-9686bf1dea83"),
            "baskets/73d6f9c2-60cb-474c-bb36-9686bf1dea83/products"
        )

        let withSource = AddProductToBasketRequest(
            productId: 41845400937822440,
            quantity: 1,
            options: "",
            isUpsell: nil,
            source: "smart-cross-sell-product"
        )
        let sourceData = try JSONEncoder().encode(withSource)
        let sourceJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: sourceData) as? [String: Any])
        XCTAssertEqual(sourceJSON["productid"] as? Int64, 41845400937822440)
        XCTAssertEqual(sourceJSON["quantity"] as? Int, 1)
        XCTAssertEqual(sourceJSON["options"] as? String, "")
        XCTAssertEqual(sourceJSON["source"] as? String, "smart-cross-sell-product")
        XCTAssertNil(sourceJSON["isupsell"])

        let withoutSource = AddProductToBasketRequest(
            productId: 92055396838269280,
            quantity: 1,
            options: "",
            isUpsell: true,
            source: nil
        )
        let upsellData = try JSONEncoder().encode(withoutSource)
        let upsellJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: upsellData) as? [String: Any])
        XCTAssertEqual(upsellJSON["isupsell"] as? Bool, true)
        XCTAssertNil(upsellJSON["source"])
    }

    @MainActor
    func testEstimatedLeadTimesEncodingDecodingAndViewModelHelpers() throws {
        XCTAssertEqual(
            LSAPIEndpoints.getEstimatedLeadTimes(),
            "restaurants/capacity/leadtimes"
        )

        let request = EstimatedLeadTimesRequest(vendorIds: [74424628955150850, 97262790679055740])
        let requestData = try JSONEncoder().encode(request)
        let requestJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: requestData) as? [String: Any])
        let vendorIds = try XCTUnwrap(requestJSON["vendorids"] as? [Int64])
        XCTAssertEqual(vendorIds, [74424628955150850, 97262790679055740])

        let responseJSON = """
        {
          "leadtimes": [
            { "vendorid": 97262790679055740, "totalminutes": 15 },
            { "vendorid": 12345, "totalminutes": null }
          ],
          "errors": [
            { "vendorid": 81494402666320560, "num": 200, "message": "Restaurant not found." }
          ]
        }
        """
        let responseData = try XCTUnwrap(responseJSON.data(using: .utf8))
        let decoded = try JSONDecoder().decode(EstimatedLeadTimesResponse.self, from: responseData)

        XCTAssertEqual(decoded.leadtimes.count, 2)
        XCTAssertEqual(decoded.leadtimes.first?.vendorid, 97262790679055740)
        XCTAssertEqual(decoded.leadtimes.first?.totalminutes, 15)
        XCTAssertNil(decoded.leadtimes.last?.totalminutes)
        XCTAssertEqual(decoded.errors.count, 1)
        XCTAssertEqual(decoded.errors.first?.vendorid, 81494402666320560)
        XCTAssertEqual(decoded.errors.first?.message, "Restaurant not found.")

        let vm = RestaurantOperatingHoursViewModel()
        for entry in decoded.leadtimes {
            vm.leadTimesByRestaurantId[entry.vendorid] = entry.totalminutes
        }
        XCTAssertEqual(vm.estimatedLeadTimeMinutes(for: 97262790679055740), 15)
        XCTAssertTrue(vm.hasLeadTimeQuote(for: 97262790679055740))
        XCTAssertNil(vm.estimatedLeadTimeMinutes(for: 12345))
        XCTAssertTrue(vm.hasLeadTimeQuote(for: 12345))
        XCTAssertFalse(vm.hasLeadTimeQuote(for: 99999))
    }
}
