import SwiftUI

/// One path per shade. The same sprite stays on its source grid at every zoom.
private struct ReactionIcon {
    private let layers: [(Path, Color)]

    init(_ palette: [Int], _ rows: [String]) {
        var paths = Array(repeating:Path(),count:palette.count)
        for (y,row) in rows.enumerated() {
            for (x,index) in row.utf8.enumerated() where index != 46 {
                paths[Int(index)-48].addRect(CGRect(x:x,y:y,width:1,height:1))
            }
        }
        layers = zip(paths,palette).map { ($0,Color(rgb:$1)) }
    }

    func draw(_ x: Int, _ y: Int, in ctx: GraphicsContext) {
        var art = ctx
        art.translateBy(x:CGFloat(x),y:CGFloat(y))
        for (path,color) in layers {
            art.fill(path,with:.color(color),style:FillStyle(antialiased:false))
        }
    }

    static let heart = ReactionIcon([0x843e65,0xc44870,0xfa6586,0xffacaf,0xfff4da],[
        "..000...000..",
        ".03330003330.",
        "0344320322230",
        "0342222222220",
        "0322222222210",
        "0222222222210",
        ".02222222210.",
        "..022222210..",
        "...0222210...",
        "....02210....",
        ".....010.....",
        "......0......"
    ])
    static let sleep = ReactionIcon([0x445582,0xbaebff,0xfffce6],[
        "0000000","0222220","0111200","..0200.",".0200..","0021110","0222220","0000000"
    ])
    static let letter = ReactionIcon([0x825374,0xe3a05b,0xffd775,0xfff6cd,0xd55270],[
        ".00000000000.",
        "0333333333330",
        "0213333333120",
        "0221133311220",
        "0222211122220",
        "0222144412220",
        "0211244421120",
        "0122224222210",
        "0111111111110",
        ".00000000000."
    ])
    static let rock = ReactionIcon([0x4a4c69,0x81839d,0xb5ccbf,0xe4efce],[
        "....0000....","...033220...","..0322220...","..02222100..",
        ".0022111220.","032011112210","022101111110",".0000000000."
    ])
    static let kelp = ReactionIcon([0x326772,0x4fa687,0x9fe896],[
        "..00....00.","..020..0210","..0210.0210","...010.010.",
        "00.020.010.","020.01010..","021001020..",".02101010..",
        "..0111110..","...00000..."
    ])
    static let drop = ReactionIcon([0x356795,0x51b9ce,0x89ecdc,0xfffee2],[
        "....0....","...020...","...020...","..02210..",".0222210.",
        "023322210","023222210","022222110",".0111110.","..00000.."
    ])
    static let book = ReactionIcon([0x663f60,0xd96770,0xfff9dc,0xefbd8e,0x966779],[
        "..0000...0000..",
        ".0222200022220.",
        "002222232222200",
        "012444232444210",
        "012222232222210",
        "012442232244210",
        "013333232333310",
        ".0111133311110.",
        "..00001110000..",
        "......000......"
    ])
    static let sleepMask = ReactionIcon([0x57436c,0x9375b7,0xcbb8f7,0xffedb9],[
        "....0000.0000.",
        "00002222022220",
        "01102322223220",
        "....0200200020",
        "....011101110.",
        ".....000.000.."
    ])
    static let bathDuck = ReactionIcon([0x784252,0xffdb66,0xfff7b3,0xf28c50,0x353750],[
        ".0000.....",
        "021110....",
        "021410..00",
        "0311100010",
        ".011111210",
        ".011331110",
        "..0333330.",
        "...00000.."
    ])
    static let drawer = ReactionIcon([0x804657,0xd58b5b,0xffcf89,0xfffae1,0xcd97a1],[
        "0000000000000000",
        "0222220000222220",
        "0111103333011110",
        "0111103344011110",
        ".01111000011110.",
        "..000111111000..",
        ".....000000....."
    ])
    static let sock = ReactionIcon([0x893f61,0xf28582,0xffaf98,0xfffae1],[
        "000000.",
        "033330.",
        "021110.",
        "033330.",
        "021110.",
        "0211100",
        "0111110",
        ".011330",
        "..0000."
    ])
}

private extension GraphicsContext {
    func pixels(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Color) {
        fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(color),style:FillStyle(antialiased:false))
    }

    func sparkle(_ x: Int, _ y: Int) {
        pixels(x-1,y,3,1,Color(rgb:0xfff5bd))
        pixels(x,y-2,1,5,.white)
    }

    /// Scanline spans give bubbles and lamp halos the same staircase edges.
    func disc(_ x: Int, _ y: Int, _ radius: Int, _ color: Color, ring: Bool = false) {
        var path = Path()
        for r in (ring ? radius-1 : radius)...radius {
            let limit = Double(r)+0.45
            for row in -r...r {
                let half = Int(sqrt(limit*limit-Double(row*row)))
                path.addRect(CGRect(x:x-half,y:y+row,width:2*half+1,height:1))
            }
        }
        fill(path,with:.color(color),style:FillStyle(eoFill:ring,antialiased:false))
    }

    func pearl(_ x: Int, _ y: Int, _ radius: Int) {
        disc(x,y,radius,Color(rgb:0x74efe3).opacity(0.14))
        disc(x,y,radius,Color(rgb:0xddfff4).opacity(0.9),ring:true)
        let shine = Int(Double(radius)*0.6)
        pixels(x-shine,y-shine,max(1,radius/3),1,.white)
        pixels(x-shine,y-shine,1,max(1,radius/3),.white)
        pixels(x-1,y+radius,3,1,Color(rgb:0x58b6cb))
    }
}

/// Local origin is the top-left corner of the resident's 40 × 40 source cell.
struct ResidentReactions: View {
    let motion: TankMotion
    let outfit: Outfit
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var seated: Bool {
        motion.pose.action == .sit && motion.pose.frame == 3 &&
            (motion.currentProp == .nook || motion.currentProp == .tub)
    }

    var body: some View {
        if motion.heartUntil > motion.clock || motion.asleep || seated || motion.chasing || (motion.hidden && outfit == .slicker) {
            GeometryReader { proxy in
                let pitch = min(proxy.size.width,proxy.size.height)/40
                Canvas { ctx, _ in
                    ctx.translateBy(x:12*pitch,y:28*pitch)
                    ctx.scaleBy(x:pitch,y:pitch)
                    draw(in:ctx)
                }
                .frame(width:64*pitch,height:72*pitch)
                .offset(x:-12*pitch,y:-28*pitch)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    private func draw(in ctx: GraphicsContext) {
        let tick = reduced ? 6 : Int(motion.clock*12)
        let left = motion.facingLeft
        if seated {
            // Mirror just this layer with the seated pose. Keep book and
            // suds in front of Pip even when the chair is behind the body.
            var front = ctx
            if !left {
                front.translateBy(x:40,y:0)
                front.scaleBy(x:-1,y:1)
            }
            if motion.currentProp == .nook {
                readBook(in:front,tick:tick)
            } else {
                bubbleBath(in:front,tick:tick)
            }
        }
        if motion.asleep && motion.currentProp == .bed && motion.companions.contains(.nightstand) {
            var mask = ctx
            if left {
                mask.translateBy(x:40,y:0)
                mask.scaleBy(x:-1,y:1)
            }
            ReactionIcon.sleepMask.draw(23,17,in:mask)
        }
        if outfit == .slicker && motion.hidden {
            for i in 0..<5 {
                let step = (tick+i*7)%16
                let x = 4+8*i
                if step < 13 {
                    let y = 3*step-2
                    ctx.pixels(x,y,1,4,Color(rgb:0x7aebc6))
                    ctx.pixels(x,y+2,1,1,.white)
                } else {
                    let d = step-12
                    ctx.pixels(x-d,36-d,1,1,.white)
                    ctx.pixels(x+d,36-d,1,1,.white)
                }
            }
        }
        if motion.chasing {
            if outfit == .tide {
                ctx.pearl(20,20,20)
                let twinkle = [(37,10),(40,20),(37,30),(30,37)][(tick/3)%4]
                ctx.sparkle(twinkle.0,twinkle.1)
            }
            let frame = reduced ? 12 : Int(motion.actionProgress*30)
            let sway = [0,1,2,1,0,-1,-2,-1][(frame/2)%8]
            let x = (left ? 2 : 38)+sway, y = 17-frame
            if frame < 27 {
                ctx.pearl(x,y,5)
            } else {
                let d = frame-23
                ctx.sparkle(x-d,y)
                ctx.sparkle(x+d,y-2)
                ctx.pixels(x,y-d,1,2,.white)
            }
        }
        if outfit == .courier && motion.asleep && motion.heartUntil <= motion.clock {
            let y = 5 - [0,1,2,1][(tick/4)%4]
            ReactionIcon.letter.draw(left ? 28 : -1,y,in:ctx)
        }
        if motion.heartUntil > motion.clock {
            let step = reduced ? 7 : 15-Int(ceil((motion.heartUntil-motion.clock)*12))
            let x = motion.chasing && !left ? -2 : 29
            let y = 5-step
            ReactionIcon.heart.draw(x,y,in:ctx)
            if step < 6 { ctx.sparkle(x-2,y+7) }
            if step >= 6 && step < 12 { ctx.sparkle(x+13,y) }
            if step >= 12 { ctx.sparkle(x+7,y+16) }
        } else if motion.asleep {
            // Each Z rises from the pillow, drifting toward the facing side.
            for i in 0..<3 {
                let rise = (tick+10*i)%30
                let drift = rise/3
                ReactionIcon.sleep.draw(left ? -drift : 33+drift,9-rise,in:ctx)
            }
        }
    }

    private func readBook(in art: GraphicsContext, tick: Int) {
        ReactionIcon.book.draw(7,21,in:art)
        // A book from the shelf has a teal ribbon and a gilt illustration.
        if motion.companions.contains(.bookshelf) {
            art.pixels(17,27,2,5,Color(rgb:0x327579))
            art.pixels(17,31,1,2,Color(rgb:0x65c4ac))
            art.sparkle(11,25)
        }
        let page = tick % 32
        if page < 6 {
            let edge = 19 - page*2
            art.pixels(min(14,edge),23,abs(14-edge)+1,5,Color(rgb:0xfff4c6))
            art.pixels(edge,21,1,7,Color(rgb:0xd99a71))
        }
    }

    private func bubbleBath(in art: GraphicsContext, tick: Int) {
        // A low scalloped foam line covers the seated feet, following the
        // front edge of the tub from the near-left end toward the towel.
        for (x,y,r) in [(9,28,3),(13,28,5),(17,29,4),(21,28,5),(26,30,4),(31,31,3)] {
            let lift = (tick/5 + x)%3 == 0 ? 1 : 0
            art.disc(x,y-lift,r,Color(rgb:0x99d9db))
            art.disc(x,y-lift-1,r-1,Color(rgb:0xe4fffa))
            art.pixels(x-1,y-lift-r+1,2,1,.white)
        }
        if motion.companions.contains(.duck) {
            ReactionIcon.bathDuck.draw(4,19-(tick/5)%2,in:art)
        }
    }
}

/// One overlay per object. The effects grid uses two sprite pixels per unit.
/// These short reactions run from the resident's visit clock, never on tap alone.
struct PropAction: View {
    let kind: Decoration
    let motion: TankMotion
    let resident: Resident
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var active: Bool { motion.currentProp == kind }
    private var t: Double { reduced ? 0.6 : motion.actionProgress }
    private var printY: Int { 34 - Int((28*min(1,max(0,t-0.38)*4)).rounded()) }
    // Secondary effects do not start another visit or change saved lamp state.
    private var companion: Bool {
        guard motion.currentProp != nil, motion.companions.contains(kind) else { return false }
        return kind == .lamp || kind == .tv || kind == .bookshelf
    }

    var body: some View {
        GeometryReader { proxy in
            let unit = min(proxy.size.width, proxy.size.height) / 32
            ZStack(alignment: .topLeading) {
                if kind == .oyster || active || companion || (kind == .lamp && motion.lampLit) {
                    // Make space above the sprite for thought bubbles without
                    // changing the object hit area or clipping the upper pixels.
                    Canvas { context, _ in
                        context.translateBy(x:unit*8, y:unit*16)
                        context.scaleBy(x:unit,y:unit)
                        draw(in:context)
                    }
                    .frame(width:unit*48,height:unit*48)
                    .offset(x:-unit*8,y:-unit*16)
                }
                if active && kind == .mirror {
                    let face = t < 0.45 ? (motion.mirrorLook ?? resident) : resident
                    ResidentSprite(resident:face,phase:0,pose:.init(facing:motion.facingLeft ? .right : .left))
                        .frame(width:unit*17,height:unit*17)
                        .opacity(0.8)
                        .position(x:unit*15.5,y:unit*14.5)
                }
                if active && kind == .camera && t > 0.38 {
                    ResidentSprite(resident:resident,phase:0,pose:.init())
                        .frame(width:unit*13,height:unit*13)
                        .position(x:unit*21,y:unit*CGFloat(printY-2)/2)
                }
            }.frame(width:proxy.size.width,height:proxy.size.height,alignment:.topLeading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(in context: GraphicsContext) {
        let p = t
        var art = context
        art.scaleBy(x:0.5,y:0.5)
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
            art.pixels(Int((2*x).rounded()),Int((2*y).rounded()),Int(2*w),Int(2*h),color)
        }
        func glint(_ x: Double, _ y: Double, _ color: Color = .white) {
            box(x-1,y,3,1,color)
            box(x,y-1,1,3,color)
        }
        func bubble(_ x: Double, _ y: Double, _ d: Double) {
            art.pearl(Int((2*x+d).rounded()),Int((2*y+d).rounded()),Int(d.rounded()))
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
            if p > 0.38 {
                art.pixels(26,printY-18,32,36,Color(rgb:0x544c72))
                art.pixels(27,printY-17,30,34,Color(rgb:0xfff7da))
                art.pixels(29,printY-15,26,26,Color(rgb:0x8cdcd9))
                art.pixels(36,printY+13,12,1,Color(rgb:0xe8ae92))
            }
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
            if companion {
                // A matching ribbon marks the gap in the shelf.
                art.pixels(19,23,3,8,Color(rgb:0x327579))
                art.pixels(19,30,1,3,Color(rgb:0x65c4ac))
                art.sparkle(21,23)
                break
            }
            bubble(19,0,3)
            bubble(20,-14,14)
            box(23,-5,8,1,.brown)
            box(24,-4,6,1,.brown)
            box(26,-12,1,7,.white)
            for i in 1...4 { box(27,-12+Double(i),Double(i),1,.white) }
        case .lamp:
            if motion.lampLit || companion {
                for (radius,alpha) in [(28,0.08),(22,0.11),(16,0.14),(11,0.22),(6,0.34)] {
                    art.disc(32,36,radius,Color(rgb:0xffe78b).opacity(alpha))
                }
                art.sparkle(19,34)
                art.sparkle(43,43)
            }
            if active { glint(16,17) }
        case .bed:
            if let last = motion.lastSuggestion {
                let symbol: ReactionIcon = last == .rock ? .rock : last == .seaweed ? .kelp : .drop
                bubble(19,-7,10)
                symbol.draw(last == .fountain ? 44 : 42,last == .rock ? -8 : -9,in:art)
            }
        case .beanbag:
            if p > 0.44 { glint(6,9); glint(24,6,.yellow) }
        case .ladder:
            glint(15,6,.yellow)
        case .couch:
            if motion.companions.isEmpty {
                bubble(23,10-p*14,3)
                bubble(26,4-p*13,4)
            }
        case .armchair:
            if (0.18...0.32).contains(p) || reduced {
                art.sparkle(15,25)
                art.sparkle(49,34)
            }
        case .table:
            // Light travels through the recessed pool below the display slots.
            let shift = Int((p*14).rounded())
            for offset in [0,5] {
                let x = 17 + (shift+offset)%13
                let y = 40 + (x-17)/2
                art.pixels(x,y,2,1,Color(rgb:0xe2fff4))
                art.pixels(x+1,y-1,2,1,Color(rgb:0xe2fff4))
            }
            if (0.45...0.65).contains(p) { art.sparkle(29,47) }
        case .tv:
            // Illuminate the fishbowl itself. The cabinet faces the near left.
            let blue = Color(rgb:0x91faff)
            for (radius,opacity) in [(17,0.07),(12,0.12),(7,0.21)] {
                art.disc(21,32,radius,blue.opacity(opacity))
            }
            let rise = Int(p*18)%8
            art.pearl(17,34-rise,1)
            art.pixels(33,43,2,1,Color(rgb:0xa8ffcb))
        case .stool:
            // Two small puffs at cushion contact, synced with Pip's bounce.
            if reduced || (0.22...0.46).contains(p) {
                let d = reduced ? 2 : Int((p-0.22)*50)%6
                for side in [-1,1] {
                    let x = 32 + side*(11+d)
                    art.pixels(x,38-d,2,2,Color(rgb:0xffe4be))
                    art.pixels(x+side*2,40-d,2,1,.white)
                }
            }
        case .nightstand:
            drawer(in:art)
        case .nook:
            if motion.companions.contains(.lamp) {
                art.disc(31,24,15,Color(rgb:0xffeb9c).opacity(0.18))
                art.sparkle(24,21)
            }
        case .rug:
            sandAngel(in:art)
        case .tub:
            for i in 0..<3 {
                let rise = Int(p*52 + Double(i*9))%26
                let drift = [0,1,2,1,0,-1,-2,-1][(rise/3)%8]
                art.pearl([17,45,39][i]+drift,[28,34,29][i]-rise,[2,3,2][i])
            }
        case .hamper:
            // Toss a loose sock into the hull, leaving the mast sock in place.
            // The reach releases at 40% after the draw-back pose.
            let flight = min(1,max(0,(p-0.4)/0.4))
            if flight < 1 && flight > 0 {
                let x = 5 + Int((24*flight).rounded())
                let y = 33 - Int((144*flight*(1-flight)).rounded())
                ReactionIcon.sock.draw(x,y,in:art)
            } else if (0.80...0.90).contains(p) {
                art.sparkle(27,37)
                art.sparkle(36,34)
            }
        default: break
        }
    }

    private func drawer(in art: GraphicsContext) {
        let pull = min(1,min(t,1-t)*4)
        let extensionPixels = Int((pull*8).rounded())
        guard extensionPixels > 0 else { return }
        // Slide the pearl knob down the near-left diagonal. Reveal a folded
        // handkerchief, without redrawing the surface or anything on top.
        for step in 0...extensionPixels {
            let x = 20-step, y = 28+step/2
            art.pixels(x,y,16,5,Color(rgb:0x804657))
            art.pixels(x+1,y,12,2,Color(rgb:0x593f51))
            art.pixels(x+14,y,1,4,Color(rgb:0xd58b5b))
        }
        if extensionPixels >= 6 {
            let lift = reduced ? 2 : [0,1,2,3,2,1][Int(t*24)%6]
            art.pixels(19,29-lift,7,4,Color(rgb:0x58b6a0))
            art.pixels(20,28-lift,5,2,Color(rgb:0xc9f3df))
            art.pixels(21,29-lift,4,1,.white)
        }
        ReactionIcon.drawer.draw(20-extensionPixels,28+extensionPixels/2,in:art)
    }

    private func sandAngel(in art: GraphicsContext) {
        guard (0.18...0.82).contains(t) else { return }
        // Arms and feet sweep opposing arcs into the shallow sandy pile.
        let sweep = reduced ? 5 : Int((t*30).rounded())%12
        let reach = min(sweep,12-sweep)
        for side in [-1,1] {
            for i in 0...reach {
                let x = 29 - 2*i
                let y = 45 + side*(7-i*i/7)
                let color = Color(rgb:i == reach ? 0xfffef1 : 0xffcb81)
                art.pixels(x,y,2,1,color)
                art.pixels(63-x,y,2,1,color)
            }
            art.pixels(17+reach,45+side*6,1,1,.white)
            art.pixels(46-reach,45+side*5,1,1,.white)
        }
    }
}
