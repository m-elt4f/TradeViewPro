import SwiftUI

struct Welcome: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let finish: () -> Void
    @State private var show = false
    @State private var skipped = false
    private var still: Bool { skipped || reduced || ProcessInfo.processInfo.arguments.contains("-stillIntro") }
    private let bars: [(CGFloat,CGFloat)] = [(372,555),(417,507),(464,475),(512,481),(559,506),(607,541),(658,462),(703,421),(750,397),(799,417),(846,378),(893,344)]
    private func glass(_ title: String, _ size: CGFloat, _ delay: Double) -> some View {
        Text(title).font(.system(size:size,weight:.medium,design:.rounded))
            .foregroundStyle(.linearGradient(colors:[.white,.white.opacity(0.56),.white],startPoint:.top,endPoint:.bottom))
            .shadow(color:.blue.opacity(0.34),radius:13)
            .overlay { sheen(delay+0.18) }.mask(Text(title).font(.system(size:size,weight:.medium,design:.rounded)))
            .opacity(show || still ? 1:0).offset(y:show || still ? 0:14)
            .animation(still ? nil : .easeOut(duration:0.65).delay(delay),value:show)
    }
    @ViewBuilder private func sheen(_ delay: Double) -> some View {
        if !still {
            GeometryReader { g in
                LinearGradient(colors:[.clear,.white.opacity(0.65),.clear],startPoint:.leading,endPoint:.trailing)
                    .frame(width:g.size.width*0.36).rotationEffect(.degrees(19))
                    .offset(x:g.size.width*(show ? 1.3 : -0.6))
                    .animation(.easeInOut(duration:0.84).delay(delay),value:show)
            }.allowsHitTesting(false)
        }
    }
    var body: some View {
        ZStack {
            RadialGradient(colors:[Color(red:0.025,green:0.075,blue:0.16),.black],center:.center,startRadius:0,endRadius:440).ignoresSafeArea()
            GeometryReader { g in
                let width = min(g.size.width*0.99,max(60,g.size.height-96)*0.88,560)
                let k = width/1254
                VStack(spacing:0) {
                    Spacer()
                    glass("Welcome",width*0.125,0.08)
                    glass("To",width*0.067,0.44).padding(.top,10)
                    ZStack(alignment:.topLeading) {
                        Image("BrandEarth").resizable().frame(width:width,height:902*k)
                            .mask(RadialGradient(colors:[.white,.white,.clear],center:UnitPoint(x:0.495,y:0.55),startRadius:365*k,endRadius:445*k))
                            .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.white,location:0.11),.init(color:.white,location:0.96),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
                            .shadow(color:.blue.opacity(0.2),radius:16)
                            .scaleEffect(show || still ? 1:0.66).opacity(show || still ? 1:0)
                            .animation(still ? nil : .spring(duration:0.82,bounce:0.18).delay(0.76),value:show)
                        ForEach(bars.indices,id:\.self) { i in
                            Image("BrandBar\(i)").resizable().scaledToFit().frame(width:36*k)
                                .offset(x:(bars[i].0-18)*k,y:show || still ? (bars[i].1-2)*k : -g.size.height)
                                .animation(still ? nil : .spring(duration:0.62,bounce:0.16).delay(1.42+Double(i)*0.07),value:show)
                        }
                    }.accessibilityHidden(true)
                    Image("BrandTitle").resizable().scaledToFit().frame(width:974*k)
                        .overlay { sheen(2.73).mask(Image("BrandTitle").resizable().luminanceToAlpha()) }
                        .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.white,location:0.08),.init(color:.white,location:0.94),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
                        .blendMode(.screen).accessibilityLabel("Trade World")
                        .opacity(show || still ? 1:0).animation(still ? nil : .easeOut(duration:0.55).delay(2.55),value:show)
                    Spacer()
                    VStack(spacing:6) {
                        Button(action:finish) {
                            Text("Continue").font(.headline).frame(width:205,height:48).liquidGlassPill(isActive:true)
                        }.buttonStyle(.plain)
                            .accessibilityIdentifier("intro.finish")
                        Button("Skip animation") { skipped = true }
                            .font(.footnote).opacity(still ? 0:0.85).disabled(still)
                    }.padding(.bottom,12)
                }.frame(width:g.size.width,height:g.size.height)
            }
        }.environment(\.colorScheme,.dark)
        .onAppear { show = true }
    }
}
