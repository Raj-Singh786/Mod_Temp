//
//  ResturentsOperatingTimeVM.swift
//  MOD
//
//  Created by Rajpal singh on 25/11/26.
//

import Foundation
import Combine

// MARK: - Calendar Type & Processed Operating Hours Models

enum RestaurantCalendarType: Equatable, Hashable {
    case business
    case delivery
    case dispatch
    case other(String)

    init(rawValue: String) {
        let normalized = rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch normalized {
        case "business":
            self = .business
        case "delivery":
            self = .delivery
        case "dispatch":
            self = .dispatch
        default:
            self = .other(normalized)
        }
    }

    var rawKey: String {
        switch self {
        case .business: return "business"
        case .delivery: return "delivery"
        case .dispatch: return "dispatch"
        case .other(let value): return value
        }
    }

    var defaultDisplayTitle: String {
        switch self {
        case .business: return "Business Hours"
        case .delivery: return "Delivery Hours"
        case .dispatch: return "Dispatch Hours"
        case .other(let value): return value.isEmpty ? "Store Hours" : value.capitalized
        }
    }
}

struct ProcessedOperatingRange: Identifiable, Equatable {
    let id: String
    let startDate: Date
    let endDate: Date
    let weekday: String
    let formattedRange: String
}

struct ProcessedOperatingHours: Equatable {
    let calendarType: RestaurantCalendarType
    let calendarLabel: String
    let requestedDateString: String
    let timeZone: TimeZone
    let ranges: [ProcessedOperatingRange]

    var isClosed: Bool {
        ranges.isEmpty
    }

    var formattedHoursText: String {
        guard !ranges.isEmpty else { return "Closed" }
        return ranges.map(\.formattedRange).joined(separator: " · ")
    }

    func isOpen(at date: Date = Date()) -> Bool {
        ranges.contains { date >= $0.startDate && date <= $0.endDate }
    }

    func timeSlotStrings(intervalMinutes: Int = 15) -> [String] {
        guard !ranges.isEmpty, intervalMinutes > 0 else { return [] }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm a"

        let step = TimeInterval(intervalMinutes * 60)
        var slots: [String] = []
        var seen = Set<String>()

        for range in ranges {
            var cursor = range.startDate
            while cursor <= range.endDate {
                let formatted = formatter.string(from: cursor)
                if seen.insert(formatted).inserted {
                    slots.append(formatted)
                }
                cursor = cursor.addingTimeInterval(step)
            }
        }
        return slots
    }
}

// MARK: - Reusable Business Hours Processor

enum RestaurantOperatingHoursProcessor {

    /// Finds the calendar matching the requested type (without assuming index 0 is business hours).
    static func calendar(
        for type: RestaurantCalendarType,
        in calendars: [RestaurantCalendar],
        fallbackTypes: [RestaurantCalendarType] = []
    ) -> RestaurantCalendar? {
        if let exact = calendars.first(where: { RestaurantCalendarType(rawValue: $0.type) == type }) {
            return exact
        }
        for fallback in fallbackTypes {
            if let matched = calendars.first(where: { RestaurantCalendarType(rawValue: $0.type) == fallback }) {
                return matched
            }
        }
        return nil
    }

    /// Processes operating hours for a specific calendar type, date, and restaurant timezone.
    static func process(
        calendars: [RestaurantCalendar],
        preferredType: RestaurantCalendarType,
        fallbackTypes: [RestaurantCalendarType] = [.business],
        for date: Date = Date(),
        in timeZone: TimeZone
    ) -> ProcessedOperatingHours {
        let requestedDateString = AppTimeManager.shared.apiDateString(for: date, in: timeZone)

        guard let matchedCalendar = calendar(for: preferredType, in: calendars, fallbackTypes: fallbackTypes) else {
            return ProcessedOperatingHours(
                calendarType: preferredType,
                calendarLabel: preferredType.defaultDisplayTitle,
                requestedDateString: requestedDateString,
                timeZone: timeZone,
                ranges: []
            )
        }

        let resolvedType = RestaurantCalendarType(rawValue: matchedCalendar.type)
        let label = matchedCalendar.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? resolvedType.defaultDisplayTitle
            : matchedCalendar.label.trimmingCharacters(in: .whitespacesAndNewlines)

        let matchedRanges = matchedRanges(
            from: matchedCalendar.ranges,
            targetDate: date,
            targetDateString: requestedDateString,
            in: timeZone
        )

        return ProcessedOperatingHours(
            calendarType: resolvedType,
            calendarLabel: label,
            requestedDateString: requestedDateString,
            timeZone: timeZone,
            ranges: matchedRanges
        )
    }

    private static func matchedRanges(
        from rawRanges: [RestaurantCalendarRange],
        targetDate: Date,
        targetDateString: String,
        in timeZone: TimeZone
    ) -> [ProcessedOperatingRange] {
        guard !rawRanges.isEmpty else { return [] }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = Locale(identifier: "en_US_POSIX")
        weekdayFormatter.calendar = calendar
        weekdayFormatter.timeZone = timeZone
        weekdayFormatter.dateFormat = "EEE"
        let targetWeekday = weekdayFormatter.string(from: targetDate).lowercased()

        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "en_US")
        timeFormatter.calendar = calendar
        timeFormatter.timeZone = timeZone
        timeFormatter.dateFormat = "h:mm a"

        guard let dayStart = calendar.date(bySettingHour: 0, minute: 0, second: 0, of: targetDate),
              let dayEnd = calendar.date(byAdding: DateComponents(day: 1, second: -1), to: dayStart) else {
            return []
        }

        var dateAndWeekdayMatches: [ProcessedOperatingRange] = []
        var dateOnlyMatches: [ProcessedOperatingRange] = []

        for range in rawRanges {
            guard let startDate = AppTimeManager.shared.parseCalendarDateTime(range.start, in: timeZone),
                  let endDate = AppTimeManager.shared.parseCalendarDateTime(range.end, in: timeZone),
                  endDate >= startDate else {
                continue
            }

            let startDayString = AppTimeManager.shared.apiDateString(for: startDate, in: timeZone)
            let spansTargetDay = (startDayString == targetDateString) || (startDate <= dayEnd && endDate >= dayStart)
            guard spansTargetDay else { continue }

            let trimmedWeekday = range.weekday.trimmingCharacters(in: .whitespacesAndNewlines)
            let formatted = "\(timeFormatter.string(from: startDate)) - \(timeFormatter.string(from: endDate))"
            let item = ProcessedOperatingRange(
                id: "\(range.start)_\(range.end)",
                startDate: startDate,
                endDate: endDate,
                weekday: trimmedWeekday.isEmpty ? weekdayFormatter.string(from: startDate) : trimmedWeekday,
                formattedRange: formatted
            )

            let weekdayLower = trimmedWeekday.lowercased()
            let weekdayMatches = weekdayLower.isEmpty
                || weekdayLower == targetWeekday
                || targetWeekday.hasPrefix(weekdayLower)
                || weekdayLower.hasPrefix(targetWeekday)

            if weekdayMatches {
                dateAndWeekdayMatches.append(item)
            } else {
                dateOnlyMatches.append(item)
            }
        }

        let resolved = dateAndWeekdayMatches.isEmpty ? dateOnlyMatches : dateAndWeekdayMatches
        return resolved.sorted { $0.startDate < $1.startDate }
    }
}

@MainActor
final class RestaurantOperatingHoursViewModel: ObservableObject {

    static let shared = RestaurantOperatingHoursViewModel()

    // MARK: - Published Properties

    @Published var restaurantCalendars: [RestaurantCalendar] = []
    @Published var calendarsByRestaurantId: [Int64: [RestaurantCalendar]] = [:]
    @Published var loadingRestaurantIds: Set<Int64> = []
    @Published var errorsByRestaurantId: [Int64: String] = [:]
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published private(set) var loadedRestaurantId: Int64?
    @Published private(set) var loadedFromDate: String?
    @Published private(set) var loadedToDate: String?

    @Published var leadTimesByRestaurantId: [Int64: Int?] = [:]
    @Published var leadTimeErrorsByRestaurantId: [Int64: String] = [:]
    @Published var isLoadingLeadTimes = false
    @Published var leadTimesErrorMessage: String?

    private var loadedDateKeyByRestaurantId: [Int64: String] = [:]
    private var latestRequestID: UUID?
    private var inFlightRequestKey: String?

    // MARK: - Fetch Operating Hours for All Listed Restaurants

    func fetchAllOperatingHours(
        for stores: [OrderStoreItem],
        date: Date = Date()
    ) async {
        struct FetchTarget {
            let restaurantId: Int64
            let dateString: String
            let dateKey: String
        }

        let targets: [FetchTarget] = stores.compactMap { store in
            guard let restaurantId = Int64(store.id), restaurantId > 0 else { return nil }
            let storeTZ = AppTimeManager.shared.resolveTimeZone(
                identifier: store.timeZoneIdentifier,
                storeName: store.name
            )
            let dateString = AppTimeManager.shared.apiDateString(for: date, in: storeTZ)
            let dateKey = "\(dateString)_\(dateString)"

            if loadedDateKeyByRestaurantId[restaurantId] == dateKey,
               calendarsByRestaurantId[restaurantId] != nil {
                return nil
            }
            if loadingRestaurantIds.contains(restaurantId) {
                return nil
            }
            return FetchTarget(restaurantId: restaurantId, dateString: dateString, dateKey: dateKey)
        }

        guard !targets.isEmpty else { return }

        for target in targets {
            loadingRestaurantIds.insert(target.restaurantId)
            errorsByRestaurantId.removeValue(forKey: target.restaurantId)
        }

        await withTaskGroup(of: (FetchTarget, Result<RestaurantCalendarResponse, Error>).self) { group in
            for target in targets {
                group.addTask {
                    do {
                        let response: RestaurantCalendarResponse = try await LSNetworkManager.shared.get(
                            LSAPIEndpoints.getRestaurantOperatingHours(restaurantId: target.restaurantId),
                            parameters: [
                                "from": target.dateString,
                                "to": target.dateString
                            ],
                            apiType: .olo,
                            requiresAuth: false
                        )
                        return (target, .success(response))
                    } catch {
                        return (target, .failure(error))
                    }
                }
            }

            for await (target, result) in group {
                loadingRestaurantIds.remove(target.restaurantId)
                guard !Task.isCancelled else { continue }

                switch result {
                case .success(let response):
                    calendarsByRestaurantId[target.restaurantId] = response.calendar
                    loadedDateKeyByRestaurantId[target.restaurantId] = target.dateKey
                    errorsByRestaurantId.removeValue(forKey: target.restaurantId)
                    LSLogger.info(
                        "Operating hours fetched for store \(target.restaurantId) (\(target.dateString)). Calendars: \(response.calendar.count)"
                    )
                case .failure(let error):
                    if error is CancellationError { continue }
                    if let networkError = error as? LSNetworkError {
                        errorsByRestaurantId[target.restaurantId] = networkError.customerDisplayMessage
                    } else if error is URLError {
                        errorsByRestaurantId[target.restaurantId] = "Please check your internet connection."
                    } else {
                        errorsByRestaurantId[target.restaurantId] = error.localizedDescription
                    }
                    LSLogger.error("Operating hours fetch failed for store \(target.restaurantId): \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - Fetch Restaurant Operating Hours API (Single Store)

    func fetchOperatingHours(
        for restaurantId: Int64,
        date: Date = Date(),
        endDate: Date? = nil,
        timeZone: TimeZone
    ) async {
        let from = AppTimeManager.shared.apiDateString(for: date, in: timeZone)
        let to = AppTimeManager.shared.apiDateString(for: endDate ?? date, in: timeZone)
        await fetchOperatingHours(restaurantId: restaurantId, from: from, to: to)
    }

    func fetchOperatingHours(
        restaurantId: Int64,
        from: String,
        to: String
    ) async {
        // Validate restaurant ID
        guard restaurantId > 0 else {
            errorMessage = "Invalid restaurant ID."
            return
        }

        // Validate date format
        guard isValidDate(from), isValidDate(to) else {
            errorMessage = "Invalid date format. Use yyyyMMdd."
            return
        }

        // Validate date range
        guard from <= to else {
            errorMessage = "From date cannot be later than To date."
            return
        }

        let dateKey = "\(from)_\(to)"
        if loadedDateKeyByRestaurantId[restaurantId] == dateKey,
           let cached = calendarsByRestaurantId[restaurantId] {
            restaurantCalendars = cached
            loadedRestaurantId = restaurantId
            loadedFromDate = from
            loadedToDate = to
            errorMessage = nil
            return
        }

        let requestKey = "\(restaurantId)_\(from)_\(to)"
        if isLoading && inFlightRequestKey == requestKey {
            return
        }

        let requestID = UUID()
        latestRequestID = requestID
        inFlightRequestKey = requestKey
        isLoading = true
        errorMessage = nil

        defer {
            if latestRequestID == requestID {
                isLoading = false
                inFlightRequestKey = nil
            }
        }

        do {
            let parameters: [String: String] = [
                "from": from,
                "to": to
            ]

            let response: RestaurantCalendarResponse =
                try await LSNetworkManager.shared.get(
                    LSAPIEndpoints.getRestaurantOperatingHours(
                        restaurantId: restaurantId
                    ),
                    parameters: parameters,
                    apiType: .olo,
                    requiresAuth: false
                )

            guard !Task.isCancelled, latestRequestID == requestID else { return }

            // Store restaurant calendar information
            restaurantCalendars = response.calendar
            calendarsByRestaurantId[restaurantId] = response.calendar
            loadedDateKeyByRestaurantId[restaurantId] = dateKey
            loadedRestaurantId = restaurantId
            loadedFromDate = from
            loadedToDate = to
            errorMessage = nil

            LSLogger.info(
                "Restaurant operating hours fetched successfully for \(restaurantId) (\(from)...\(to)). Calendars: \(response.calendar.count)"
            )
        } catch is CancellationError {
            return
        } catch let error as LSNetworkError {
            guard latestRequestID == requestID else { return }
            errorMessage = error.customerDisplayMessage
        } catch is URLError {
            guard latestRequestID == requestID else { return }
            errorMessage = "Please check your internet connection."
        } catch {
            guard latestRequestID == requestID else { return }
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Processed Operating Hours Helpers

    func processedHours(
        for type: RestaurantCalendarType,
        fallbackTypes: [RestaurantCalendarType] = [.business],
        on date: Date = Date(),
        in timeZone: TimeZone
    ) -> ProcessedOperatingHours {
        RestaurantOperatingHoursProcessor.process(
            calendars: restaurantCalendars,
            preferredType: type,
            fallbackTypes: fallbackTypes,
            for: date,
            in: timeZone
        )
    }

    func processedHoursForOrderType(
        _ orderType: Int,
        on date: Date = Date(),
        in timeZone: TimeZone
    ) -> ProcessedOperatingHours {
        let preferred: RestaurantCalendarType = orderType == 1 ? .delivery : .business
        let fallbacks: [RestaurantCalendarType] = orderType == 1 ? [.business, .dispatch] : []
        return processedHours(for: preferred, fallbackTypes: fallbacks, on: date, in: timeZone)
    }

    func processedHours(
        for store: OrderStoreItem,
        orderType: Int,
        on date: Date = Date()
    ) -> ProcessedOperatingHours? {
        guard let restaurantId = Int64(store.id),
              let calendars = calendarsByRestaurantId[restaurantId] else {
            return nil
        }
        let storeTZ = AppTimeManager.shared.resolveTimeZone(
            identifier: store.timeZoneIdentifier,
            storeName: store.name
        )
        let dateString = AppTimeManager.shared.apiDateString(for: date, in: storeTZ)
        let expectedKey = "\(dateString)_\(dateString)"
        guard loadedDateKeyByRestaurantId[restaurantId] == expectedKey else {
            return nil
        }
        let preferred: RestaurantCalendarType = orderType == 1 ? .delivery : .business
        let fallbacks: [RestaurantCalendarType] = orderType == 1 ? [.business, .dispatch] : []
        return RestaurantOperatingHoursProcessor.process(
            calendars: calendars,
            preferredType: preferred,
            fallbackTypes: fallbacks,
            for: date,
            in: storeTZ
        )
    }

    // MARK: - Fetch Estimated Lead Times (ASAP)

    func fetchEstimatedLeadTimes(for stores: [OrderStoreItem]) async {
        var vendorIds: [Int64] = []
        for store in stores {
            if let restaurantId = Int64(store.id.trimmingCharacters(in: .whitespacesAndNewlines)),
               restaurantId > 0 {
                vendorIds.append(restaurantId)
            }
        }
        await fetchEstimatedLeadTimes(vendorIds: vendorIds)
    }

    func fetchEstimatedLeadTimes(for restaurants: [Restaurant]) async {
        var vendorIds: [Int64] = []
        for restaurant in restaurants {
            if let rawId = restaurant.id, rawId > 0 {
                vendorIds.append(Int64(rawId))
            }
        }
        await fetchEstimatedLeadTimes(vendorIds: vendorIds)
    }

    func fetchEstimatedLeadTimes(vendorIds: [Int64]) async {
        var seen = Set<Int64>()
        let uniqueIds = vendorIds.filter { $0 > 0 && seen.insert($0).inserted }
        guard !uniqueIds.isEmpty else { return }
        guard !isLoadingLeadTimes else { return }

        isLoadingLeadTimes = true
        leadTimesErrorMessage = nil

        defer {
            isLoadingLeadTimes = false
        }

        // OLO accepts 1...100 vendorids per request
        let batchSize = 100
        var startIndex = 0

        while startIndex < uniqueIds.count {
            let endIndex = min(startIndex + batchSize, uniqueIds.count)
            let batch = Array(uniqueIds[startIndex..<endIndex])
            startIndex = endIndex

            do {
                let requestBody = EstimatedLeadTimesRequest(vendorIds: batch)
                let response: EstimatedLeadTimesResponse =
                    try await LSNetworkManager.shared.post(
                        LSAPIEndpoints.getEstimatedLeadTimes(),
                        body: requestBody,
                        parameters: nil,
                        apiType: .olo,
                        requiresAuth: false
                    )

                guard !Task.isCancelled else { return }

                for entry in response.leadtimes {
                    leadTimesByRestaurantId[entry.vendorid] = entry.totalminutes
                    leadTimeErrorsByRestaurantId.removeValue(forKey: entry.vendorid)
                }

                for err in response.errors {
                    if let errVendorId = err.vendorid {
                        let msg = err.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Lead time unavailable."
                        leadTimeErrorsByRestaurantId[errVendorId] = msg
                    }
                }

                LSLogger.info(
                    "Estimated lead times fetched: quotes=\(response.leadtimes.count), partialErrors=\(response.errors.count)"
                )
            } catch is CancellationError {
                return
            } catch let error as LSNetworkError {
                leadTimesErrorMessage = error.customerDisplayMessage
                LSLogger.error(
                    "Lead Times API Error: status=\(error.statusCode.map(String.init) ?? "n/a"), OLO num=\(error.oloErrorNumber.map(String.init) ?? "none")"
                )
            } catch is URLError {
                leadTimesErrorMessage = "Please check your internet connection."
                LSLogger.error("Lead Times API Error: offline")
            } catch {
                leadTimesErrorMessage = error.localizedDescription
                LSLogger.error("Lead Times API Error: \(error.localizedDescription)")
            }
        }
    }

    func estimatedLeadTimeMinutes(for restaurantId: Int64) -> Int? {
        guard let stored = leadTimesByRestaurantId[restaurantId],
              let minutes = stored, minutes > 0 else {
            return nil
        }
        return minutes
    }

    func hasLeadTimeQuote(for restaurantId: Int64) -> Bool {
        leadTimesByRestaurantId[restaurantId] != nil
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
