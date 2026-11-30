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
}
