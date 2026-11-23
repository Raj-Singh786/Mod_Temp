//
//  LSNetworkEnvironment.swift
//  MOD
//
//  Created by Rajpal singh on 19/11/26.
//

import Foundation

enum LSNetworkEnvironment {
    case development(api: API)
    case staging(api: API)
    case preProd(api: API)
    case production(api: API)
    
    enum API {
        case olo
        case lonestar
        case alias
    }
    
    var api: API {
        switch self {
        case .development(let api),
             .staging(let api),
             .preProd(let api),
             .production(let api):
            return api
        }
    }
    
    func baseURL(for api: API) -> String {
        switch (api, self) {
        case (.olo, .development):
            return "https://api-dev.modpizza.com"
        case (.olo, .staging):
            return "https://api-staging.modpizza.com"
        case (.olo, .preProd):
            return "https://api-preprod.modpizza.com"
        case (.olo, .production):
            return "https://api.modpizza.com"
            
        case (.lonestar, .development):
            return "https://sv.smartwitness.co"
        case (.lonestar, .staging):
            return "https://sv.smartwitness.co"
        case (.lonestar, .preProd):
            return "https://sv.smartwitness.co"
        case (.lonestar, .production):
            return "https://sv.smartwitness.co"
            
        case (.alias, _):
            return "https://api.modpizza.com"
        }
    }
}
