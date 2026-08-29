#if DEBUG
import XCTest
@testable import NetworkInspectorKit

final class HARExporterTests: XCTestCase {
    func testProducesHAR12WithRequestAndResponse() throws {
        let event = NetworkEvent(
            startedAt: Date(timeIntervalSince1970: 1_700_000_000),
            completedAt: Date(timeIntervalSince1970: 1_700_000_000.25),
            method: "POST",
            url: try XCTUnwrap(URL(string: "https://example.com/graphql?operation=Balance")),
            requestHeaders: ["Content-Type": "application/json"],
            requestBody: Data(#"{"query":"{ balance }"}"#.utf8),
            response: .init(
                statusCode: 200,
                headers: ["Content-Type": "application/json"],
                body: Data(#"{"data":{"balance":100}}"#.utf8),
                mimeType: "application/json"
            )
        )

        let data = try SessionExporter.har(events: [event])
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let log = try XCTUnwrap(root["log"] as? [String: Any])
        let entries = try XCTUnwrap(log["entries"] as? [[String: Any]])
        let request = try XCTUnwrap(entries.first?["request"] as? [String: Any])
        let response = try XCTUnwrap(entries.first?["response"] as? [String: Any])

        XCTAssertEqual(log["version"] as? String, "1.2")
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(request["method"] as? String, "POST")
        XCTAssertEqual(response["status"] as? Int, 200)
        let duration = try XCTUnwrap(entries.first?["time"] as? Double)
        XCTAssertEqual(duration, 250, accuracy: 0.001)
    }

    func testExportersRedactRawEventsDefensively() throws {
        let event = NetworkEvent(
            method: "GET",
            url: try XCTUnwrap(URL(string: "https://example.com/pay?token=query-secret")),
            requestHeaders: ["Authorization": "Bearer header-secret"]
        )

        let har = try SessionExporter.har(events: [event])
        let harText = try XCTUnwrap(String(data: har, encoding: .utf8))
        let curl = CurlExporter.command(for: event)

        XCTAssertFalse(harText.contains("query-secret"))
        XCTAssertFalse(harText.contains("header-secret"))
        XCTAssertFalse(curl.contains("query-secret"))
        XCTAssertFalse(curl.contains("header-secret"))
        XCTAssertTrue(harText.contains("redacted"))
        XCTAssertTrue(curl.contains("redacted"))
    }
}
#endif
