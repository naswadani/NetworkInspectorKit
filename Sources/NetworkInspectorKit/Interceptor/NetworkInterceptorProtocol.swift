#if DEBUG
import Foundation

public final class NetworkInterceptorProtocol: URLProtocol, URLSessionDataDelegate {
    private static let handledKey = "NetworkInspectorKitHandled"
    private static let bodyCaptureLimit = NetworkEventStore.defaultMaximumBytes

    private var session: URLSession?
    private var activeDataTask: URLSessionDataTask?
    private var response: HTTPURLResponse?
    private var responseData = Data()
    private var responseBodyWasDiscarded = false
    private var event: NetworkEvent?

    public override class func canInit(with request: URLRequest) -> Bool {
        guard let scheme = request.url?.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else { return false }
        return URLProtocol.property(forKey: handledKey, in: request) == nil
    }

    public override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    public override func startLoading() {
        guard let url = request.url,
              let mutableRequest = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        URLProtocol.setProperty(true, forKey: Self.handledKey, in: mutableRequest)
        let requestHeaders = request.allHTTPHeaderFields ?? [:]
        var initialEvent = NetworkEvent(
            method: request.httpMethod ?? "GET",
            url: url,
            requestHeaders: requestHeaders,
            requestBody: request.httpBody
        )
        if let body = initialEvent.requestBody, body.count > Self.bodyCaptureLimit {
            initialEvent.requestBody = nil
            initialEvent.requestBodyWasDiscarded = true
        }
        event = initialEvent
        publish(initialEvent)

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = (configuration.protocolClasses ?? []).filter {
            $0 != NetworkInterceptorProtocol.self
        }
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        self.session = session
        let task = session.dataTask(with: mutableRequest as URLRequest)
        self.activeDataTask = task
        task.resume()
    }

    public override func stopLoading() {
        activeDataTask?.cancel()
        session?.invalidateAndCancel()
        activeDataTask = nil
        session = nil
    }

    public func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        self.response = response as? HTTPURLResponse
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        completionHandler(.allow)
    }

    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        client?.urlProtocol(self, didLoad: data)
        guard !responseBodyWasDiscarded else { return }
        if responseData.count + data.count <= Self.bodyCaptureLimit {
            responseData.append(data)
        } else {
            responseData.removeAll(keepingCapacity: false)
            responseBodyWasDiscarded = true
        }
    }

    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard var event else { return }
        event.completedAt = Date()
        event.errorDescription = error?.localizedDescription
        event.responseBodyWasDiscarded = responseBodyWasDiscarded

        if let response {
            let headers = response.allHeaderFields.reduce(into: [String: String]()) { result, pair in
                result[String(describing: pair.key)] = String(describing: pair.value)
            }
            event.response = NetworkEvent.Response(
                statusCode: response.statusCode,
                headers: headers,
                body: responseBodyWasDiscarded ? nil : responseData,
                mimeType: response.mimeType
            )
        }
        publish(event)

        if let error {
            client?.urlProtocol(self, didFailWithError: error)
        } else {
            client?.urlProtocolDidFinishLoading(self)
        }
        self.activeDataTask = nil
        self.session?.finishTasksAndInvalidate()
        self.session = nil
    }

    private func publish(_ event: NetworkEvent) {
        let redactor = SensitiveDataRedactor(
            additionalSensitiveKeys: NetworkInspector.configuration.additionalSensitiveKeys
        )
        let safeEvent = redactor.redact(event: event)
        Task { await NetworkInspector.store.upsert(safeEvent) }
    }
}
#endif
