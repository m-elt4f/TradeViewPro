import SwiftUI
import Security
import CryptoKit

struct AccessOrigin: Decodable {
    let origin,signature: String
    static let publicKey = "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE1qY5GTM6/z98F43j4jB3d/7g6s+4KZnLbS6CxKjRSgQsQwgOIsxXqF+Um0gDAM/UdVOJEaI/YH/fBt1Hw6zUCQ=="
    func verified(key: String = Self.publicKey) throws -> String {
        guard let der = Data(base64Encoded:key),let raw = Data(base64Encoded:signature),
              let publicKey = try? P256.Signing.PublicKey(derRepresentation:der),
              let proof = try? P256.Signing.ECDSASignature(rawRepresentation:raw),
              origin.range(of:#"^https://trade-world-access\.[a-z0-9-]+\.workers\.dev$"#,options:.regularExpression) != nil,
              publicKey.isValidSignature(proof,for:Data(origin.utf8)) else { throw AccessError.setup }
        return origin
    }
}
actor OriginResolver {
    static let shared = OriginResolver()
    private var cached: String?
    func resolve() async throws -> String {
        if let cached { return cached }
        let config = URL(string:"https://raw.githubusercontent.com/m-elt4f/TradeViewPro/main/access/origin.json")!
        let (bytes,response) = try await URLSession.shared.data(for:URLRequest(url:config,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:8))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw AccessError.setup }
        let url = try JSONDecoder().decode(AccessOrigin.self,from:bytes).verified()
        cached = url
        return url
    }
}

enum SessionVault {
    private static let query: [String:Any] = [
        kSecClass as String:kSecClassGenericPassword,
        kSecAttrService as String:"com.apextrade.personal.access",
        kSecAttrAccount as String:"session"
    ]
    static func read() -> String? { try? load() }
    struct Receipt: Codable {
        let token: String
        let checked: Date
        let until: Date
        func usable(_ now: Date) -> Bool {
            token.count == 64 && checked <= now && now < until && now.timeIntervalSince(checked) < 300
        }
    }
    static func load() throws -> String? { try receipt()?.token }
    static func receipt() throws -> Receipt? {
        var q = query
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary,&result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess,let bytes = result as? Data else { throw AccessError.storage }
        if let record = try? JSONDecoder().decode(Receipt.self,from:bytes) { return record }
        guard let legacy = String(data:bytes,encoding:.utf8), legacy.count == 64 else { throw AccessError.storage }
        return Receipt(token:legacy,checked:.distantPast,until:.distantPast)
    }
    static func clear() { SecItemDelete(query as CFDictionary) }
    static func save(_ token: String, until: Date) throws {
        let data = try JSONEncoder().encode(Receipt(token:token,checked:Date(),until:until))
        let result = SecItemUpdate(query as CFDictionary,[kSecValueData as String:data] as CFDictionary)
        if result == errSecSuccess { return }
        guard result == errSecItemNotFound else { throw AccessError.storage }
        var q = query
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(q as CFDictionary,nil) == errSecSuccess else { throw AccessError.storage }
    }
}

enum AccessError: String,Error {
    case denied = "Invalid, expired or revoked access. Check case and spaces."
    case limited = "Too many attempts. Please wait before trying again."
    case storage = "Session could not be saved in Keychain."
    case setup = "The owner has not configured the access server."
    case offline = "Unable to verify access. Check the connection and retry."
}

final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession,task: URLSessionTask,willPerformHTTPRedirection response: HTTPURLResponse,newRequest request: URLRequest,completionHandler: @escaping @Sendable (URLRequest?) -> Void) { completionHandler(nil) }
}

enum AccessAPI {
    struct Reply: Decodable { let token: String?; let expiry: Double }
    private static let session = URLSession(configuration:.ephemeral,delegate:NoRedirect(),delegateQueue:nil)
    static func send(_ path: String,value: String) async throws -> Reply {
        #if DEBUG && targetEnvironment(simulator)
        let base = "http://localhost:18475"
        #else
        let base = try await OriginResolver.shared.resolve()
        #endif
        guard let url = URL(string:base+"/"+path) else { throw AccessError.setup }
        var request = URLRequest(url:url,timeoutInterval:10)
        request.httpMethod = "POST"
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody = try JSONEncoder().encode([(path == "activate" ? "code":"token"):value])
        let (bytes,response) = try await session.data(for:request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200:
            let reply = try JSONDecoder().decode(Reply.self,from:bytes)
            guard reply.expiry > Date().timeIntervalSince1970*1000 else { throw AccessError.denied }
            return reply
        case 401,403: throw AccessError.denied
        case 429: throw AccessError.limited
        default: throw AccessError.offline
        }
    }
}

@MainActor @Observable final class AccessModel {
    private(set) var model: AppEnvironment?
    private(set) var seen: Bool
    enum Page { case welcome, checking, invitation, app }
    var page: Page {
        if !seen { return .welcome }
        if model != nil { return .app }
        return restoring ? .checking:.invitation
    }
    private(set) var restoring = true
    @ObservationIgnored private var parked: AppEnvironment?
    static func onboarded(_ defaults: UserDefaults) -> Bool {
        ["intro.completed","intro.build5","intro.build4"].contains { defaults.bool(forKey:$0) }
    }
    init() {
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-testIntro") {
            for key in ["intro.completed","intro.build5","intro.build4"] { UserDefaults.standard.removeObject(forKey:key) }
            SessionVault.clear()
        }
        #endif
        seen = Self.onboarded(.standard)
        if seen {
            UserDefaults.standard.set(true,forKey:"intro.completed")
            resume()
        }
    }
    private(set) var busy = false
    private(set) var message = ""
    private var epoch = 0
    private var deadline = Date.distantPast
    func proceed() {
        UserDefaults.standard.set(true,forKey:"intro.completed")
        restoring = false
        seen = true
    }
    func suspend() {
        epoch += 1
        busy = false
    }
    func resume() {
        guard seen else { return }
        if let record = try? SessionVault.receipt(),record.usable(Date()) {
            deadline = record.until
            if model == nil { model = parked ?? AppEnvironment() }
            parked = nil
            restoring = false
        } else if let model {
            parked = model
            self.model = nil
            restoring = true
        }
    }
    private func invalidate() {
        model?.stopWork(); parked?.stopWork()
        model = nil; parked = nil; restoring = false
        SessionVault.clear()
    }
    func check(_ code: String? = nil) async {
        guard seen,!busy else { return }
        let generation = epoch
        busy = true; message = ""
        defer { if generation == epoch { busy = false } }
        do {
            guard let value = try (code ?? SessionVault.load()) else {
                model?.stopWork(); parked?.stopWork(); parked = nil; model = nil
                restoring = false
                return
            }
            let result = try await AccessAPI.send(code == nil ? "validate":"activate",value:value)
            guard epoch == generation,!Task.isCancelled else { return }
            guard let token = code == nil ? value : result.token, token.count == 64 else { throw AccessError.offline }
            deadline = Date(timeIntervalSince1970:result.expiry/1000)
            try SessionVault.save(token,until:deadline)
            if model == nil { model = parked ?? AppEnvironment() }
            parked = nil; restoring = false
        } catch {
            guard epoch == generation,!Task.isCancelled else { return }
            let problem = error as? AccessError ?? .offline
            if code == nil {
                if problem == .denied { invalidate() }
                else {
                    if let token = SessionVault.read() { try? SessionVault.save(token,until:.distantPast) }
                    if let model { parked = model }
                    model = nil
                    restoring = true
                }
            }
            message = problem.rawValue
        }
    }
    func enforceExpiry() async {
        while model != nil && !Task.isCancelled {
            let seconds = deadline.timeIntervalSinceNow
            if seconds <= 0 {
                epoch += 1
                busy = false
                invalidate()
                message = AccessError.denied.rawValue
                return
            }
            do { try await Task.sleep(for:.seconds(min(30,seconds))) } catch { return }
        }
    }
    func monitor() async {
        if seen { resume(); await check() }
        while !Task.isCancelled {
            let wait = model == nil ? 30.0:min(30.0,max(0,deadline.timeIntervalSinceNow))
            do { try await Task.sleep(for:.seconds(wait)) } catch { return }
            if model != nil {
                if deadline <= Date() { invalidate(); message = AccessError.denied.rawValue }
                else { await check() }
            }
        }
    }
}

struct SessionCheckView: View {
    let access: AccessModel
    var body: some View {
        VStack(spacing:16) {
            if access.message.isEmpty || access.busy { ProgressView().accessibilityLabel("Restoring session") }
            else {
                Text(access.message).multilineTextAlignment(.center)
                Button("Retry") { Task { await access.check() } }.buttonStyle(.borderedProminent)
            }
        }.padding().frame(maxWidth:.infinity,maxHeight:.infinity)
         .background(Color.black.ignoresSafeArea()).environment(\.colorScheme,.dark)
    }
}

struct InviteView: View {
    let access: AccessModel
    @State private var code = ""
    @State private var reveal = false
    var body: some View {
        ZStack {
            LinearGradient(colors:[.black,Color(red:0.025,green:0.09,blue:0.16),.black],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
            ScrollView {
                VStack(spacing:24) {
                    Image("BrandEarth").resizable().scaledToFit().scaleEffect(1.74).frame(width:110,height:110).clipShape(Circle())
                    Image("BrandTitle").resizable().scaledToFit().frame(width:185)
                    Text("Enter Invite Code").font(.title.bold())
                    HStack {
                        Group {
                            if reveal { TextField("Invite code",text:$code) }
                            else { SecureField("Invite code",text:$code) }
                        }.textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("access.code")
                        Button { reveal.toggle() } label: { Image(systemName:reveal ? "eye.slash":"eye") }
                            .accessibilityLabel(reveal ? "Hide code":"Show code")
                    }.padding().liquidGlassCard(cornerRadius:20)
                    Button {
                        let input = code
                        reveal = false; code = ""
                        Task { await access.check(input) }
                    } label: {
                        Text("Activate").font(.headline).frame(maxWidth:.infinity,minHeight:50).liquidGlassPill(isActive:true)
                    }.disabled(code.isEmpty || access.busy)
                    if access.busy { ProgressView("Verifying access…") }
                    if !access.message.isEmpty {
                        Text(access.message).foregroundStyle(.orange).accessibilityIdentifier("access.error")

                    }
                }.padding(28).padding(.top,10).frame(maxWidth:490).frame(maxWidth:.infinity)
            }.scrollDismissesKeyboard(.interactively)
        }.environment(\.colorScheme,.dark)
    }
}
