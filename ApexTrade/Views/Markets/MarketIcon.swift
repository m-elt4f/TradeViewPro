import SwiftUI

struct MarketIcon: View {
    let symbol: MarketSymbol
    var size: CGFloat = 28
    var body: some View {
        Group {
            if symbol.isCrypto {
                Image("Token" + symbol.base).resizable().scaledToFit()
            } else {
                Image(systemName:symbol.assetClass.symbolIcon).foregroundStyle(LiquidGlassTheme.accent)
            }
        }
        .frame(width:size,height:size)
        .accessibilityHidden(true)
    }
}
