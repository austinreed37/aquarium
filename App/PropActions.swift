import SwiftUI

/// One overlay per object. The effects grid uses two sprite pixels per unit.
/// These short reactions run from the resident's visit clock, never on tap alone.
struct PropAction: View {
    let kind: Decoration
    let motion: TankMotion
    let resident: Resident
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var active: Bool { motion.currentProp == kind }
    private var t: Double { reduced ? 0.6 : motion.actionProgress }

    var body: some View {
        GeometryReader { proxy in
            let unit = min(proxy.size.width, proxy.size.height) / 32
            ZStack(alignment: .topLeading) {
                if kind == .lamp && motion.lampLit {
                    Circle()
                        .fill(RadialGradient(colors:[.yellow.opacity(0.76),.orange.opacity(0.23),.clear],
                                             center:.center,startRadius:unit,endRadius:unit*16))
                        .frame(width:unit*32,height:unit*32)
                        .position(x:unit*16,y:unit*17)
                }
                if kind == .oyster || active {
                    // Make space above the sprite for thought bubbles without
                    // changing the object hit area or clipping the upper pixels.
                    Canvas { context, _ in
                        context.translateBy(x:unit*8, y:unit*16)
                        context.scaleBy(x:unit,y:unit)
                        draw(in:&context)
                    }
                    .frame(width:unit*48,height:unit*48)
                    .offset(x:-unit*8,y:-unit*16)
                }
                if active && kind == .mirror {
                    let face = t < 0.45 ? (motion.mirrorLook ?? resident) : resident
                    ResidentSprite(resident:face,phase:0,facingLeft:!motion.facingLeft,sleeping:false)
                        .frame(width:unit*17,height:unit*17)
                        .opacity(0.8)
                        .position(x:unit*15.5,y:unit*14.5)
                }
                if active && kind == .camera && t > 0.38 {
                    let rise = min(1, (t - 0.38) * 4)
                    ResidentSprite(resident:resident,phase:0,facingLeft:motion.facingLeft,sleeping:false)
                        .frame(width:unit*13,height:unit*13)
                        .background(Color.cyan.opacity(0.5))
                        .padding(unit).padding(.bottom,unit*2).background(.white)
                        .rotationEffect(.degrees(9))
                        .position(x:unit*21,y:unit*(17-14*rise))
                }
            }.frame(width:proxy.size.width,height:proxy.size.height,alignment:.topLeading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(in context: inout GraphicsContext) {
        let p = t
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
            let rect = CGRect(x:x.rounded(),y:y.rounded(),width:w,height:h)
            context.fill(Path(rect),with:.color(color))
        }
        func glint(_ x: Double, _ y: Double, _ color: Color = .white) {
            box(x-1,y,3,1,color)
            box(x,y-1,1,3,color)
        }
        func bubble(_ x: Double, _ y: Double, _ d: Double) {
            let path = Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d))
            context.fill(path,with:.color(.cyan.opacity(0.3)))
            context.stroke(path,with:.color(.white.opacity(0.94)),lineWidth:0.6)
            box(x+1,y+1,1,1,.white)
        }
        switch kind {
        case .oyster:
            for i in 0..<motion.pearlGlints.count {
                glint(12+Double(i)*4, i == 1 ? 10 : 12, .yellow)
            }
            if active {
                let lift = motion.pearlGlints.count == 3 ? 16.0 : 4.0
                let y = 20 - lift*sin(p * .pi)
                bubble(13.5,y-2.5,5)
                glint(16,y)
            }
        case .camera:
            if p < 0.4 { glint(16,17,.yellow); glint(19,14) }
        case .bubbler:
            for i in 0..<3 {
                let phase = (3*p - Double(i))
                if phase >= 0 && phase <= 1 {
                    let x = 12.0+Double(i)*4
                    let y = [17.0,15.0,19.0][i]
                    bubble(x-1.5,y-1.5-phase*16,3)
                    if phase > 0.65 {
                        box(x+4,-2,3,2,.yellow)
                        box(x+6,-6,1,5,.yellow)
                        box(x+7,-6,2,1,.yellow)
                    }
                }
            }
        case .duck:
            bubble(19,21-p*12,2)
            bubble(21,19-p*14,2.5)
        case .plant:
            let y = 19 - sin(p * .pi)*11
            // Little golden seahorse peeking over the pot.
            box(19,y,5,4,.orange)
            box(17,y+2,3,2,.yellow)
            box(20,y+1,1,1,.black)
            box(21,y+4,3,4,.orange)
            box(19,y+7,4,2,.yellow)
            box(18,y+6,1,2,.orange)
        case .desk:
            box(12,12,8,4,.white)
            for i in 0..<Int(7*p) {
                box(12+Double(i),14+sin(Double(i)*1.5),1,1,.indigo)
            }
        case .carpet:
            for i in 0..<Int(1+5*p) {
                let ink = Color.white.opacity(1-p*0.8)
                box(8+Double(i)*3,i%2 == 0 ? 18 : 21,2,2,ink)
            }
        case .bookshelf:
            bubble(19,0,3)
            bubble(20,-14,14)
            box(23,-5,8,1,.brown)
            box(24,-4,6,1,.brown)
            box(26,-12,1,7,.white)
            for i in 1...4 { box(27,-12+Double(i),Double(i),1,.white) }
        case .lamp:
            glint(16,17)
        case .bed:
            if let last = motion.lastSuggestion {
                let symbol: String = last == .rock ? "mountain.2.fill" : last == .seaweed ? "leaf.fill" : "drop.fill"
                bubble(19,-7,10)
                context.draw(Image(systemName:symbol),in:CGRect(x:21,y:-5,width:6,height:6))
            }
        case .beanbag:
            if p > 0.44 { glint(6,9); glint(24,6,.yellow) }
        case .ladder:
            glint(15,6,.yellow)
        case .couch:
            bubble(23,10-p*14,3)
            bubble(26,4-p*13,4)
        default: break
        }
    }
}
