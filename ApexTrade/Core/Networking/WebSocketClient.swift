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
                  price > 0, size > 0, id >= 0, time.timeIntervalSinceNow <= 10 else { continue }
            output.append((product, TradePrint(id: id, time: time, price: price, size: size, buy: buy)))
        }
        return output
    }
}

private actor SocketWatchdog {
    private var received = ContinuousClock.now
    func touch() { received = .now }
    func expired() -> Bool { received.duration(to:.now) > .seconds(18) }
}

enum WebSocketClient {
    static func retryDelay(_ failures: Int) -> Double { min(60, pow(2, Double(max(0,min(6,failures))))) }

    static func rejected(_ data: Data) -> Bool {
        guard let obj = try? JSONSerialization.jsonObject(with:data) as? [String:Any] else { return false }
        return obj["type"] as? String == "error" || obj["success"] as? Bool == false
    }

    static func run(url: URL, subscribe: String?, disconnected: @escaping @Sendable () async -> Void = {},
                    receive: @escaping @Sendable (Data) async -> Void) async {
        var failures = 0
        while !Task.isCancelled {
            let socket = URLSession.shared.webSocketTask(with:url)
            socket.maximumMessageSize = 16 * 1024 * 1024
            let watch = SocketWatchdog()
            let started = ContinuousClock.now
            socket.resume()
            do {
                try await withTaskCancellationHandler {
                    let watchdog = Task {
                        // A pong alone cannot prove that subscribed market channels are alive.
                        while !Task.isCancelled {
                            try await Task.sleep(for:.seconds(6))
                            if await watch.expired() {
                                socket.cancel(with:.goingAway,reason:nil)
                                break
                            }
                            socket.sendPing { error in
                                if error != nil { socket.cancel(with:.goingAway,reason:nil) }
                            }
                        }
                    }
                    defer { watchdog.cancel() }
                    if let subscribe { try await socket.send(.string(subscribe)) }
                    while !Task.isCancelled {
                        let data: Data
                        switch try await socket.receive() {
                        case .data(let bytes): data = bytes
                        case .string(let text): data = Data(text.utf8)
                        @unknown default: continue
                        }
                        if rejected(data) { throw NetworkError.noData }
                        await watch.touch()
                        try Task.checkCancellation()
                        await receive(data)
                    }
                } onCancel: { socket.cancel(with:.normalClosure,reason:nil) }
            } catch {
                socket.cancel(with:.goingAway,reason:nil)
                if Task.isCancelled { return }
                await disconnected()
                if started.duration(to:.now) >= .seconds(30) { failures = 0 }
                try? await Task.sleep(for:.seconds(retryDelay(failures) + Double.random(in:0...0.5)))
                failures += 1
            }
        }
    }
}

struct TradeCursor {
    private var previous: TradePrint?
    mutating func accept(_ trade: TradePrint) -> Bool {
        if let p = previous, trade.id <= p.id || trade.time < p.time { return false }
        previous = trade
        return true
    }
}

/// Each foreground session has one stable connection per venue, independent of visible charts.
actor TradeHub {
    static let shared = TradeHub()
    private typealias Sink = AsyncStream<TradePrint>.Continuation
    private var clients: [String:[UUID:Sink]] = [:]
    private var cursors: [String:TradeCursor] = [:]
    private var pending: [String:[TradePrint]] = [:]
    private var sessions: [DataProviderID:UUID] = [:]
    private var connections = Set<DataProviderID>()
    private var generations: [DataProviderID:Int] = [:]
    private let symbols = Dictionary(uniqueKeysWithValues:SymbolCatalog.streamed.map { ($0.providerSymbol,$0) })

    func subscribe(_ symbol: MarketSymbol) -> AsyncStream<TradePrint> {
        let (stream,sink) = AsyncStream<TradePrint>.makeStream(bufferingPolicy:.bufferingNewest(4096))
        let id = UUID()
        clients[symbol.id,default:[:]][id] = sink
        sink.onTermination = { _ in Task { await self.remove(symbol.id,id) } }
        return stream
    }

    private func remove(_ symbol: String, _ id: UUID) {
        clients[symbol]?[id] = nil
        if clients[symbol]?.isEmpty == true { clients[symbol] = nil }
    }

    struct Batch: Sendable {
        let trades: [String:[TradePrint]]
        let connected: Set<DataProviderID>
        let generations: [DataProviderID:Int]
    }

    func drain() -> Batch {
        defer { pending = [:] }
        return Batch(trades:pending,connected:connections,generations:generations)
    }

    func revision(_ venue: DataProviderID) -> Int? {
        connections.contains(venue) ? generations[venue] : nil
    }

    func run(_ venue: DataProviderID) async {
        let pairs = symbols.values.filter { $0.provider == venue }.map(\.providerSymbol).sorted()
        let endpoint: String, body: [String:Any]
        switch venue {
        case .kraken:
            endpoint = "wss://ws.kraken.com/v2"
            body = ["method":"subscribe","params":["channel":"trade","symbol":pairs,"snapshot":false] as [String:Any]]
        case .coinbase:
            endpoint = "wss://ws-feed.exchange.coinbase.com"
            body = ["type":"subscribe","product_ids":pairs,"channels":["matches","heartbeat"]]
        default: return
        }
        guard let url = URL(string:endpoint), let payload = try? JSONSerialization.data(withJSONObject:body) else { return }
        let session = UUID()
        sessions[venue] = session
        connections.remove(venue)
        await WebSocketClient.run(url:url,subscribe:String(decoding:payload,as:UTF8.self),disconnected:{
            await self.lost(venue,session)
        }) { data in
            await self.receive(data,venue,session)
        }
        lost(venue,session)
    }

    private func lost(_ venue: DataProviderID, _ session: UUID) {
        if sessions[venue] == session { connections.remove(venue) }
    }

    private func receive(_ data: Data, _ venue: DataProviderID, _ session: UUID) {
        guard sessions[venue] == session, !Task.isCancelled else { return }
        let prints = TradePrint.decode(data,provider:venue)
        if !connections.contains(venue) {
            guard let obj = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
                  !prints.isEmpty || obj["type"] as? String == "subscriptions" ||
                  obj["success"] as? Bool == true else { return }
            connections.insert(venue)
            generations[venue,default:0] += 1
        }
        for (pair,trade) in prints {
            guard let market = symbols[pair], market.provider == venue,
                  cursors[market.id,default:TradeCursor()].accept(trade) else { continue }
            pending[market.id,default:[]].append(trade)
            if let sinks = clients[market.id] {
                for sink in sinks.values { sink.yield(trade) }
            }
        }
    }
}
