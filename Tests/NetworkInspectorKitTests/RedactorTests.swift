#if DEBUG
import XCTest
@testable import NetworkInspectorKit

final class RedactorTests: XCTestCase {
    func testRedactsProtectedHeadersCaseInsensitively() {
        let output = SensitiveDataRedactor().redact(headers: [
            "AUTHORIZATION": "Bearer secret",
            "Cookie": "session=secret",
            "Accept": "application/json"
        ])

        XCTAssertEqual(output["AUTHORIZATION"], SensitiveDataRedactor.replacement)
        XCTAssertEqual(output["Cookie"], SensitiveDataRedactor.replacement)
        XCTAssertEqual(output["Accept"], "application/json")
    }

    func testRedactsNestedJSONAndURLQuery() throws {
        let redactor = SensitiveDataRedactor()
        let input = try JSONSerialization.data(withJSONObject: [
            "profile": ["Password": "secret", "name": "Ayu"],
            "access_token": "token-value"
        ])
        let output = try XCTUnwrap(redactor.redact(body: input))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: output) as? [String: Any])
        let profile = try XCTUnwrap(json["profile"] as? [String: Any])

        XCTAssertEqual(json["access_token"] as? String, SensitiveDataRedactor.replacement)
        XCTAssertEqual(profile["Password"] as? String, SensitiveDataRedactor.replacement)
        XCTAssertEqual(profile["name"] as? String, "Ayu")

        let url = try XCTUnwrap(URL(string: "https://example.com/pay?token=secret&currency=IDR"))
        let redactedURL = redactor.redact(url: url)
        let items = URLComponents(url: redactedURL, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(items?.first(where: { $0.name == "token" })?.value, SensitiveDataRedactor.replacement)
        XCTAssertEqual(items?.first(where: { $0.name == "currency" })?.value, "IDR")
    }

    func testAdditionalKeysCannotRemoveProtectedDefaults() {
        let redactor = SensitiveDataRedactor(additionalSensitiveKeys: ["customer-id"])
        let output = redactor.redact(headers: [
            "Authorization": "secret",
            "Customer-ID": "123"
        ])
        XCTAssertEqual(output["Authorization"], SensitiveDataRedactor.replacement)
        XCTAssertEqual(output["Customer-ID"], SensitiveDataRedactor.replacement)
    }
}
#endif
