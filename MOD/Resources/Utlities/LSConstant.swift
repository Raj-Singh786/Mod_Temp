//
//  LSConstant.swift
//  MOD
//
//  Created by Rajpal singh on 20/11/26.
//

// MARK: - Application Constants

import UIKit

/// Centralized constants for the application
struct LSConstants {
    // Base struct - all constants are in nested structs via extension
}

extension LSConstants {
    
    /// UI-related constants
    struct UI {
        static let alertTitle = "Alert"
        static let okButton = "OK"
        static let errorTitle = "Error"
        static let unauthorizedUserMessage = "Unauthorized user"
    }
    
    /// File handling constants
    struct File {
        static let maxFileSizeMB: Double = 5.0
        static let imageCompressionQuality: CGFloat = 0.8
    }
    
    /// UserDefaults key constants
    struct UserDefaultsKeys {
        static let username = "username"
        static let password = "password"
        static let lastDeviceToken = "lastDeviceToken"
    }
    
    /// Error domain constants
    struct ErrorDomain {
        static let httpError = "HTTPError"
        static let invalidResponse = "Invalid Response"
        static let networkError = "NetworkError"
    }
    
    /// Common user-facing strings
    struct Strings {
        struct Auth {
            static let unauthorizedUser = "Unauthorized user"
            static let loginFailed = "Login failed. Please try again."
        }
        
        struct Profile {
            static let deleteProfilePicture = "Delete Profile Picture"
            static let confirmDelete = "Are you sure you want to delete your profile picture?"
            static let cancel = "Cancel"
            static let delete = "Delete"
        }
        
        struct Common {
            static let ok = "OK"
            static let cancel = "Cancel"
            static let delete = "Delete"
            static let save = "Save"
            static let edit = "Edit"
            static let done = "Done"
        }
    }
    
    /// API Keys and external service configurations
    struct APIKeys {
        /// Loads SecureKeys.plist from Config folder
        /// Tries bundle first, then Documents directory (for flexibility)
        private static func loadSecureKeys() -> [String: Any]? {
            // Try loading from app bundle (if added to Xcode project)
            // Method 1: Try with directory parameter
            if let bundlePath = Bundle.main.path(forResource: "SecureKeys", ofType: "plist", inDirectory: "Config"),
               let plistData = NSDictionary(contentsOfFile: bundlePath) as? [String: Any] {
                LSLogger.debug("Loaded SecureKeys.plist from bundle (with directory)")
                return plistData
            }
            
            // Method 2: Try direct path in bundle
            if let bundlePath = Bundle.main.path(forResource: "SecureKeys", ofType: "plist"),
               let plistData = NSDictionary(contentsOfFile: bundlePath) as? [String: Any] {
                LSLogger.debug("Loaded SecureKeys.plist from bundle (direct)")
                return plistData
            }
            
            // Method 3: Try loading from Documents/Config directory (for external file management)
            let fileManager = FileManager.default
            if let documentsURL = try? fileManager.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: false) {
                let secureKeysPath = documentsURL.appendingPathComponent("Config/SecureKeys.plist")
                if fileManager.fileExists(atPath: secureKeysPath.path),
                   let plistData = NSDictionary(contentsOf: secureKeysPath) as? [String: Any] {
                    LSLogger.debug("Loaded SecureKeys.plist from Documents directory")
                    return plistData
                }
            }
            
            // Fallback: Try Info.plist for backward compatibility
            if let infoPlist = Bundle.main.infoDictionary {
                LSLogger.debug("Using Info.plist as fallback for SecureKeys")
                return infoPlist
            }
            
            return nil
        }
        
        /// Google Maps SDK API Key
        /// Reads from SecureKeys.plist in Config folder (secure, not committed to git)
        /// Falls back to Info.plist for backward compatibility
        /// Supports environment-specific keys via build configurations
        static var googleMapsAPIKey: String {
            guard let secureKeys = loadSecureKeys() else {
                LSLogger.error("SecureKeys.plist not found in Config folder or Info.plist")
                fatalError("GMSApiKey must be set in Config/SecureKeys.plist or Info.plist")
            }
            
            // Determine which key to use based on build configuration
            #if DEVELOPMENT
            let keyName = "GMSApiKey_Development"
            #elseif QA
            let keyName = "GMSApiKey_QA"
            #elseif PREPROD
            let keyName = "GMSApiKey_PreProd"
            #else
            let keyName = "GMSApiKey"
            #endif
            
            // Try environment-specific key first
            if let envKey = secureKeys[keyName] as? String, !envKey.isEmpty {
                return envKey
            }
            
            // Fallback to default key
            guard let key = secureKeys["GMSApiKey"] as? String, !key.isEmpty else {
                LSLogger.error("GMSApiKey not found in SecureKeys.plist or Info.plist")
                fatalError("GMSApiKey must be set in Config/SecureKeys.plist or Info.plist")
            }
            return key
        }
    }
}

