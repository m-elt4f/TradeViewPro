import XCTest
@testable import ApexTrade

final class StorageAndModelsTests: XCTestCase {

    func testWatchlistCodableRoundTrip() throws {
        let wl = Watchlist(name: "Swing Ideas", symbolIDs: [SymbolCatalog.defaults[0].id])
        let data = try JSONEncoder().encode(wl)
        let decoded = try JSONDecoder().decode(Watchlist.self, from: data)
        XCTAssertEqual(decoded.name, "Swing Ideas")
        XCTAssertEqual(decoded.symbolIDs.count, 1)
    }

    func testSavedChartLayoutCodableRoundTrip() throws {
        let pane = ChartPaneConfig(symbolID: SymbolCatalog.defaults[0].id, timeframe: .h4, chartType: .heikinAshi, indicators: [IndicatorConfig(type: .bollingerBands)])
        let layout = SavedChartLayout(name: "Main 4H", layoutMode: .quad, isSynchronized: true, panes: [pane])
        let data = try JSONEncoder().encode(layout)
        let decoded = try JSONDecoder().decode(SavedChartLayout.self, from: data)
        XCTAssertEqual(decoded.layoutMode, .quad)
        XCTAssertEqual(decoded.panes.first?.chartType, .heikinAshi)
    }
}
