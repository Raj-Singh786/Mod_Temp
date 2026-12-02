//
//  OrderSetUPModel.swift
//  MOD
//
//  Created by Rajpal singh on 25/11/26.
//

import Foundation

// MARK: - Restaurant Calendar Response

typealias RestaurantOperatingHoursResponse = RestaurantCalendarResponse
typealias RestaurantOperatingHoursRange = RestaurantCalendarRange

struct RestaurantCalendarResponse: Codable, Equatable {
    let calendar: [RestaurantCalendar]

    enum CodingKeys: String, CodingKey {
        case calendar = "calendar"
    }

    init(calendar: [RestaurantCalendar] = []) {
        self.calendar = calendar
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.calendar = try container.decodeIfPresent([RestaurantCalendar].self, forKey: .calendar) ?? []
    }
}

// MARK: - Restaurant Calendar

struct RestaurantCalendar: Codable, Equatable {
    let label: String
    let type: String
    let ranges: [RestaurantCalendarRange]

    enum CodingKeys: String, CodingKey {
        case label = "label"
        case type = "type"
        case ranges = "ranges"
    }

    init(label: String = "", type: String = "", ranges: [RestaurantCalendarRange] = []) {
        self.label = label
        self.type = type
        self.ranges = ranges
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.label = try container.decodeIfPresent(String.self, forKey: .label) ?? ""
        self.type = try container.decodeIfPresent(String.self, forKey: .type) ?? ""
        self.ranges = try container.decodeIfPresent([RestaurantCalendarRange].self, forKey: .ranges) ?? []
    }
}

// MARK: - Restaurant Calendar Range

struct RestaurantCalendarRange: Codable, Equatable {
    let start: String
    let end: String
    let weekday: String

    enum CodingKeys: String, CodingKey {
        case start = "start"
        case end = "end"
        case weekday = "weekday"
    }

    init(start: String = "", end: String = "", weekday: String = "") {
        self.start = start
        self.end = end
        self.weekday = weekday
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.start = try container.decodeIfPresent(String.self, forKey: .start) ?? ""
        self.end = try container.decodeIfPresent(String.self, forKey: .end) ?? ""
        self.weekday = try container.decodeIfPresent(String.self, forKey: .weekday) ?? ""
    }
}

// MARK: - Estimated Lead Times Request & Response

struct EstimatedLeadTimesRequest: Encodable {
    let vendorIds: [Int64]

    enum CodingKeys: String, CodingKey {
        case vendorIds = "vendorids"
    }
}

struct EstimatedLeadTimesResponse: Codable, Equatable {
    let leadtimes: [RestaurantLeadTime]
    let errors: [RestaurantLeadTimeError]

    enum CodingKeys: String, CodingKey {
        case leadtimes
        case errors
    }

    init(
        leadtimes: [RestaurantLeadTime] = [],
        errors: [RestaurantLeadTimeError] = []
    ) {
        self.leadtimes = leadtimes
        self.errors = errors
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.leadtimes = try container.decodeIfPresent([RestaurantLeadTime].self, forKey: .leadtimes) ?? []
        self.errors = try container.decodeIfPresent([RestaurantLeadTimeError].self, forKey: .errors) ?? []
    }
}

struct RestaurantLeadTime: Codable, Equatable {
    let vendorid: Int64
    let totalminutes: Int?
}

struct RestaurantLeadTimeError: Codable, Equatable {
    let vendorid: Int64?
    let num: Int?
    let message: String?
}
