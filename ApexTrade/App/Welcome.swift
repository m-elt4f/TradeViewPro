import SwiftUI

struct Welcome: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let finish: () -> Void
    @State private var show = false
    private var still: Bool { reduced || ProcessInfo.processInfo.arguments.contains("-stillIntro") }
    private let bars: [(CGFloat,CGFloat)] = [(372,555),(417,507),(464,475),(512,481),(559,506),(607,541),(658,462),(703,421),(750,397),(799,417),(846,378),(893,344)]
    private func glass(_ title: String, _ size: CGFloat, _ delay: Double) -> some View {
        Text(title).tracking(title == "To" ? 3 : -1).font(.system(size:size,weight:.light,design:.default))
            .foregroundStyle(.linearGradient(colors:[.white,.white.opacity(0.56),.white],startPoint:.top,endPoint:.bottom))
            .overlay { sheen(delay+0.18) }.mask(Text(title).tracking(title == "To" ? 3 : -1).font(.system(size:size,weight:.light,design:.default)))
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
            RadialGradient(colors:[Color(hex:"#092B43"),Color(hex:"#030915"),.black],center:UnitPoint(x:0.5,y:0.47),startRadius:20,endRadius:365).ignoresSafeArea()
            GeometryReader { g in
                let width = min(g.size.width*0.99,max(60,g.size.height-96)*0.81,560)
                let k = width/1254
                VStack(spacing:0) {
                    Spacer()
                    glass("Welcome",width*0.135,0.08)
                    HStack(spacing:14) {
                        Rectangle().fill(.linearGradient(colors:[.clear,.white.opacity(0.4)],startPoint:.leading,endPoint:.trailing)).frame(width:width*0.14,height:1)
                        glass("To",width*0.052,0.42)
                        Rectangle().fill(.linearGradient(colors:[.white.opacity(0.4),.clear],startPoint:.leading,endPoint:.trailing)).frame(width:width*0.14,height:1)
                    }.padding(.vertical,width*0.026).opacity(show || still ? 1:0)
                        .animation(still ? nil:.easeOut(duration:0.55).delay(0.42),value:show)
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
                    Image("BrandTitle").resizable().scaledToFit().frame(width:862*k)
                        .overlay { sheen(2.73).mask(Image("BrandTitle").resizable().luminanceToAlpha()) }
                        .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.white,location:0.08),.init(color:.white,location:0.94),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
                        .padding(.top,12*k).blendMode(.screen).accessibilityLabel("Trade World")
                        .opacity(show || still ? 1:0).animation(still ? nil : .easeOut(duration:0.55).delay(2.55),value:show)
                    Spacer()
                    VStack(spacing:6) {
                        Button(action:finish) {
                            HStack {
                                Text("Continue").font(.headline)
                                Image(systemName:"arrow.right").font(.body.weight(.medium))
                            }.frame(maxWidth:268,minHeight:54).liquidGlassPill(isActive:true)
                        }.buttonStyle(.plain)
                            .accessibilityIdentifier("intro.finish")
                            .opacity(show || still ? 1:0).animation(still ? nil:.easeOut(duration:0.55).delay(3.15),value:show)
                    }.padding(.bottom,12)
                }.frame(width:g.size.width,height:g.size.height)
            }
        }.environment(\.colorScheme,.dark)
        .onAppear { show = true }
    }
}
