#if DEBUG
import Foundation
import SwiftUI
import NetworkInspectorKit

enum DemoScenario: String, Identifiable, Sendable {
    case restGet
    case paymentPost
    case graphQL
    case unauthorized
    case serverError
    case slowRequest
    case concurrentBurst

    var id: String { rawValue }

    var title: String {
        switch self {
        case .restGet: return "GET customer profile"
        case .paymentPost: return "POST payment JSON"
        case .graphQL: return "POST GraphQL operation"
        case .unauthorized: return "HTTP 401"
        case .serverError: return "HTTP 500"
        case .slowRequest: return "Slow request"
        case .concurrentBurst: return "Concurrent burst ×6"
        }
    }

    var subtitle: String {
        switch self {
        case .restGet: return "Query token + custom customer header"
        case .paymentPost: return "Authorization, cookie, account, and CVV"
        case .graphQL: return "operationName, variables, and access token"
        case .unauthorized: return "Useful for failure filtering"
        case .serverError: return "Server-side error response"
        case .slowRequest: return "Two-second latency endpoint"
        case .concurrentBurst: return "Exercises actor isolation and timeline updates"
        }
    }

    var systemImage: String {
        switch self {
        case .restGet: return "arrow.down.circle"
        case .paymentPost: return "creditcard"
        case .graphQL: return "point.3.connected.trianglepath.dotted"
        case .unauthorized: return "lock.slash"
        case .serverError: return "exclamationmark.triangle"
        case .slowRequest: return "timer"
        case .concurrentBurst: return "square.stack.3d.up"
        }
    }

    var tint: Color {
        switch self {
        case .restGet, .paymentPost, .graphQL: return .blue
        case .unauthorized, .serverError: return .red
        case .slowRequest: return .orange
        case .concurrentBurst: return .purple
        }
    }
}

struct DemoCallResult: Identifiable, Sendable {
    let id = UUID()
    let title: String
    let statusCode: Int?
    let duration: TimeInterval
    let byteCount: Int
    let error: String?

    var succeeded: Bool {
        error == nil && (200...399).contains(statusCode ?? -1)
    }

    var detail: String {
        if let error { return error }
        return "HTTP \(statusCode ?? 0) • \(byteCount) bytes"
    }
}

final class DemoAPIClient: @unchecked Sendable {
    static let shared = DemoAPIClient()

    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        session = URLSession(configuration: NetworkInspector.instrumented(configuration))
    }

    func perform(_ scenario: DemoScenario) async -> DemoCallResult {
        let startedAt = Date()
        do {
            let request = try makeRequest(for: scenario)
            let (data, response) = try await session.data(for: request)
            return DemoCallResult(
                title: scenario.title,
                statusCode: (response as? HTTPURLResponse)?.statusCode,
                duration: Date().timeIntervalSince(startedAt),
                byteCount: data.count,
                error: nil
            )
        } catch {
            return DemoCallResult(
                title: scenario.title,
                statusCode: nil,
                duration: Date().timeIntervalSince(startedAt),
                byteCount: 0,
                error: error.localizedDescription
            )
        }
    }

    func performBurst(count: Int) async -> [DemoCallResult] {
        await withTaskGroup(of: DemoCallResult.self) { group in
            for index in 1...count {
                group.addTask { [self] in
                    await performBurstItem(index: index)
                }
            }
            var results: [DemoCallResult] = []
            for await result in group { results.append(result) }
            return results.sorted { $0.title < $1.title }
        }
    }

    private func performBurstItem(index: Int) async -> DemoCallResult {
        let startedAt = Date()
        do {
            var components = URLComponents(string: "https://httpbin.org/get")!
            components.queryItems = [
                URLQueryItem(name: "burst_item", value: String(index)),
                URLQueryItem(name: "token", value: "burst-secret-\(index)")
            ]
            var request = URLRequest(url: components.url!)
            request.setValue("customer-00\(index)", forHTTPHeaderField: "X-Customer-ID")
            let (data, response) = try await session.data(for: request)
            return DemoCallResult(
                title: "Burst request #\(index)",
                statusCode: (response as? HTTPURLResponse)?.statusCode,
                duration: Date().timeIntervalSince(startedAt),
                byteCount: data.count,
                error: nil
            )
        } catch {
            return DemoCallResult(
                title: "Burst request #\(index)",
                statusCode: nil,
                duration: Date().timeIntervalSince(startedAt),
                byteCount: 0,
                error: error.localizedDescription
            )
        }
    }

    private func makeRequest(for scenario: DemoScenario) throws -> URLRequest {
        switch scenario {
        case .restGet:
            var components = URLComponents(string: "https://httpbin.org/get")!
            components.queryItems = [
                URLQueryItem(name: "customer", value: "ayu"),
                URLQueryItem(name: "token", value: "query-secret-123")
            ]
            var request = URLRequest(url: components.url!)
            request.setValue("customer-secret-456", forHTTPHeaderField: "X-Customer-ID")
            return request

        case .paymentPost:
            return try jsonRequest(
                path: "post",
                body: [
                    "amount": 125_000,
                    "currency": "IDR",
                    "account_number": "1234567890",
                    "card": ["holder": "Ayu", "cvv": "999"]
                ],
                headers: [
                    "Authorization": "Bearer payment-secret",
                    "Cookie": "session=payment-cookie-secret"
                ]
            )

        case .graphQL:
            return try jsonRequest(
                path: "anything/graphql",
                body: [
                    "operationName": "CustomerBalance",
                    "query": "query CustomerBalance($id: ID!) { customer(id: $id) { balance } }",
                    "variables": ["id": "customer-123", "access_token": "graphql-secret"]
                ],
                headers: ["Authorization": "Bearer graphql-header-secret"]
            )

        case .unauthorized:
            return URLRequest(url: URL(string: "https://httpbin.org/status/401")!)

        case .serverError:
            return URLRequest(url: URL(string: "https://httpbin.org/status/500")!)

        case .slowRequest:
            return URLRequest(url: URL(string: "https://httpbin.org/delay/2")!)

        case .concurrentBurst:
            throw URLError(.unsupportedURL)
        }
    }

    private func jsonRequest(
        path: String,
        body: [String: Any],
        headers: [String: String]
    ) throws -> URLRequest {
        var request = URLRequest(url: URL(string: "https://httpbin.org/\(path)")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        return request
    }
}
#endif
