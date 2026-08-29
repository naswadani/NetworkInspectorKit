#if DEBUG
import Foundation

public struct NetworkEvent: Identifiable, Codable, Sendable, Equatable {
    public struct Response: Codable, Sendable, Equatable {
        public var statusCode: Int
        public var headers: [String: String]
        public var body: Data?
        public var mimeType: String?

        public init(statusCode: Int, headers: [String: String], body: Data?, mimeType: String?) {
            self.statusCode = statusCode
            self.headers = headers
            self.body = body
            self.mimeType = mimeType
        }
    }

    public let id: UUID
    public var startedAt: Date
    public var completedAt: Date?
    public var method: String
    public var url: URL
    public var requestHeaders: [String: String]
    public var requestBody: Data?
    public var response: Response?
    public var errorDescription: String?
    public var requestBodyWasDiscarded: Bool
    public var responseBodyWasDiscarded: Bool

    public init(
        id: UUID = UUID(),
        startedAt: Date = Date(),
        completedAt: Date? = nil,
        method: String,
        url: URL,
        requestHeaders: [String: String] = [:],
        requestBody: Data? = nil,
        response: Response? = nil,
        errorDescription: String? = nil,
        requestBodyWasDiscarded: Bool = false,
        responseBodyWasDiscarded: Bool = false
    ) {
        self.id = id
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.method = method
        self.url = url
        self.requestHeaders = requestHeaders
        self.requestBody = requestBody
        self.response = response
        self.errorDescription = errorDescription
        self.requestBodyWasDiscarded = requestBodyWasDiscarded
        self.responseBodyWasDiscarded = responseBodyWasDiscarded
    }

    public var latency: TimeInterval? {
        completedAt.map { $0.timeIntervalSince(startedAt) }
    }

    public var statusCode: Int? { response?.statusCode }

    public var estimatedByteCount: Int {
        var total = method.utf8.count + url.absoluteString.utf8.count
        total += requestHeaders.reduce(0) { $0 + $1.key.utf8.count + $1.value.utf8.count }
        total += requestBody?.count ?? 0
        total += response?.headers.reduce(0) { $0 + $1.key.utf8.count + $1.value.utf8.count } ?? 0
        total += response?.body?.count ?? 0
        total += errorDescription?.utf8.count ?? 0
        return total
    }
}
#endif
