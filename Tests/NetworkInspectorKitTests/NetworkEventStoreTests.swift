#if DEBUG
import XCTest
@testable import NetworkInspectorKit

final class NetworkEventStoreTests: XCTestCase {
    func testEvictsOldestWhenCountLimitIsExceeded() async throws {
        let store = NetworkEventStore(maximumCount: 2, maximumBytes: 10_000)
        let first = makeEvent(path: "first")
        let second = makeEvent(path: "second")
        let third = makeEvent(path: "third")

        await store.upsert(first)
        await store.upsert(second)
        await store.upsert(third)

        let events = await store.allEvents()
        XCTAssertEqual(events.map(\.id), [second.id, third.id])
    }

    func testEvictsByByteLimitAndDiscardsOversizedBody() async throws {
        let store = NetworkEventStore(maximumCount: 200, maximumBytes: 300)
        let first = makeEvent(path: "first", body: Data(repeating: 1, count: 180))
        let second = makeEvent(path: "second", body: Data(repeating: 2, count: 180))
        await store.upsert(first)
        await store.upsert(second)

        var events = await store.allEvents()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.id, second.id)

        let oversized = makeEvent(path: "oversized", body: Data(repeating: 3, count: 500))
        await store.removeAll()
        await store.upsert(oversized)
        events = await store.allEvents()
        XCTAssertNil(events.first?.requestBody)
        XCTAssertEqual(events.first?.requestBodyWasDiscarded, true)
        let totalBytes = await store.totalEstimatedBytes()
        XCTAssertLessThanOrEqual(totalBytes, 300)
    }

    private func makeEvent(path: String, body: Data? = nil) -> NetworkEvent {
        NetworkEvent(
            method: "GET",
            url: URL(string: "https://example.com/\(path)")!,
            requestBody: body
        )
    }
}
#endif
