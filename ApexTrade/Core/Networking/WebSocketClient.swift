import Foundation

struct TradePrint: Identifiable, Sendable {
    let id: Int64
    let time: Date
    let price: Double
    let size: Double
    let buy: Bool

    static func date(_ text: String) -> Date? {
        (try? Date(text, strategy: .iso8601.time(includingFractionalSeconds: true))) ??
            (try? Date(text, strategy: .iso8601))
    }

    static func decode(_ data: Data, provider: DataProviderID) -> [(String, TradePrint)] {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        var output: [(String, TradePrint)] = []
        let rows = (obj["data"] as? [[String: Any]]) ?? [obj]
        for row in rows {
            let product: String?, time: Date?, price: Double?, size: Double?, id: Int64?, buy: Bool
            switch provider {
            case .binance:
                guard let maker = row["m"] as? Bool, let ms = number(row["T"]) else { continue }
                product = row["s"] as? String
                id = row["t"] as? Int64
                price = number(row["p"])
                size = number(row["q"])
                time = Date(timeIntervalSince1970: ms / 1000)
                buy = !maker
            case .coinbase, .kraken:
                guard let side = row["side"] as? String, ["sell","buy"].contains(side) else { continue }
                if provider == .coinbase && row["type"] as? String != "match" { continue }
                product = (row["product_id"] ?? row["symbol"]) as? String
                id = row["trade_id"] as? Int64
                time = date((row["time"] ?? row["timestamp"]) as? String ?? "")
                price = number(row["price"])
                size = number(row["size"] ?? row["qty"])
                buy = provider == .coinbase ? side == "sell" : side == "buy"
            default: continue
            }
            guard let product, let time, let id, let price, let size, price.isFinite, size.isFinite,
                  price > 0, size > 0 else { continue }
            output.append((product, TradePrint(id: id, time: time, price: price, size: size, buy: buy)))
        }
        return output
    }
}

enum WebSocketClient {
    static func retryDelay(_ failures: Int) -> Double { min(60, pow(2, Double(max(0,min(6,failures))))) }

    static func run(url: URL, subscribe: String?, receive: @escaping @Sendable (Data) async -> Void) async {
        var failures = 0
        while !Task.isCancelled {
            let socket = URLSession.shared.webSocketTask(with: url)
            socket.maximumMessageSize = 16 * 1024 * 1024
            socket.resume()
            do {
                try await withTaskCancellationHandler {
                    if let subscribe { try await socket.send(.string(subscribe)) }
                    let heartbeat = Task {
                        while !Task.isCancelled {
                            try await Task.sleep(for: .seconds(25))
                            socket.sendPing { error in
                                if error != nil { socket.cancel(with: .goingAway, reason: nil) }
                            }
                        }
                    }
                    defer { heartbeat.cancel() }
                    while !Task.isCancelled {
                        let message = try await socket.receive()
                        switch message {
                        case .data(let data): await receive(data)
                        case .string(let string): await receive(Data(string.utf8))
                        @unknown default: break
                        }
                        failures = 0
                    }
                } onCancel: { socket.cancel(with: .normalClosure, reason: nil) }
            } catch {
                socket.cancel(with: .goingAway, reason: nil)
                if Task.isCancelled { return }
                try? await Task.sleep(for: .seconds(retryDelay(failures) + Double.random(in: 0...0.5)))
                failures += 1
            }
        }
    }
}

/// Fan out one WebSocket per exchange. Coalesce changes while a chart grid opens.
actor TradeHub {
    static let shared = TradeHub()
    private typealias Sink = AsyncStream<TradePrint>.Continuation
    private var clients: [DataProviderID: [String: [UUID: Sink]]] = [:]
    private var tasks: [DataProviderID: Task<Void,Never>] = [:]
    private var latest: [DataProviderID: [String:Int64]] = [:]

    func subscribe(_ symbol: MarketSymbol) -> AsyncStream<TradePrint> {
        let (stream, sink) = AsyncStream<TradePrint>.makeStream(bufferingPolicy: .bufferingNewest(4096))
        let venue = symbol.provider, pair = symbol.providerSymbol, id = UUID()
        let count = clients.values.flatMap { $0.values }.reduce(0) { $0 + $1.count }
        guard !venue.requiresAPIKey, count < 200 else { sink.finish(); return stream }
        let newPair = clients[venue]?[pair] == nil
        clients[venue,default: [:]][pair,default: [:]][id] = sink
        sink.onTermination = { _ in Task { await self.remove(venue, pair, id) } }
        if newPair { reconnect(venue) }
        return stream
    }

    private func remove(_ venue: DataProviderID, _ pair: String, _ id: UUID) {
        clients[venue]?[pair]?[id] = nil
        if clients[venue]?[pair]?.isEmpty == true {
            clients[venue]?[pair] = nil
            reconnect(venue)
        }
    }

    private func reconnect(_ venue: DataProviderID) {
        tasks[venue]?.cancel()
        guard let pairs = clients[venue]?.keys.sorted(), !pairs.isEmpty else { return }
        let endpoint: String, body: [String:Any]
        switch venue {
        case .binance:
            endpoint = "wss://stream.binance.com:9443/ws"
            body = ["method":"SUBSCRIBE", "params":pairs.map { $0.lowercased() + "@trade" }, "id":1]
        case .kraken:
            endpoint = "wss://ws.kraken.com/v2"
            body = ["method":"subscribe", "params":["channel":"trade", "symbol":pairs] as [String:Any]]
        case .coinbase:
            endpoint = "wss://ws-feed.exchange.coinbase.com"
            body = ["type":"subscribe", "product_ids":pairs, "channels":["matches","heartbeat"]]
        default: return
        }
        guard let url = URL(string: endpoint), let payload = try? JSONSerialization.data(withJSONObject: body) else { return }
        tasks[venue] = Task {
            try? await Task.sleep(for: .milliseconds(350))
            await WebSocketClient.run(url: url, subscribe: String(decoding: payload, as: UTF8.self)) { data in
                await self.deliver(TradePrint.decode(data, provider: venue), venue)
            }
        }
    }

    private func deliver(_ prints: [(String,TradePrint)], _ venue: DataProviderID) {
        for (pair, trade) in prints {
            guard let sinks = clients[venue]?[pair], trade.id > (latest[venue]?[pair] ?? -1) else { continue }
            latest[venue,default: [:]][pair] = trade.id
            for sink in sinks.values { sink.yield(trade) }
        }
    }
}
