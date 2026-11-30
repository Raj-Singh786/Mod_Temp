//
//  SavedBasketStore.swift
//  MOD
//

import Foundation

/// Persisted metadata for an active OLO basket tied to a single restaurant.
struct SavedBasketRecord: Codable, Equatable {
    let id: String
    let vendorId: Int64
    let createdAt: Date
}

/// Manages UserDefaults persistence for the current restaurant basket so it survives
/// view-model recreation and app relaunches.
final class SavedBasketStore {
    static let shared = SavedBasketStore()

    /// OLO baskets remain valid for up to 6 days before a fresh basket must be created.
    static let maxBasketAgeSeconds: TimeInterval = 6 * 24 * 60 * 60

    private let userDefaults: UserDefaults
    private let storageKey = "mod.savedBasketRecord"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func loadRecord() -> SavedBasketRecord? {
        guard let data = userDefaults.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(SavedBasketRecord.self, from: data)
    }

    /// Returns a reusable basket ID for `vendorId` if one exists and is under 6 days old.
    /// Discards any stale or mismatched-restaurant saved basket before returning `nil`.
    func validBasketId(for vendorId: Int64, now: Date = Date()) -> String? {
        guard vendorId > 0, let record = loadRecord() else { return nil }

        let trimmedId = record.id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty, record.vendorId > 0 else {
            clearSavedBasket()
            return nil
        }

        guard record.vendorId == vendorId else {
            clearSavedBasket()
            return nil
        }

        let age = now.timeIntervalSince(record.createdAt)
        guard age >= 0, age < Self.maxBasketAgeSeconds else {
            clearSavedBasket()
            return nil
        }

        return trimmedId
    }

    /// Returns `true` when a saved basket exists for a restaurant other than `vendorId`.
    func isDifferentRestaurantSaved(for vendorId: Int64) -> Bool {
        guard let record = loadRecord() else { return false }
        return record.vendorId != vendorId
    }

    func saveBasket(id: String, vendorId: Int64, createdAt: Date = Date()) {
        let trimmedId = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty, vendorId > 0 else { return }
        let record = SavedBasketRecord(id: trimmedId, vendorId: vendorId, createdAt: createdAt)
        if let data = try? JSONEncoder().encode(record) {
            userDefaults.set(data, forKey: storageKey)
        }
    }

    func clearSavedBasket() {
        userDefaults.removeObject(forKey: storageKey)
    }
}
