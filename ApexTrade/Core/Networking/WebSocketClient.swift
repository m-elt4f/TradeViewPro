import Foundation

/// Lightweight reconnecting WebSocket actor for real-time market streaming.
actor WebSocketClient {
    private let session: URLSession
    private var task: URLSessionWebSocketTask?
    private var currentURL: URL?
    private var isConnected = false
    private var receiveLoopTask: Task<Void, Never>?

    init() {
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
    }

    func connect(
        url: URL,
        initialMessage: String? = nil,
        onMessage: @escaping @Sendable (String) -> Void
    ) {
        disconnect()
        currentURL = url
        let wsTask = session.webSocketTask(with: url)
        self.task = wsTask
        self.isConnected = true
        wsTask.resume()

        if let initialMessage {
            wsTask.send(.string(initialMessage)) { _ in }
        }

        receiveLoopTask = Task { [weak self] in
            await self?.receiveLoop(onMessage: onMessage)
        }
    }

    func send(_ message: String) {
        guard isConnected else { return }
        task?.send(.string(message)) { _ in }
    }

    func disconnect() {
        isConnected = false
        receiveLoopTask?.cancel()
        receiveLoopTask = nil
        task?.cancel(with: .normalClosure, reason: nil)
        task = nil
    }

    private func receiveLoop(onMessage: @escaping @Sendable (String) -> Void) async {
        while isConnected, !Task.isCancelled, let activeTask = task {
            do {
                let message = try await activeTask.receive()
                switch message {
                case .string(let text):
                    onMessage(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        onMessage(text)
                    }
                @unknown default:
                    break
                }
            } catch {
                if !Task.isCancelled {
                    isConnected = false
                }
                break
            }
        }
    }
}
