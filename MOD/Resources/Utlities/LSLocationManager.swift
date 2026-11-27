//
//  LSLocationManager.swift
//  MOD
//
//  Created by Rajpal singh on 20/11/26.
//

import Foundation
import UIKit
import CoreLocation
import Combine

final class LSLocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    
    // MARK: - Singleton
    static let shared = LSLocationManager()
    
    // MARK: - CoreLocation Manager
    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()
    
    // MARK: - Published Properties for SwiftUI Views
    @Published var location: CLLocation? = nil
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var currentPlacemark: CLPlacemark? = nil
    @Published var currentAddress: String = ""
    @Published var currentCityState: String = ""
    @Published var isUpdatingLocation: Bool = false
    
    // MARK: - Init
    override private init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        locationManager.distanceFilter = 50 // Updates every 50 meters to preserve battery
        authorizationStatus = locationManager.authorizationStatus
        LSLogger.info("LSLocationManager initialized with status: \(authorizationStatus.rawValue)")
    }
    
    // MARK: - Public API
    
    /// Request When-In-Use Location permission (recommended by Apple HIG)
    func requestLocationPermission() {
        LSLogger.info("Requesting when-in-use location authorization...")
        locationManager.requestWhenInUseAuthorization()
    }
    
    /// Start receiving continuous location updates
    func startLocationUpdates() {
        guard CLLocationManager.locationServicesEnabled() else {
            LSLogger.warning("Location services are disabled on device")
            return
        }
        
        let currentStatus = locationManager.authorizationStatus
        guard currentStatus == .authorizedWhenInUse || currentStatus == .authorizedAlways else {
            LSLogger.warning("Cannot start location updates; authorization status is \(currentStatus.rawValue)")
            return
        }
        
        isUpdatingLocation = true
        locationManager.startUpdatingLocation()
        LSLogger.info("Started location updates")
    }
    
    /// Request a single one-shot location fix
    func requestCurrentLocation() {
        guard CLLocationManager.locationServicesEnabled() else {
            LSLogger.warning("Location services are disabled on device")
            return
        }
        locationManager.requestLocation()
    }
    
    /// Stop receiving location updates
    func stopLocationUpdates() {
        locationManager.stopUpdatingLocation()
        isUpdatingLocation = false
        LSLogger.info("Stopped location updates")
    }
    
    // MARK: - CLLocationManagerDelegate
    
    // iOS 14+ authorization change callback
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        LSLogger.info("Location authorization changed: \(status.rawValue)")
        
        DispatchQueue.main.async {
            self.authorizationStatus = status
            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                self.startLocationUpdates()
            case .denied, .restricted:
                self.stopLocationUpdates()
            case .notDetermined:
                break
            @unknown default:
                break
            }
        }
    }
    
    // Legacy authorization callback for iOS 13 and earlier
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        DispatchQueue.main.async {
            self.authorizationStatus = status
            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                self.startLocationUpdates()
            case .denied, .restricted:
                self.stopLocationUpdates()
            case .notDetermined:
                break
            @unknown default:
                break
            }
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let newLocation = locations.last else { return }
        
        // Filter out cached / inaccurate readings
        if newLocation.horizontalAccuracy < 0 { return }
        
        DispatchQueue.main.async {
            self.location = newLocation
        }
        
        LSLogger.debug("New location: \(newLocation.coordinate.latitude), \(newLocation.coordinate.longitude) (accuracy: \(newLocation.horizontalAccuracy)m)")
        
        // Reverse geocode to get city, state and address
        reverseGeocode(newLocation)
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        LSLogger.error("Failed to get location: \(error.localizedDescription)")
    }
    
    // MARK: - Reverse Geocoding
    
    private func reverseGeocode(_ location: CLLocation) {
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            guard let self = self else { return }
            
            if let error = error {
                LSLogger.warning("Reverse geocoding error: \(error.localizedDescription)")
                return
            }
            
            if let placemark = placemarks?.first {
                DispatchQueue.main.async {
                    self.currentPlacemark = placemark
                    
                    let streetNumber = placemark.subThoroughfare ?? ""
                    let streetName = placemark.thoroughfare ?? ""
                    let street = [streetNumber, streetName].filter { !$0.isEmpty }.joined(separator: " ")
                    let city = placemark.locality ?? placemark.subLocality ?? ""
                    let state = placemark.administrativeArea ?? ""
                    
                    // "Seattle, WA"
                    self.currentCityState = [city, state].filter { !$0.isEmpty }.joined(separator: ", ")
                    
                    // Full address
                    let full = [street, city, state].filter { !$0.isEmpty }.joined(separator: ", ")
                    self.currentAddress = full.isEmpty ? (placemark.name ?? "") : full
                    
                    LSLogger.info("Reverse geocoded location: \(self.currentAddress) [\(self.currentCityState)]")
                }
            }
        }
    }
}
