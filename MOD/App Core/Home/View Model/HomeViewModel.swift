//
//  HomeViewModel.swift
//  MOD
//
//  Created by Rajpal singh on 23/11/26.
//

import SwiftUI
import Combine
import CoreLocation

@MainActor
final class HomeViewModel: ObservableObject {
    
    // MARK: - Published Properties
    @Published var nearbyResturants: [Restaurant] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    
    
    @Published var menu: MenuResponse?
    @Published var isMenuLoading = false
    @Published private(set) var menuResturentId: String?
    
    // MARK: - Computed Properties
    
    /// Returns the most nearest restaurant (index 0 after sorting)
    var nearestRestaurant: Restaurant? {
        nearbyResturants.first
    }
    
    // MARK: - API Calls
    
    /// Fetches nearby restaurants from API and sorts them so the nearest is on top
    func fetchNearbyResturants(latitude: Double, longitude: Double, radius: Double = 25.0) async {
        guard !isLoading else { return }
        
        guard (-90...90).contains(latitude), (-180...180).contains(longitude),
              radius > 0 else {
            errorMessage = "Invalid location coordinates."
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        defer {
            isLoading = false
        }
        
        do {
            let parameters: [String: String] = [
                "lat": "\(latitude)",
                "long": "\(longitude)",
                "radius": "\(radius)"
            ]
            
            let response: NearByResturentsModel = try await LSNetworkManager.shared.get(
                LSAPIEndpoints.findNearbyResturants(),
                parameters: parameters,
                apiType: .olo,
                requiresAuth: false
            )
            
            let userLoc = CLLocation(latitude: latitude, longitude: longitude)
            var list = response.restaurants ?? []
            
            // Sort restaurants by distance ascending: most nearest restaurant on top (index 0)
            list.sort { r1, r2 in
                let d1: Double = {
                    if let lat1 = r1.latitude, let lon1 = r1.longitude {
                        return userLoc.distance(from: CLLocation(latitude: lat1, longitude: lon1))
                    } else if let dist = r1.distance {
                        return Double(dist)
                    }
                    return Double.greatestFiniteMagnitude
                }()
                let d2: Double = {
                    if let lat2 = r2.latitude, let lon2 = r2.longitude {
                        return userLoc.distance(from: CLLocation(latitude: lat2, longitude: lon2))
                    } else if let dist = r2.distance {
                        return Double(dist)
                    }
                    return Double.greatestFiniteMagnitude
                }()
                return d1 < d2
            }
            
            nearbyResturants = list
            LSLogger.info("Nearby Restaurants Count: \(nearbyResturants.count). Nearest is: \(nearestRestaurant?.displayName ?? "none")")
        } catch {
            if let networkError = error as? LSNetworkError {
                errorMessage = networkError.customerDisplayMessage
            } else {
                errorMessage = error.localizedDescription
            }
            LSLogger.error("Nearby Restaurants API Error: \(error.localizedDescription)")
        }
    }
    
    
    
    func fetchMenu(for resturentId: String) async {
        guard !isMenuLoading else { return }

        let trimmedId = resturentId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty else {
            errorMessage = "Invalid restaurant."
            return
        }

        isMenuLoading = true
        errorMessage = nil

        defer {
            isMenuLoading = false
        }

        do {
            let response: MenuResponse = try await LSNetworkManager.shared.get(
                LSAPIEndpoints.fetchMenuByResturentId(for: trimmedId),
                parameters: nil,
                apiType: .olo,
                requiresAuth: false
            )

            // Ignore the result if the task was cancelled (e.g. user left the screen)
            guard !Task.isCancelled else { return }

            menu = response
            menuResturentId = trimmedId

            let categoryCount = response.categories?.count ?? 0
            let productCount = response.categories?.reduce(0) { $0 + ($1.products?.count ?? 0) } ?? 0
            LSLogger.info("Menu loaded for restaurant \(trimmedId): \(categoryCount) categories, \(productCount) products")
        } catch is CancellationError {
            return
        } catch {
            if let networkError = error as? LSNetworkError {
                errorMessage = networkError.customerDisplayMessage
                LSLogger.error("Menu API Error: status=\(networkError.statusCode.map(String.init) ?? "n/a"), OLO num=\(networkError.oloErrorNumber.map(String.init) ?? "none")")
            } else if let urlError = error as? URLError, urlError.code == .notConnectedToInternet {
                errorMessage = "No internet connection."
                LSLogger.error("Menu API Error: offline")
            } else {
                errorMessage = error.localizedDescription
                LSLogger.error("Menu API Error: \(error.localizedDescription)")
            }
        }
    }
    
    
    
    
    
    
    // MARK: - Mapper Helper for OrderSetupView
    
    /// Converts the dynamic [Restaurant] list into [OrderStoreItem] for OrderSetupView
    func orderStoreItems(userLocation: CLLocation?) -> [OrderStoreItem] {
        guard !nearbyResturants.isEmpty else { return [] }
        
        return nearbyResturants.enumerated().map { index, restaurant in
            let id = String(restaurant.id ?? (index + 1))
            let name = restaurant.storename ?? restaurant.name ?? "MOD Pizza"
            let city = restaurant.city ?? ""
            let state = restaurant.state ?? ""
            let cityState = [city, state].filter { !$0.isEmpty }.joined(separator: ", ")
            
            // Format distance string
            let distanceString: String = {
                if let userLoc = userLocation, let lat = restaurant.latitude, let lon = restaurant.longitude {
                    let distMeters = userLoc.distance(from: CLLocation(latitude: lat, longitude: lon))
                    let miles = distMeters / 1609.34
                    return String(format: "%.1f mi", miles)
                } else if let dist = restaurant.distance {
                    return "\(dist) mi"
                }
                return index == 0 ? "0.4 mi" : "Nearby"
            }()
            
            // Format full address
            let address = restaurant.fullAddress.isEmpty ? (restaurant.streetaddress ?? "") : restaurant.fullAddress
            
            // Format hours
            let openTime = "9:00 AM"
            let closeTime = "10:00 PM"
            let hours = AppTimeManager.shared.storeHoursLiveString(
                storeName: name,
                openTime: openTime,
                closeTime: closeTime
            )
            
            let isAvailable = restaurant.isavailable ?? true
            let isOpen = restaurant.iscurrentlyopen ?? true
            let statusText = !isAvailable ? "Not accepting orders" : (isOpen ? "Open now" : "Scheduled only")
            
            let deliveryFeeText: String = {
                if restaurant.candeliver == true {
                    if let fee = restaurant.deliveryfee {
                        return String(format: "Delivery $%.2f", fee)
                    }
                    return "Delivery available"
                }
                return "No delivery"
            }()
            
            let prepTime = restaurant.cateringleadtimeminutes != nil ? "~\(restaurant.cateringleadtimeminutes!) min prep" : "~15 min prep"
            
            return OrderStoreItem(
                id: id,
                name: name,
                cityState: cityState,
                distance: distanceString,
                isNearest: index == 0, // Most nearest is at index 0
                address: address,
                hours: hours,
                pickupText: restaurant.canpickup == true ? "Pickup" : "No pickup",
                deliveryFeeText: deliveryFeeText,
                prepTimeText: prepTime,
                statusText: statusText,
                isAvailable: isAvailable
            )
        }
    }
}
