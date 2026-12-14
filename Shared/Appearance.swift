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
        case .crest: "Coral Crest"
        case .bob: "Pearl Bob"
        case .braid: "Kelp Braid"
        }
    }
    var color: Palette {
        switch self {
        case .crest: .coral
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
        case .porcelain: [0xa96468,0xdf9d8b,0xffceb2,0xffe7cc]
        case .peach:     [0x8c4855,0xad594c,0xed986d,0xffcd90]
        case .honey:     [0x825047,0xa46141,0xd98c54,0xf5b569]
        case .chestnut:  [0x5b3442,0x764137,0xac6241,0xdc9460]
        case .cocoa:     [0x3d273d,0x542f34,0x79443a,0xac6647]
        case .espresso:  [0x251c32,0x352133,0x542f31,0x804533]
        case .coral:     [0x603878,0xac4d84,0xf48487,0xffd3a3]
        case .lilac:     [0x4d427c,0x7962ab,0xb1a0ee,0xf5d6ff]
        case .teal:      hair ? [0x145069,0x137c90,0x25bec1,0xb4ffec] : [0x145069,0x116376,0x1dabab,0x96f6d7]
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
    var species = Species.human
    var haircut = Haircut.crest
    var outfit = Outfit.tide
    var skin = Dye.preset(.peach)
    var hair = Dye.preset(.coral)
    var cloth = Dye.preset(.teal)

    var description: String {
        "\(species.title), \(skin.label), \(hair.label) \(haircut.title), \(cloth.label) \(outfit.title)"
    }

    var layers: [String] {
        var result = ["body"]
        if species == .fins { result.append("fins") }
        return result + [outfit.rawValue, haircut.rawValue]
    }

    func pixels(closedEyes: Bool) -> [UInt32] {
        let palette = skin.ramp() + hair.ramp(hair:true) + cloth.ramp() + WardrobePixels.fixed
        var pixels = Array(repeating:UInt32(0), count:40*40)
        for id in layers {
            guard let layer = WardrobePixels.layers[id] else { continue }
            for (i, slot) in layer.enumerated() where slot != 46 {
                pixels[i] = (UInt32(palette[Int(slot)-65]) << 8) | 255
            }
        }
        if closedEyes {
            for x in [16,17,22,23] {
                pixels[14*40+x] = (UInt32(palette[3]) << 8) | 255
                pixels[15*40+x] = 0x281d40ff
            }
        }
        return pixels
    }

    func image(closedEyes: Bool = false) -> CGImage? {
        let rgba = pixels(closedEyes:closedEyes).map(\.bigEndian)
        let data = rgba.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data:data as CFData),
              let colorSpace = CGColorSpace(name:CGColorSpace.sRGB) else { return nil }
        return CGImage(width:40, height:40, bitsPerComponent:8, bitsPerPixel:32,
                       bytesPerRow:160, space:colorSpace,
                       bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider:provider, decode:nil, shouldInterpolate:false, intent:.defaultIntent)
    }
}
