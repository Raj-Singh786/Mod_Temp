//
//  NetworkManager.swift
//  MOD
//
//  Created by Rajpal singh on 19/11/26.
//

import Foundation
import UIKit
import AVFoundation

struct LSErrorDetails: Codable {
    let details: String?
    let message: String?
}

struct LSAPIEndpoints {
    
    static func sansataBaseUrl() -> String {
#if DEVELOPMENT
       return "https://sv.smartwitness.co"
#elseif QA
        return "https://sv.smartwitness.co"
#elseif PREPROD
        return "https://sv.smartwitness.co"
#else
        return "https://sv.smartwitness.co"
#endif

    }
    
    static func getAllRestaurants() -> String {
        return "restaurants"
    }
    

    static func findNearbyResturants() -> String {
        return "restaurants/near"
    }
        
    
    
    static func fetchMenuByRestaurantId(for restaurantId: String) -> String {
        return "restaurants/\(restaurantId)/menu"
    }
    
    static func fetchFavouriteInYourArea(for restaurantId: String) -> String {
        return "restaurants/\(restaurantId)/localfavorites"
    }
    
    
    static func getModifierForProduct(for productId: String) -> String {
        return "products/\(productId)/modifiers"
    }
    
    
    
    static func getRestaurantOperatingHours(restaurantId: Int64) -> String {
        return "restaurants/\(restaurantId)/calendars"
    }

    static func createBasket() -> String {
        return "baskets/create"
    }
    
    
    static func addProductToBasket(basketId: String) -> String {
        return "baskets/\(basketId)/products"
    }
    
    
    static func retrieveBasket(basketId: String) -> String {
         return "baskets/\(basketId)"
     }
    

    static func updateProductInBasket(basketId: String, basketProductId: Int64) -> String {
        return "baskets/\(basketId)/products/\(basketProductId)"
    }
    

    static func removeProductFromBasket(basketId: String, basketProductId: Int64) -> String {
        return "baskets/\(basketId)/products/\(basketProductId)"
    }
    

    static func timeWanted(basketId: String) -> String {
        return "baskets/\(basketId)/timewanted"
    }
    

    static func retrieveCrossSellItems(basketId: String) -> String {
        return "baskets/\(basketId)/upsell"
    }
    

    static func transferBasket(basketId: String) -> String {
        return "baskets/\(basketId)/transfer"
    }
    

    static func retrieveBillingSchemes(basketId: String) -> String {
        return "baskets/\(basketId)/billingschemes"
    }
    

    static func retrieveBillingScheme(basketId: String, billingSchemeId: Int64) -> String {
        return "baskets/\(basketId)/billingschemes/\(billingSchemeId)"
    }
    

    static func getEstimatedLeadTimes() -> String {
        return "restaurants/capacity/leadtimes"
    }
}






// MARK: - Empty Response

/// Use this model for endpoints that return HTTP 204 or an empty success body.
struct LSEmptyResponse: Decodable {
    init() { }

    init(from decoder: Decoder) throws {
        self.init()
    }
}

// MARK: - OLO Error Payload

/// OLO's documented error payload. `code` is deprecated by OLO; use `num`.
struct OLOErrorResponse: Decodable {
    let code: Int?
    let message: String?
    let num: Int?
}

enum OLOErrorCategory {
    case technical       // OLO num: 1...199
    case customerFriendly // OLO num: 200...299
}

// MARK: - Network Error

enum LSNetworkError: LocalizedError {
    case invalidBaseURL(String)
    case invalidResponse
    case missingTokenProvider
    case missingAccessToken
    case emptyResponse
    case missingRedirectURL
    case http(
        statusCode: Int,
        message: String,
        oloErrorNumber: Int?,
        retryAfter: TimeInterval?
    )

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "The server address is invalid. Please try again later."
        case .invalidResponse:
            return "The server returned an invalid response."
        case .missingTokenProvider:
            return "Authentication is not configured."
        case .missingAccessToken:
            return "Your session has expired. Please sign in again."
        case .emptyResponse:
            return "The server returned an empty response."
        case .missingRedirectURL:
            return "The server returned a redirect without a valid redirect URL."
        case let .http(_, message, _, _):
            return message
        }
    }

    var statusCode: Int? {
        guard case let .http(statusCode, _, _, _) = self else { return nil }
        return statusCode
    }

    var oloErrorNumber: Int? {
        guard case let .http(_, _, number, _) = self else { return nil }
        return number
    }

    var oloErrorCategory: OLOErrorCategory? {
        guard let number = oloErrorNumber else { return nil }

        switch number {
        case 1...199:
            return .technical
        case 200...299:
            return .customerFriendly
        default:
            return nil
        }
    }

    var retryAfter: TimeInterval? {
        guard case let .http(_, _, _, interval) = self else { return nil }
        return interval
    }

    /// Use this for customer-facing UI. Technical OLO errors (1...199)
    /// should be logged/handled by the integration, not shown directly to customers.
    var customerDisplayMessage: String {
        if let number = oloErrorNumber, (1...199).contains(number) {
            return "We couldn't complete your request. Please try again later."
        }
        return errorDescription ?? "Something went wrong. Please try again."
    }
}

// MARK: - Network Manager

final class LSNetworkManager {

    static let shared = LSNetworkManager()

    // IMPORTANT:
    // `environment.baseURL(for: .olo)` must resolve to your MOD BACKEND URL.
    // Do not point the iOS app directly to OLO's Ordering API URL.
    // OLO Signature Client Secret must remain on your MOD backend.
    private var environment: LSNetworkEnvironment

    private let session: URLSession
    private let jsonEncoder: JSONEncoder
    private let jsonDecoder: JSONDecoder

    /// The provider should return the current MOD customer access token.
    /// It should refresh an expired token when your authentication system requires it.
    typealias AccessTokenProvider = () async throws -> String?
    private var accessTokenProvider: AccessTokenProvider?

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = true

        self.session = URLSession(configuration: configuration)
        self.jsonEncoder = JSONEncoder()
        self.jsonDecoder = JSONDecoder()

        // Preserve the build-environment mapping from your existing project.
        // The API selected by `apiType` (default `.olo`) must resolve to MOD Backend.
        #if DEVELOPMENT
        self.environment = .development(api: .lonestar)
        #elseif QA
        self.environment = .staging(api: .lonestar)
        #elseif PREPROD
        self.environment = .preProd(api: .lonestar)
        #else
        self.environment = .production(api: .olo)
        #endif
    }

    // MARK: - Authentication Configuration

    /// Configure this once after your MOD authentication/session manager is available.
    /// Example:
    /// LSNetworkManager.shared.configureAccessTokenProvider {
    ///     return await YourAuthManager.shared.currentAccessToken()
    /// }
    func configureAccessTokenProvider(_ provider: @escaping AccessTokenProvider) {
        accessTokenProvider = provider
    }

    func clearAccessTokenProvider() {
        accessTokenProvider = nil
    }

    private func currentAccessToken() async throws -> String {
        guard let accessTokenProvider else {
            throw LSNetworkError.missingTokenProvider
        }

        guard let token = try await accessTokenProvider(), !token.isEmpty else {
            throw LSNetworkError.missingAccessToken
        }

        return token
    }

    // MARK: - Connectivity

    private func ensureConnectivityOrThrow() throws {
        guard NetworkMonitor.shared.isConnected else {
            throw URLError(.notConnectedToInternet)
        }
    }

    // MARK: - Request Builder

    private func createRequest(
        endpoint: String,
        method: String,
        parameters: [String: String]? = nil,
        bodyData: Data? = nil,
        contentType: String? = "application/json",
        apiType: LSNetworkEnvironment.API = .olo,
        requiresAuth: Bool = false
    ) async throws -> URLRequest {

        try ensureConnectivityOrThrow()

        let baseURLString = environment.baseURL(for: apiType)

        guard let baseURL = URL(string: baseURLString),
              let scheme = baseURL.scheme,
              let host = baseURL.host,
              !scheme.isEmpty,
              !host.isEmpty else {
            throw LSNetworkError.invalidBaseURL(baseURLString)
        }

        var url = baseURL
        let cleanedEndpoint = endpoint.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        if !cleanedEndpoint.isEmpty {
            url = url.appendingPathComponent(cleanedEndpoint)
        }

        // Add query parameters safely. Sorting makes request construction predictable.
        if let parameters, !parameters.isEmpty {
            guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                throw LSNetworkError.invalidBaseURL(url.absoluteString)
            }

            let newItems = parameters.keys.sorted().map { key in
                URLQueryItem(name: key, value: parameters[key])
            }
            components.queryItems = (components.queryItems ?? []) + newItems

            guard let updatedURL = components.url else {
                throw LSNetworkError.invalidBaseURL(url.absoluteString)
            }
            url = updatedURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method.uppercased()
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let bodyData {
            request.httpBody = bodyData
            if let contentType {
                request.setValue(contentType, forHTTPHeaderField: "Content-Type")
            }
        }

        // Only protected MOD backend endpoints should request a customer token.
        if requiresAuth {
            let token = try await currentAccessToken()
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        logRequest(
            method: request.httpMethod ?? method.uppercased(),
            endpoint: endpoint,
            fullURL: url.absoluteString,
            parameters: parameters,
            bodyData: bodyData,
            contentType: contentType
        )

        return request
    }

    // MARK: - Execute Request / HTTP Status Handling

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try ensureConnectivityOrThrow()

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw LSNetworkError.invalidResponse
        }

        // OLO documents a 301 Redirect response for Vendor Exports and Order Exports.
        // The target URL is supplied in the `Redirect` response header.
        if httpResponse.statusCode == 301 {
            guard
                let redirectValue = httpResponse.value(forHTTPHeaderField: "Redirect"),
                let originalURL = request.url,
                let redirectURL = URL(string: redirectValue, relativeTo: originalURL)?.absoluteURL
            else {
                throw LSNetworkError.missingRedirectURL
            }

            // Do not forward the original Authorization header to a different host.
            let redirectRequest = URLRequest(url: redirectURL)
            let (redirectData, redirectResponse) = try await session.data(for: redirectRequest)

            guard let redirectHTTPResponse = redirectResponse as? HTTPURLResponse else {
                throw LSNetworkError.invalidResponse
            }

            logResponse(
                method: redirectRequest.httpMethod ?? "GET",
                urlString: redirectURL.absoluteString,
                statusCode: redirectHTTPResponse.statusCode,
                data: redirectData
            )

            guard (200...299).contains(redirectHTTPResponse.statusCode) else {
                throw makeHTTPError(redirectHTTPResponse, data: redirectData)
            }

            return (redirectData, redirectHTTPResponse)
        }

        logResponse(
            method: request.httpMethod ?? "GET",
            urlString: request.url?.absoluteString ?? "",
            statusCode: httpResponse.statusCode,
            data: data
        )

        guard (200...299).contains(httpResponse.statusCode) else {
            throw makeHTTPError(httpResponse, data: data)
        }

        return (data, httpResponse)
    }

    // MARK: - Console API Logging

    private func logRequest(
        method: String,
        endpoint: String,
        fullURL: String,
        parameters: [String: String]?,
        bodyData: Data?,
        contentType: String?
    ) {
        let paramsText: String
        if let parameters, !parameters.isEmpty {
            let sorted = parameters.keys.sorted().map { "\($0): \(parameters[$0] ?? "")" }.joined(separator: ", ")
            paramsText = "{\(sorted)}"
        } else {
            paramsText = "None"
        }

        let bodyText: String
        if let bodyData, !bodyData.isEmpty {
            if let contentType, contentType.contains("multipart/form-data") {
                bodyText = "<multipart/form-data (\(bodyData.count) bytes)>"
            } else {
                bodyText = formatPayloadForConsole(bodyData)
            }
        } else {
            bodyText = "None"
        }

        print(
            """
            ================ API REQUEST ================
            Method      : \(method)
            Endpoint    : \(endpoint)
            Full URL    : \(fullURL)
            Params      : \(paramsText)
            Request Body:
            \(bodyText)
            =============================================
            """
        )
    }

    private func logResponse(
        method: String,
        urlString: String,
        statusCode: Int,
        data: Data
    ) {
        let responseText = formatPayloadForConsole(data)
        print(
            """
            ================ API RESPONSE ===============
            Method      : \(method)
            URL         : \(urlString)
            Status Code : \(statusCode)
            Response    :
            \(responseText)
            =============================================
            """
        )
    }

    private func formatPayloadForConsole(_ data: Data) -> String {
        guard !data.isEmpty else { return "(empty)" }
        if let jsonObject = try? JSONSerialization.jsonObject(with: data),
           let prettyData = try? JSONSerialization.data(withJSONObject: jsonObject, options: [.prettyPrinted, .sortedKeys]),
           let prettyString = String(data: prettyData, encoding: .utf8) {
            return prettyString
        }
        return String(data: data, encoding: .utf8) ?? "<binary \(data.count) bytes>"
    }

    private func makeHTTPError(_ response: HTTPURLResponse, data: Data) -> LSNetworkError {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

        // OLO's `code` field is deprecated. Read `num` instead.
        let oloErrorNumber = json?["num"] as? Int
        let responseMessage = (json?["message"] as? String)
            ?? (json?["details"] as? String)
            ?? (json?["detail"] as? String)

        let retryAfter = response.value(forHTTPHeaderField: "Retry-After")
            .flatMap(TimeInterval.init)

        let fallbackMessage: String
        switch response.statusCode {
        case 400:
            fallbackMessage = "The request could not be processed. Please check the submitted information."
        case 403:
            fallbackMessage = "Access denied. Please check authentication and permissions."
        case 429:
            fallbackMessage = "Too many requests. Please wait a moment and try again."
        case 500...599:
            fallbackMessage = "A server error occurred. Please try again later."
        default:
            fallbackMessage = "The request failed with HTTP status \(response.statusCode)."
        }

        let message = responseMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalMessage = (message?.isEmpty == false) ? (message ?? fallbackMessage) : fallbackMessage

        LSLogger.warning("HTTP error: status=\(response.statusCode), OLO num=\(oloErrorNumber.map(String.init) ?? "none")")

        return .http(
            statusCode: response.statusCode,
            message: finalMessage,
            oloErrorNumber: oloErrorNumber,
            retryAfter: retryAfter
        )
    }

    // MARK: - Response Decoding

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        if data.isEmpty, let emptyResponse = LSEmptyResponse() as? T {
            return emptyResponse
        }

        guard !data.isEmpty else {
            throw LSNetworkError.emptyResponse
        }

        do {
            return try jsonDecoder.decode(T.self, from: data)
        } catch {
            LSLogger.warning("Response decoding failed: \(error.localizedDescription)")
            throw error
        }
    }

    // MARK: - GET

    func get<T: Decodable>(
        _ endpoint: String,
        parameters: [String: String]? = nil,
        apiType: LSNetworkEnvironment.API? = .olo,
        requiresAuth: Bool = false
    ) async throws -> T {

        let request = try await createRequest(
            endpoint: endpoint,
            method: "GET",
            parameters: parameters,
            apiType: apiType ?? .olo,
            requiresAuth: requiresAuth
        )

        let (data, _) = try await perform(request)
        return try decode(T.self, from: data)
    }

    // MARK: - Billing Schemes

    func retriveBillingScheme(basketId: String) async throws -> BillingOptionModel {
        return try await get(
            LSAPIEndpoints.retrieveBillingSchemes(basketId: basketId),
            parameters: nil,
            apiType: .olo
        )
    }

    func retrieveBillingScheme(
        basketId: String,
        billingSchemeId: Int64
    ) async throws -> BillingScheme {
        return try await get(
            LSAPIEndpoints.retrieveBillingScheme(
                basketId: basketId,
                billingSchemeId: billingSchemeId
            ),
            parameters: nil,
            apiType: .olo
        )
    }

    // MARK: - POST

    func post<T: Encodable, U: Decodable>(
        _ endpoint: String,
        body: T? = nil,
        parameters: [String: String]? = nil,
        apiType: LSNetworkEnvironment.API? = .olo,
        requiresAuth: Bool = false
    ) async throws -> U {

        let bodyData: Data?
        if let body {
            bodyData = try jsonEncoder.encode(body)
        } else {
            bodyData = nil
        }

        let request = try await createRequest(
            endpoint: endpoint,
            method: "POST",
            parameters: parameters,
            bodyData: bodyData,
            apiType: apiType ?? .olo,
            requiresAuth: requiresAuth
        )

        let (data, _) = try await perform(request)
        return try decode(U.self, from: data)
    }

    // MARK: - PUT

    func put<T: Encodable, U: Decodable>(
        _ endpoint: String,
        body: T,
        parameters: [String: String]? = nil,
        apiType: LSNetworkEnvironment.API? = .olo,
        requiresAuth: Bool = false
    ) async throws -> U {

        let bodyData = try jsonEncoder.encode(body)

        let request = try await createRequest(
            endpoint: endpoint,
            method: "PUT",
            parameters: parameters,
            bodyData: bodyData,
            apiType: apiType ?? .olo,
            requiresAuth: requiresAuth
        )

        let (data, _) = try await perform(request)
        return try decode(U.self, from: data)
    }

    // MARK: - DELETE

    func delete<T: Decodable>(
        _ endpoint: String,
        parameters: [String: String]? = nil,
        apiType: LSNetworkEnvironment.API? = .olo,
        requiresAuth: Bool = false
    ) async throws -> T {

        let request = try await createRequest(
            endpoint: endpoint,
            method: "DELETE",
            parameters: parameters,
            apiType: apiType ?? .olo,
            requiresAuth: requiresAuth
        )

        let (data, _) = try await perform(request)
        return try decode(T.self, from: data)
    }

    // MARK: - Raw Data

    /// Use when an endpoint returns a file, CSV, PDF, or another non-JSON payload.
    func getData(
        _ endpoint: String,
        parameters: [String: String]? = nil,
        apiType: LSNetworkEnvironment.API? = .olo,
        requiresAuth: Bool = false
    ) async throws -> Data {

        let request = try await createRequest(
            endpoint: endpoint,
            method: "GET",
            parameters: parameters,
            apiType: apiType ?? .olo,
            requiresAuth: requiresAuth
        )

        let (data, _) = try await perform(request)
        return data
    }

    // MARK: - Multipart Upload

    /// Keeps the parameter convention from your old implementation:
    /// - String values are regular form fields.
    /// - `ccEmails: [String]` creates one form field per email.
    /// - URL values are uploaded as files under the `attachments` field.
    func postMultipart<U: Decodable>(
        endpoint: String,
        params: [String: Any],
        apiType: LSNetworkEnvironment.API? = .olo,
        requiresAuth: Bool = false
    ) async throws -> U {

        let boundary = "Boundary-\(UUID().uuidString)"
        var bodyData = Data()

        for (key, value) in params {
            if value is URL {
                continue
            }

            if key == "ccEmails", let emails = value as? [String] {
                for email in emails {
                    bodyData.appendMultipartField(
                        name: key,
                        value: email,
                        boundary: boundary
                    )
                }
            } else if let stringValue = value as? String {
                bodyData.appendMultipartField(
                    name: key,
                    value: stringValue,
                    boundary: boundary
                )
            }
        }

        for (_, value) in params {
            guard let attachmentURL = value as? URL else { continue }

            let fileData = try Data(contentsOf: attachmentURL, options: [.mappedIfSafe])
            let filename = attachmentURL.lastPathComponent
            let mimeType = Self.mimeType(for: attachmentURL)

            bodyData.appendMultipartFile(
                fieldName: "attachments",
                filename: filename,
                mimeType: mimeType,
                fileData: fileData,
                boundary: boundary
            )
        }

        bodyData.appendMultipartClosingBoundary(boundary: boundary)

        let request = try await createRequest(
            endpoint: endpoint,
            method: "POST",
            bodyData: bodyData,
            contentType: "multipart/form-data; boundary=\(boundary)",
            apiType: apiType ?? .olo,
            requiresAuth: requiresAuth
        )

        let (data, _) = try await perform(request)
        return try decode(U.self, from: data)
    }

    private static func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "pdf": return "application/pdf"
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "heic": return "image/heic"
        case "txt": return "text/plain"
        case "csv": return "text/csv"
        case "doc": return "application/msword"
        case "docx": return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        default: return "application/octet-stream"
        }
    }

    // MARK: - Download and Save File

    func downloadAndSaveFile(
        from url: URL,
        requiresAuth: Bool = false
    ) async throws -> URL {

        try ensureConnectivityOrThrow()

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 60

        if requiresAuth {
            let token = try await currentAccessToken()
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (temporaryURL, response) = try await session.download(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw LSNetworkError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let errorData = (try? Data(contentsOf: temporaryURL)) ?? Data()
            throw makeHTTPError(httpResponse, data: errorData)
        }

        let fileManager = FileManager.default
        let documentsURL = fileManager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        let fileName = httpResponse.suggestedFilename.flatMap { name in
            name.isEmpty ? nil : name
        } ?? url.lastPathComponent

        let destinationURL = documentsURL.appendingPathComponent(fileName)

        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }

        try fileManager.moveItem(at: temporaryURL, to: destinationURL)
        return destinationURL
    }

    // MARK: - Video Thumbnail

    func generateThumbnail(
        from url: URL,
        completion: @escaping (UIImage?) -> Void
    ) {
        let asset = AVAsset(url: url)
        let imageGenerator = AVAssetImageGenerator(asset: asset)
        imageGenerator.appliesPreferredTrackTransform = true

        let time = CMTime(seconds: 1, preferredTimescale: 600)

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let cgImage = try imageGenerator.copyCGImage(at: time, actualTime: nil)
                let thumbnail = UIImage(cgImage: cgImage)

                DispatchQueue.main.async {
                    completion(thumbnail)
                }
            } catch {
                LSLogger.warning("Thumbnail generation failed: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    completion(nil)
                }
            }
        }
    }
}

// MARK: - Multipart Data Helpers

private extension Data {

    mutating func appendMultipartField(
        name: String,
        value: String,
        boundary: String
    ) {
        let safeName = name.replacingOccurrences(of: "\"", with: "")
        append(Data("--\(boundary)\r\n".utf8))
        append(Data("Content-Disposition: form-data; name=\"\(safeName)\"\r\n\r\n".utf8))
        append(Data("\(value)\r\n".utf8))
    }

    mutating func appendMultipartFile(
        fieldName: String,
        filename: String,
        mimeType: String,
        fileData: Data,
        boundary: String
    ) {
        let safeFieldName = fieldName.replacingOccurrences(of: "\"", with: "")
        let safeFilename = filename.replacingOccurrences(of: "\"", with: "")

        append(Data("--\(boundary)\r\n".utf8))
        append(Data("Content-Disposition: form-data; name=\"\(safeFieldName)\"; filename=\"\(safeFilename)\"\r\n".utf8))
        append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
        append(fileData)
        append(Data("\r\n".utf8))
    }

    mutating func appendMultipartClosingBoundary(boundary: String) {
        append(Data("--\(boundary)--\r\n".utf8))
    }
}


