import XCTest
import UIKit
@testable import ApexTrade

final class Beta6Tests: XCTestCase {
    @MainActor func testOnboardingMigrationAndNeutralRestore() throws {
        let key = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName:key))
        defer { defaults.removePersistentDomain(forName:key) }
        XCTAssertFalse(AccessModel.onboarded(defaults))
        for old in ["intro.build4","intro.build5","intro.completed"] {
            defaults.set(true,forKey:old)
            XCTAssertTrue(AccessModel.onboarded(defaults))
            defaults.removeObject(forKey:old)
        }
        SessionVault.clear()
        let access = AccessModel()
        if access.seen { XCTAssertEqual(access.page,.checking) }
        else { XCTAssertEqual(access.page,.welcome) }
        XCTAssertNil(access.model)
    }

    #if targetEnvironment(simulator) && DEBUG
    @MainActor func testRealSessionResumeAndRevocation() async throws {
        let access = AccessModel()
        access.proceed()
        await access.check("Simulator Access")
        let initial = try XCTUnwrap(access.model)
        defer { SessionVault.clear(); initial.stopWork() }
        access.suspend()
        access.resume()
        XCTAssertEqual(access.page,.app)
        XCTAssertTrue(access.model === initial)
        await access.check()
        XCTAssertTrue(access.model === initial)
        let cold = AccessModel()
        XCTAssertEqual(cold.page,.app)
        let token = try XCTUnwrap(SessionVault.read())
        var request = URLRequest(url:URL(string:"http://localhost:18475/logout")!)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(["token":token])
        let (_,response) = try await URLSession.shared.data(for:request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode,200)
        await cold.check()
        XCTAssertEqual(cold.page,.invitation)
        XCTAssertNil(cold.model)
        XCTAssertNil(SessionVault.read())
    }
    #endif

    func testSavedVenueIntervalAndFallback() throws {
        let key = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName:key))
        defer { defaults.removePersistentDomain(forName:key) }
        XCTAssertNil(ChartPreference.restore(from:defaults))
        for interval in Timeframe.allCases {
            let selection = ChartPreference(SymbolCatalog.usdt[1],interval)
            selection.store(in:defaults)
            XCTAssertEqual(selection,ChartPreference.restore(from:defaults))
        }
        XCTAssertEqual(ChartPreference(SymbolCatalog.traditional[0],.s1).timeframe,.m1)
        defaults.set(["market":"unknown","interval":"5m"],forKey:"chart.selection")
        XCTAssertNil(ChartPreference.restore(from:defaults))
    }

    func testThreadFollowUpAndRetention() {
        let chat = ChartThread()
        let s = SymbolCatalog.usd[1]
        chat.previous = chat.request("Analyze Bitcoin",symbol:s,tf:.m5)
        XCTAssertEqual(chat.request("15m",symbol:s,tf:.m5)?.symbol.base,"BTC")
        XCTAssertEqual(chat.request("15m",symbol:s,tf:.m5)?.interval,.m15)
        XCTAssertEqual(chat.request("دوباره",symbol:s,tf:.h1)?.interval,.m5)
        XCTAssertEqual(chat.request("این چارت را تحلیل کن",symbol:s,tf:.h1)?.symbol,s)
        XCTAssertNil(chat.request("tell me a joke",symbol:s,tf:.h1))
        for i in 0..<44 { chat.append(ChartMessage(user:i%2==0,text:String(i),rtl:false)) }
        XCTAssertEqual(chat.messages.count,40)
        XCTAssertEqual(chat.messages.first?.text,"4")
        XCTAssertEqual(chat.messages.last?.text,"43")
    }

    @MainActor func testLocalAttachment() async throws {
        let png = UIGraphicsImageRenderer(size:CGSize(width:500,height:800)).pngData { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x:0,y:0,width:500,height:800))
        }
        let preview = await ChartMessage.preview(png)
        XCTAssertEqual(preview?.height,360)
        let invalid = await ChartMessage.preview(Data([1,2]))
        XCTAssertNil(invalid)
        let scan = try await ChartScan.read(png)
        XCTAssertNil(scan.symbol)
        XCTAssertNil(scan.period)
    }
}
