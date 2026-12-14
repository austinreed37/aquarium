import Foundation
import CoreGraphics
import ImageIO

@main
struct AppearanceChecks {
    static func rgba(_ image: CGImage) -> [UInt8] {
        precondition(image.width == 40 && image.height == 40)
        var bytes = Array(repeating: UInt8(0), count: 6400)
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: 40, height: 40,
                                    bitsPerComponent: 8, bytesPerRow: 160,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x:0,y:0,width:40,height:40))
        }
        return bytes
    }

    static func main() throws {
        let url = URL(fileURLWithPath:"Art/Swimmer.png")
        let source = CGImageSourceCreateWithURL(url as CFURL,nil)!
        let original = CGImageSourceCreateImageAtIndex(source,0,nil)!
        precondition(rgba(original) == rgba(Appearance().image()!), "Default appearance changed")
        precondition(WardrobePixels.layers.values.allSatisfy { $0.count == 1600 })
        let skinTones = Palette.skin.map(Dye.preset) + [.custom(0x852f17)]
        let dyes = Palette.dyes.map(Dye.preset) + [.custom(0x48b6a3)]
        var seen = Set<[UInt32]>()
        for species in Species.allCases {
            for haircut in Haircut.allCases {
                for outfit in Outfit.allCases {
                    for skin in skinTones {
                        for hair in dyes {
                            for cloth in dyes {
                                let look = Appearance(species:species, haircut:haircut, outfit:outfit, skin:skin, hair:hair, cloth:cloth)
                                let data = try JSONEncoder().encode(look)
                                let loaded = try JSONDecoder().decode(Appearance.self,from:data)
                                precondition(look == loaded)
                                let open = look.pixels(closedEyes:false)
                                let closed = look.pixels(closedEyes:true)
                                precondition(seen.insert(open).inserted, "Duplicate " + look.description)
                                for ramp in [skin.ramp(),hair.ramp(hair:true),cloth.ramp()] {
                                    precondition(open.contains(UInt32(ramp[2]) << 8 | 255), look.description)
                                }
                                for x in [16,17,22,23] {
                                    precondition(open[14*40+x] == (x == 16 || x == 23 ? 0xfffae6ff : 0x281d40ff))
                                    precondition(closed[14*40+x] == UInt32(skin.ramp()[3]) << 8 | 255)
                                    precondition(closed[15*40+x] == 0x281d40ff)
                                }
                            }
                        }
                    }
                }
            }
        }
        print("Default artwork matches. Verified \(seen.count) distinct looks, color slots, blinks and save round trips.")
    }
}
