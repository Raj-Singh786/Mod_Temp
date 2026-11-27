//
//  ResturentsOperatingTimeVM.swift
//  MOD
//
//  Created by Rajpal singh on 25/11/26.
//

import Foundation
import Combine

@MainActor
final class RestaurantOperatingHoursViewModel: ObservableObject {

    // MARK: - Published Properties

    @Published var restaurantCalendars: [RestaurantCalendar] = []

    @Published var isLoading = false

    @Published var errorMessage: String?


    // MARK: - Fetch Restaurant Operating Hours API

    func fetchOperatingHours(
        restaurantId: Int64,
        from: String,
        to: String
    ) async {

        // Prevent multiple simultaneous API calls
        guard !isLoading else { return }

        // Validate restaurant ID
        guard restaurantId > 0 else {
            errorMessage = "Invalid restaurant ID."
            return
        }

        // Validate date format
        guard isValidDate(from), isValidDate(to) else {
            errorMessage = "Invalid date format. Use yyyymmdd."
            return
        }

        // Validate date range
        guard from <= to else {
            errorMessage = "From date cannot be later than To date."
            return
        }

        isLoading = true
        errorMessage = nil

        defer {
            isLoading = false
        }

        do {

            let parameters: [String: String] = [
                "from": from,
                "to": to
            ]

            let response: RestaurantOperatingHoursResponse =
                try await LSNetworkManager.shared.get(
                    LSAPIEndpoints.getRestaurantOperatingHours(
                        restaurantId: restaurantId
                    ),
                    parameters: parameters,
                    apiType: .olo,
                    requiresAuth: false
                )

            guard !Task.isCancelled else { return }

            // Store restaurant calendar information
            restaurantCalendars = response.calendar

            errorMessage = nil

            LSLogger.info(
                "Restaurant operating hours fetched successfully. Calendars: \(response.calendar.count)"
            )

        } catch is CancellationError {

            return

        } catch let error as LSNetworkError {

            errorMessage = error.customerDisplayMessage

        } catch is URLError {

            errorMessage = "Please check your internet connection."

        } catch {

            errorMessage = error.localizedDescription
        }
    }


    // MARK: - Date Validation

    private func isValidDate(_ date: String) -> Bool {

        guard date.count == 8,
              date.allSatisfy({ $0.isNumber }) else {
            return false
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd"
        formatter.isLenient = false

        guard let parsedDate = formatter.date(from: date) else {
            return false
        }

        return formatter.string(from: parsedDate) == date
    }
}
