import SwiftUI

struct MarketIcon: View {
    private static let images = NSCache<NSString,UIImage>()
    private func logo(_ key: String) -> Image {
        if let image = Self.images.object(forKey:key as NSString) { return Image(uiImage:image) }
        guard let loaded = UIImage(named:key) else { return Image(systemName:"circle") }
        let image = loaded.preparingForDisplay() ?? loaded
        Self.images.setObject(image,forKey:key as NSString)
        return Image(uiImage:image)
    }
    let symbol: MarketSymbol
    var size: CGFloat = 28
    var body: some View {
        Group {
            if symbol.isCrypto {
                logo("Token" + symbol.base).resizable().interpolation(.medium).scaledToFit()
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.16),lineWidth:0.6))
            } else {
                Image(systemName:symbol.assetClass.symbolIcon).foregroundStyle(LiquidGlassTheme.accent)
            }
        }
        .frame(width:size,height:size)
        .accessibilityHidden(true)
    }
}
