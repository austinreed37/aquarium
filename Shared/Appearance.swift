import Foundation
import CoreGraphics

enum Species: String, Codable, CaseIterable {
    case human, fins
    var title: String { self == .human ? "Human" : "Finfolk" }
}

enum Haircut: String, Codable, CaseIterable {
    case crest, bob, braid
    var title: String {
        switch self {
        case .crest: "Finn Hood"
        case .bob: "Pearl Bob"
        case .braid: "Kelp Braid"
        }
    }
    var color: Palette {
        switch self {
        case .crest: .teal
        case .bob: .lilac
        case .braid: .teal
        }
    }
}

enum Outfit: String, Codable, CaseIterable {
    case tide, slicker, courier
    var title: String {
        switch self {
        case .tide: "Tide Suit"
        case .slicker: "Rain Slicker"
        case .courier: "Courier Coat"
        }
    }
    var color: Palette {
        switch self {
        case .tide: .teal
        case .slicker: .gold
        case .courier: .indigo
        }
    }
}

enum Palette: String, Codable {
    case porcelain, peach, honey, chestnut, cocoa, espresso
    case coral, lilac, teal, gold, indigo, pearl
    static let skin: [Self] = [.porcelain,.peach,.honey,.chestnut,.cocoa,.espresso]
    static let dyes: [Self] = [.coral,.lilac,.teal,.gold,.indigo,.pearl]

    // The three default ramps use the final sRGB colors from Art/Swimmer.png.
    func ramp(hair: Bool) -> [Int] {
        switch self {
        case .porcelain: [0xbbb1d4,0xe5def1,0xfffcf1,0xffffff]
        case .peach:     [0xa25961,0xd88877,0xffc8a1,0xffe3be]
        case .honey:     [0x825047,0xa46141,0xd98c54,0xf5b569]
        case .chestnut:  [0x5b3442,0x764137,0xac6241,0xdc9460]
        case .cocoa:     [0x3d273d,0x542f34,0x79443a,0xac6647]
        case .espresso:  [0x251c32,0x352133,0x542f31,0x804533]
        case .coral:     [0x8b4565,0xd86478,0xff9290,0xffcbb1]
        case .lilac:     [0x4d427c,0x7962ab,0xb1a0ee,0xf5d6ff]
        case .teal:      [0x4dadab,0x6acebe,0x9de5d2,0xd3f8df]
        case .gold:      [0x98434e,0xd7753c,0xffb332,0xfff1a4]
        case .indigo:    [0x37345e,0x44468d,0x6275c6,0xb6ddff]
        case .pearl:     [0x6e799d,0x97b4ce,0xe0edf6,0xfffeed]
        }
    }
}

enum Dye: Codable, Hashable {
    case preset(Palette)
    case custom(Int)

    var label: String {
        switch self {
        case .preset(let color): color.rawValue.capitalized
        case .custom(let rgb): String(format:"#%06X",rgb & 0xffffff)
        }
    }

    func ramp(hair: Bool = false) -> [Int] {
        switch self {
        case .preset(let color): return color.ramp(hair:hair)
        case .custom(let rgb):
            // The selected sRGB stays exact in the midtone. Retain shadows
            // and highlights even for saturated colors.
            func blend(_ end: Int, _ amount: Double) -> Int {
                var mixed = 0
                for shift in [16,8,0] {
                    let channel = Double((rgb >> shift) & 255)
                    let goal = Double((end >> shift) & 255)
                    mixed |= Int((channel + (goal-channel)*amount).rounded()) << shift
                }
                return mixed
            }
            return [blend(0x000000,0.70), blend(0x000000,0.36), rgb & 0xffffff, blend(0xffffff,0.42)]
        }
    }
}

struct Appearance: Hashable, Codable {
    var species = Species.fins
    var haircut = Haircut.crest
    var outfit = Outfit.tide
    var skin = Dye.preset(.porcelain)
    var hair = Dye.preset(.teal)
    var cloth = Dye.preset(.teal)

    var description: String {
        "\(species.title), \(skin.label), \(hair.label) \(haircut.title), \(cloth.label) \(outfit.title)"
    }

    func image(closedEyes: Bool = false, pose: SpritePose = .init()) -> CGImage? {
        let rgba = pixels(closedEyes:closedEyes,pose:pose).map(\.bigEndian)
        let data = rgba.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data:data as CFData),
              let colorSpace = CGColorSpace(name:CGColorSpace.sRGB) else { return nil }
        return CGImage(width:40, height:40, bitsPerComponent:8, bitsPerPixel:32,
                       bytesPerRow:160, space:colorSpace,
                       bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider:provider, decode:nil, shouldInterpolate:false, intent:.defaultIntent)
    }
}

enum SpriteFacing: String, Codable, CaseIterable { case down, up, left, right }
enum SpriteAction: String, Codable, CaseIterable { case stand, walk, swim, transition, reach, sit, climb, sleep }
struct SpritePose: Hashable, Codable {
    var facing: SpriteFacing = .down
    var action: SpriteAction = .stand
    var frame: Int = 0
}

extension SpritePose {
    // Low bits retain the settled sit stance for the torso and hands.
    static let crossedAnkles = 7
    static let feetUp = 11
    static let angelWide = 7
    static let angelNarrow = 11
    var sandAngel: Bool { action == .sleep && (frame == Self.angelWide || frame == Self.angelNarrow) }
    static func breathingFrame(at time: Double) -> Int { Int(time/0.8)%4 }

    /// Keep the contact pose even when motion has been disabled.
    var still: Self {
        switch action {
        case .walk, .transition, .stand: Self(facing:facing)
        case .swim: Self(facing:facing,action:.swim,frame:1)
        case .sleep where sandAngel: Self(facing:facing,action:.sleep,frame:Self.angelWide)
        case .sit where frame == Self.crossedAnkles || frame == Self.feetUp: self
        case .climb, .reach, .sit, .sleep: Self(facing:facing,action:action,frame:3)
        }
    }
}

private typealias Joint = (x: Int, y: Int)

/// Pixel anchors on a fixed 40 × 40 canvas. Arms pivot at the shoulders.
/// The feet plant at row 35, and seated hips meet the cushion at y = 28.
private struct Stance {
    var head: Joint = (0,0)
    var coat: Joint = (0,0)
    var hands: (Joint,Joint) = ((16,28),(23,28))
    var feet: (Joint,Joint) = ((18,34),(22,34))
    var knee: Joint?
    var elbow: Joint?
    var resting = false

    init(_ pose: SpritePose) {
        let i = pose.frame & 3
        let side = pose.facing == .left || pose.facing == .right
        let rear = pose.facing == .up
        switch pose.action {
        case .stand:
            // Shoulders rise before the head. The lower body stays planted.
            coat.y = [0,-1,-1,0][i]
            head.y = [0,0,-1,-1][i]
        case .walk:
            let step = rear ? (i+2)%4 : i
            if side {
                hands = [((14,28),(26,28)),((16,29),(24,29)),((20,29),(23,27)),((17,29),(24,28))][step]
                feet = [((15,33),(24,34)),((17,32),(22,34)),((23,34),(16,33)),((20,34),(22,32))][step]
            } else {
                hands = [((15,27),(24,30)),((16,28),(24,29)),((15,30),(24,27)),((15,29),(23,28))][step]
                feet = [((17,34),(22,32)),((18,34),(21,33)),((18,32),(23,34)),((18,33),(22,34))][step]
            }
        case .swim, .transition:
            let kicks: [(Joint,Joint)] = [((12,31),(26,34)),((15,34),(23,32)),((12,34),(27,31)),((16,31),(24,34))]
            if pose.action == .transition {
                hands = [((16,28),(23,28)),((10,28),(29,28)),((8,25),(31,25)),((6,22),(33,22))][i]
                feet = [((18,34),(22,34)),((15,33),(24,33)),((15,32),(24,32)),kicks[0]][i]
            } else if side {
                hands = [((12,26),(33,22)),((14,28),(30,29)),((17,29),(25,30)),((12,28),(29,25))][i]
                if i == 0 { elbow = (28,26) }
                feet = [((10,30),(18,33)),((13,31),(17,31)),((12,34),(13,29)),((11,32),(18,32))][i]
            } else {
                hands = rear
                    ? [((10,13),(30,13)),((9,19),(31,19)),((8,25),(31,25)),((16,28),(23,28))][i]
                    : [((15,31),(24,31)),((10,29),(29,29)),((8,23),(31,23)),((10,21),(29,21))][i]
                feet = kicks[i]
            }
        case .reach:
            hands.1 = side ? [(25,29),(28,28),(32,26),(36,24)][i] :
                rear ? [(25,29),(28,26),(31,21),(32,14)][i] :
                [(24,28),(26,31),(26,33),(24,34)][i]
            if i >= 1 {
                elbow = side ? [(0,0),(26,29),(28,28),(29,27)][i] :
                    rear ? (27,25) : (26,28)
            }
            hands.0 = [(16,28),(15,28),(14,28),(14,27)][i]
        case .sit:
            let rise = [0,1,2,2][i]
            coat.y = -rise
            head.y = -rise
            hands = [((16,28),(23,28)),((15,27),(24,27)),((14,25),(25,25)),((15,26),(23,25))][i]
            feet = side ? [((18,34),(22,34)),((18,32),(25,32)),((20,31),(27,30)),((21,32),(29,30))][i] :
                rear ? [((18,34),(22,34)),((15,31),(24,31)),((14,29),(25,29)),((13,28),(26,28))][i] :
                [((18,34),(22,34)),((15,32),(24,32)),((14,31),(25,31)),((13,31),(26,31))][i]
            if side && i > 1 { knee = (26,29) }
            if side && pose.frame == SpritePose.crossedAnkles {
                feet = ((28,31),(25,33))
                knee = (26,29)
            } else if side && pose.frame == SpritePose.feetUp {
                feet = ((30,30),(34,28))
                knee = (28,27)
            }
        case .climb:
            hands = [((16,28),(26,26)),((15,26),(33,21)),((14,27),(32,24)),((15,28),(25,28))][i]
            feet = [((18,34),(22,34)),((16,33),(25,31)),((13,31),(28,29)),((17,34),(23,34))][i]
            if i == 1 || i == 2 { knee = (28,27); elbow = (28,26) }
            if rear {
                hands.0 = [(12,28),(8,22),(7,19),(12,29)][i]
                hands.1 = [(28,25),(33,15),(32,20),(27,28)][i]
            } else if !side {
                hands.1 = [(27,28),(30,26),(29,28),(27,29)][i]
                if knee != nil { knee = (24,27) }
            }
        case .sleep:
            if i < 2 {
                self = Stance(SpritePose(facing:pose.facing,action:i == 0 ? .climb : .sit,frame:2))
            } else {
                resting = true
                head = i == 2 ? (3,1) : (side ? (7,2) : (4,2))
                coat = (-2,0)
                hands = ((14,27),(25,25))
                feet = ((10,32),(15,32))
            }
        }
    }
}

private struct PixelCanvas {
    let palette: [UInt32]
    var data = Array(repeating: UInt32(0),count:1600)

    mutating func put(_ x: Int, _ y: Int, _ ink: Int) {
        precondition((0..<40).contains(x) && (0..<40).contains(y))
        data[40*y+x] = palette[ink]
    }

    mutating func stamp(_ name: String, view: Int, offset: Joint, rows: ClosedRange<Int> = 0...39,
                        moving: Bool = false) {
        let part = WardrobePixels.layers[name]![view]
        for (i,slot) in part.data.enumerated() where slot != 46 {
            let x = part.x + i%part.width, y = part.y + i/part.width
            guard rows.contains(y) else { continue }
            // Replace only the hanging sleeves and feet when articulating.
            if moving && (27...29).contains(y) {
                guard (17...23).contains(x) else { continue }
                let shade = x == 17 || x == 23 ? 12 : name == "tide" ? (view == 2 ? 10 : 2) : Int(slot)-65
                put(x+offset.x,y+offset.y,shade)
                continue
            }
            put(x+offset.x,y+offset.y,Int(slot)-65)
        }
    }

    // A one-pixel outline surrounds a continuous path through elbow or knee.
    mutating func limb(_ from: Joint, _ to: Joint, joint: Joint? = nil, sleeve: Bool = false) {
        let points = [from] + (joint.map { [$0] } ?? []) + [to]
        for outline in [true,false] {
            if sleeve && joint != nil && outline {
                for y in -2...1 {
                    for x in -1...2 where (0...1).contains(x) || (-1...0).contains(y) {
                        put(to.x+x,to.y+y,12)
                    }
                }
            }
            for (a,b) in zip(points,points.dropFirst()) {
                let n = max(1,abs(b.x-a.x),abs(b.y-a.y))
                for step in 0...n {
                    let x = a.x + (b.x-a.x)*step/n, y = a.y + (b.y-a.y)*step/n
                    if outline {
                        for dy in -1...1 {
                            for dx in -1...1 { put(x+dx,y+dy,12) }
                        }
                    } else {
                        let fabric = sleeve && a == from && step*2 < n
                        put(x,y,fabric ? 10 : step == n && !sleeve ? 1 : 2)
                    }
                }
            }
        }
        if sleeve && joint != nil {
            for dy in -1...0 {
                for dx in 0...1 { put(to.x+dx,to.y+dy,2) }
            }
        }
    }

    mutating func body(_ outfit: Outfit, view: Int, pose: SpritePose, stance p: Stance) {
        let x = p.coat.x, y = p.coat.y
        if pose.action == .stand {
            stamp(outfit.rawValue,view:view,offset:(0,0),rows:28...35)
            // Repeat the bordering row to keep the neckline and waist closed
            // during the two in-between frames of the breathing cycle.
            if y < 0 { stamp(outfit.rawValue,view:view,offset:(0,0),rows:27...27) }
            if p.head.y < y { stamp(outfit.rawValue,view:view,offset:(0,-1),rows:24...24) }
            stamp(outfit.rawValue,view:view,offset:p.coat,rows:24...27)
            return
        }
        let leg = pose.action == .sit ? 30 : 31
        limb((18+x,leg+y),p.feet.0)
        limb((22+x,leg+y),p.feet.1,joint:p.knee)
        let handInFront = view == 0 || pose.action == .reach || (pose.action == .climb && p.knee != nil)
        if !handInFront { limb((23+x,26+y),p.hands.1,joint:p.elbow,sleeve:true) }
        stamp(outfit.rawValue,view:view,offset:p.coat,rows:24...leg,moving:true)
        limb((16+x,26+y),p.hands.0,sleeve:true)
        if handInFront { limb((23+x,26+y),p.hands.1,joint:p.elbow,sleeve:true) }
    }

    /// Tuck both knees up and fold one hand under the cheek. The uncovered
    /// pose also works on the rock where there is no blanket to hide limbs.
    mutating func curled(_ look: Appearance) {
        let rows = [
            ".........MMMMMMMM",
            ".......MMKKKKLKKKMM",
            ".....MMKKKJJKKKKKCCMM",
            "....MKJKKKCCCKKCCCCCCM",
            ".MMMKKCCCCCCCCCCCCCCCM",
            "MCBKKCCCCCCCCKKMMMCCM",
            "MCCCMCCCCCBBMKLCCMMM",
            ".MMMBMMCCBBMMJCCBM",
            "..MCCCBMMMM..MMMM",
            "...MMMM"
        ]
        for (dy,row) in rows.enumerated() {
            for (dx,slot) in row.utf8.enumerated() where slot != 46 {
                let hoodie = look.outfit != .tide && dx >= 6 && dx <= 12 && slot == 67
                put(7+dx,22+dy,hoodie ? 10 : Int(slot)-65)
            }
        }
        if look.outfit == .courier {
            for i in 0...3 { put(15+i,25+i,15) }
        }
    }
}

extension Appearance {
    func pixels(closedEyes: Bool, pose: SpritePose = .init()) -> [UInt32] {
        let colors = skin.ramp() + hair.ramp(hair:true) + cloth.ramp() + WardrobePixels.fixed
        var art = PixelCanvas(palette:colors.map { UInt32($0) << 8 | 255 })
        let view = pose.facing == .up ? 2 : pose.facing == .down ? 0 : 1
        let p = Stance(pose)
        if p.resting && pose.frame & 3 == 3 {
            if species == .fins { art.stamp("fins",view:view,offset:(-3,-9),rows:29...33) }
            if pose.sandAngel {
                let wide = pose.frame == SpritePose.angelWide
                art.limb((16,25), wide ? (6,19) : (5,25))
                art.limb((16,26), wide ? (10,35) : (6,29))
                art.limb((23,24), wide ? (18,15) : (13,21),sleeve:true)
                for y in 23...28 {
                    for x in 15...25 { art.put(x,y,y == 23 || y == 28 || x == 15 ? 12 : 10) }
                }
                art.limb((22,27),wide ? (27,34) : (16,30),sleeve:true)
            } else {
                art.curled(self)
            }
        } else {
            if species == .fins && pose.action != .stand {
                art.stamp("fins",view:view,offset:p.coat,rows:29...33)
            }
            art.body(outfit,view:view,pose:pose,stance:p)
            if p.resting { art.limb((18,26),(21,24),sleeve:true) }
        }
        art.stamp("body",view:view,offset:p.head)
        if (closedEyes || (p.resting && !pose.sandAngel)) && view != 2 {
            for eye in view == 0 ? [17,23] : [21,26] {
                for i in 0..<2 { art.put(eye+i+p.head.x,17+p.head.y,2) }
            }
        }
        art.stamp(haircut.rawValue,view:view,offset:p.head)
        if species == .fins {
            art.stamp("fins",view:view,offset:p.head,rows:14...19)
            if pose.action == .stand { art.stamp("fins",view:view,offset:(0,0),rows:29...33) }
        }
        if pose.facing == .left {
            for row in 0..<40 { art.data[(row*40)..<(row*40+40)].reverse() }
        }
        return art.data
    }
}
