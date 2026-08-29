#if DEBUG
import Foundation

public actor NetworkEventStore {
    public static let defaultMaximumCount = 200
    public static let defaultMaximumBytes = 20 * 1_024 * 1_024

    private var events: [NetworkEvent] = []
    private var continuations: [UUID: AsyncStream<[NetworkEvent]>.Continuation] = [:]
    private let maximumCount: Int
    private let maximumBytes: Int

    public init(
        maximumCount: Int = NetworkEventStore.defaultMaximumCount,
        maximumBytes: Int = NetworkEventStore.defaultMaximumBytes
    ) {
        self.maximumCount = max(1, maximumCount)
        self.maximumBytes = max(1, maximumBytes)
    }

    public func allEvents() -> [NetworkEvent] {
        events
    }

    func upsert(_ event: NetworkEvent) {
        var safeEvent = event
        discardBodiesIfIndividuallyOversized(&safeEvent)

        if let index = events.firstIndex(where: { $0.id == safeEvent.id }) {
            // A pending publication can arrive after its completion publication.
            // Never let that race regress a completed event back to pending.
            if events[index].completedAt != nil, safeEvent.completedAt == nil { return }
            events[index] = safeEvent
        } else {
            events.append(safeEvent)
        }
        evictIfNeeded()
        publish()
    }

    public func removeAll() {
        events.removeAll(keepingCapacity: true)
        publish()
    }

    public func updates() -> AsyncStream<[NetworkEvent]> {
        let identifier = UUID()
        let initial = events
        return AsyncStream { continuation in
            continuations[identifier] = continuation
            continuation.yield(initial)
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeContinuation(identifier) }
            }
        }
    }

    public func totalEstimatedBytes() -> Int {
        events.reduce(0) { $0 + $1.estimatedByteCount }
    }

    private func removeContinuation(_ identifier: UUID) {
        continuations.removeValue(forKey: identifier)
    }

    private func discardBodiesIfIndividuallyOversized(_ event: inout NetworkEvent) {
        if let body = event.requestBody, body.count > maximumBytes {
            event.requestBody = nil
            event.requestBodyWasDiscarded = true
        }
        if let body = event.response?.body, body.count > maximumBytes {
            event.response?.body = nil
            event.responseBodyWasDiscarded = true
        }
    }

    private func evictIfNeeded() {
        while events.count > maximumCount {
            events.removeFirst()
        }

        while events.reduce(0, { $0 + $1.estimatedByteCount }) > maximumBytes,
              !events.isEmpty {
            if events.count == 1 {
                var event = events[0]
                if event.requestBody != nil {
                    event.requestBody = nil
                    event.requestBodyWasDiscarded = true
                }
                if event.response?.body != nil {
                    event.response?.body = nil
                    event.responseBodyWasDiscarded = true
                }
                events[0] = event
                if event.estimatedByteCount > maximumBytes {
                    events.removeAll()
                }
                break
            }
            events.removeFirst()
        }
    }

    private func publish() {
        for continuation in continuations.values {
            continuation.yield(events)
        }
    }
}
#endif
