//
//  LSAddressFetcher.swift
//  MOD
//
//  Created by Rajpal singh on 20/11/26.
//

import Foundation
import CoreLocation
import GoogleMaps
class GeocoderManager {
    static let shared = GMSGeocoder()
    
    private init() {}
}
private let addressCacheQueue = DispatchQueue(label: "com.mod.addressCacheQueue", attributes: .concurrent)
private var addressCache = [Coordinate: String]()

class LSAddressFetcher {
    
    func getAddressFromCoordinates(latitude: CLLocationDegrees, longitude: CLLocationDegrees, completion: @escaping (String?, Error?) -> Void) {
        let coordinate = Coordinate(latitude: latitude, longitude: longitude)
        
        var cachedAddress: String?
        addressCacheQueue.sync {
            if let cachedKey = addressCache.keys.first(where: { $0.latitude == latitude && $0.longitude == longitude }) {
                cachedAddress = addressCache[cachedKey]
            }
        }
        
        if let cached = cachedAddress {
            LSLogger.debug("Found cached address for (\(latitude), \(longitude)): \(cached)")
            completion(cached, nil)
            return
        }
        
        GeocoderManager.shared.reverseGeocodeCoordinate(CLLocationCoordinate2DMake(latitude, longitude)) { (response, error) in
            if let error = error {
                LSLogger.warning("Geocoding failed: \(error.localizedDescription)")
                completion(nil, error)
                return
            }
            if let gmsAddress = response?.firstResult(), let address = gmsAddress.lines?.first {
                addressCacheQueue.async(flags: .barrier) {
                    addressCache[coordinate] = address
                }
                completion(address, nil)
            } else {
                completion(nil, nil)
            }
        }
    }
}

struct Coordinate: Hashable {
       let latitude: CLLocationDegrees
       let longitude: CLLocationDegrees
       
       // Initialize with CLLocationCoordinate2D
       init(latitude: CLLocationDegrees, longitude: CLLocationDegrees) {
           self.latitude = latitude
           self.longitude = longitude
       }
       
       // Provide a method to convert back to CLLocationCoordinate2D
       func toCLLocationCoordinate2D() -> CLLocationCoordinate2D {
           return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
       }
       
       // Implement Hashable protocol requirements
       func hash(into hasher: inout Hasher) {
           hasher.combine(latitude)
           hasher.combine(longitude)
       }
       
       static func == (lhs: Coordinate, rhs: Coordinate) -> Bool {
           return lhs.latitude == rhs.latitude && lhs.longitude == rhs.longitude
       }
   }

