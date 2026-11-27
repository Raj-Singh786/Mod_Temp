//
//  OrderSetUPModel.swift
//  MOD
//
//  Created by Rajpal singh on 25/11/26.
//

import Foundation

// MARK: - Restaurant Operating Hours Response

struct RestaurantOperatingHoursResponse: Decodable {
    let calendar: [RestaurantCalendar]
}

// MARK: - Restaurant Calendar

struct RestaurantCalendar: Decodable {
    let label: String
    let type: String
    let ranges: [RestaurantOperatingHoursRange]
}

// MARK: - Operating Hours Range

struct RestaurantOperatingHoursRange: Decodable {
    let start: String
    let end: String
    let weekday: String
}
