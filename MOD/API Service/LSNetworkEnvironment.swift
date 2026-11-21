//
//  NetworkEnviroment.swift
//  MOD
//
//  Created by Rajpal singh on 19/11/26.
//

import Foundation

// Network class
enum LSNetworkEnvironment {
    case develpment(api: API)
    case production(api: API)
    
    enum API {
        case olo
        case alais
    }
    
    enum Enviroment {
        case development
        case production
    }
    
    var api: API {
        switch self {
        case .develpment(let api), .production(let api):
            return api
        }
    }
    
    func baseURL(for api: API) -> String {
        switch(api, self) {
        case(.olo, .develpment):
            return ""
            
        case (.olo, .production):
            return ""
            
        case(.alais, .production):
            return ""
            
        case (.alais, .develpment):
            return ""
            
        }
    }
}




