import AppKit

@main
struct AppearanceChecks {
    static func rgba(_ image: CGImage) -> [UInt8] {
        let width = image.width, height = image.height
        var bytes = Array(repeating: UInt8(0), count: 4*width*height)
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: width, height: height,
                                    bitsPerComponent: 8, bytesPerRow: 4*width,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x:0,y:0,width:width,height:height))
        }
        return bytes
    }

    static func checkFinn(_ look: Appearance) {
        // Compare each source pixel with the center of its 11 × 11 block
        // in study C. The plate and contact shadow are outside the sprite.
        let url = URL(fileURLWithPath:"Design/Art/PipPrototypes.png")
        let source = CGImageSourceCreateWithURL(url as CFURL,nil)!
        let sheet = CGImageSourceCreateImageAtIndex(source,0,nil)!
        let bytes = rgba(sheet)
        let sprite = look.pixels(closedEyes:false)
        for y in 0..<32 {
            for x in 0..<20 {
                let index = 4*((124+y*11+5)*sheet.width+914+x*11+5)
                let rgb = UInt32(bytes[index])<<16 | UInt32(bytes[index+1])<<8 | UInt32(bytes[index+2])
                let expected = rgb == 0xd4f1e6 || rgb == 0xacddcc ? 0 : rgb<<8 | 255
                let actual = sprite[(4+y)*40+10+x]
                precondition(actual == expected,"Finn (\(x), \(y)): \(String(actual,radix:16)) vs \(String(expected,radix:16))")
            }
        }
    }

    static func checkPoses(_ look: Appearance) {
        for (facing,x,y) in [(SpriteFacing.right,36,24),(.left,3,24),(.up,32,14),(.down,24,34)] {
            let reach = look.pixels(closedEyes:false,pose:.init(facing:facing,action:.reach,frame:3))
            precondition(reach[y*40+x] != 0, "Missed hand contact")
        }
        for facing in [SpriteFacing.right,.left] {
            let rest = look.pixels(closedEyes:false,pose:.init(facing:facing,action:.sleep,frame:3))
            precondition(rest[16*40 + (facing == .right ? 27 : 12)] != 0,"Head missed pillow")
            let sit = look.pixels(closedEyes:false,pose:.init(facing:facing,action:.sit,frame:3))
            precondition(sit[28*40+20] != 0,"Hips missed cushion")
        }
        for action in SpriteAction.allCases {
            for facing in SpriteFacing.allCases {
                var variations = Set<[UInt32]>()
                let still = look.pixels(closedEyes:false,pose:.init(facing:facing))
                for frame in 0..<4 {
                    let pose = SpritePose(facing:facing,action:action,frame:frame)
                    let pixels = look.pixels(closedEyes:false,pose:pose)
                    let blink = look.pixels(closedEyes:true,pose:pose)
                    precondition(pixels.count == 1600 && pose.still.still == pose.still)
                    precondition(!pixels.contains { $0 & 255 != 0 && $0 & 255 != 255 })
                    precondition(variations.insert(pixels).inserted,"Repeated \(action) \(facing) \(frame)")
                    if facing == .up || (action == .sleep && frame >= 2) {
                        precondition(pixels == blink,"Eyes visible from behind or open during sleep")
                    } else {
                        precondition(pixels != blink)
                    }
                    if action == .walk || action == .stand {
                        precondition(pixels[35*40..<36*40].contains { $0 != 0 })
                        precondition(pixels[(36*40)...].allSatisfy { $0 == 0 })
                    }
                    if action == .stand {
                        precondition(pixels[(30*40)...] == still[(30*40)...])
                        precondition(pose.still == SpritePose(facing:facing))
                        let first = pixels.firstIndex(where:{ $0 != 0 })! / 40
                        precondition(first == (frame < 2 ? 4 : 3))
                    }
                    if facing == .left {
                        let right = look.pixels(closedEyes:false,pose:.init(facing:.right,action:action,frame:frame))
                        for row in 0..<40 {
                            let range = (row*40)..<(row*40+40)
                            precondition(pixels[range].elementsEqual(right[range].reversed()))
                        }
                    }
                }
            }
        }
    }

    // Opt in to regenerating only the default artwork and comparison sheet.
    static func export() throws {
        let artwork = NSBitmapImageRep(cgImage:Appearance().image()!)
        try artwork.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Art/Swimmer.png"))
        let stride = 86, left = 126, top = 94
        let width = left+16*stride+24, height = top+9*stride+30
        let sheet = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:height,bitsPerSample:8,
                                      samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let context = NSGraphicsContext(bitmapImageRep:sheet)!
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        let cg = context.cgContext
        cg.interpolationQuality = .none
        func text(_ name:String,_ x:Int,_ y:Int,_ size:Double = 15) {
            let string = NSAttributedString(string:name,attributes:[
                .font:NSFont.systemFont(ofSize:size,weight:.semibold),
                .foregroundColor:NSColor(srgbRed:0.22,green:0.22,blue:0.34,alpha:1)])
            string.draw(at:CGPoint(x:x,y:height-y))
        }
        cg.setFillColor(CGColor(srgbRed:1,green:0.97,blue:0.91,alpha:1))
        cg.fill(CGRect(x:0,y:0,width:width,height:height))
        text("Finn • Movement and gestures",22,44,23)
        for (i,heading) in SpriteFacing.allCases.enumerated() {
            let x = left+i*4*stride
            text(heading.rawValue.capitalized,x+12,top-10)
            for (j,action) in SpriteAction.allCases.enumerated() {
                let y = top+j*stride
                if i == 0 { text(action.rawValue.capitalized,22,y+50) }
                cg.setFillColor(CGColor(srgbRed:0.85,green:0.93,blue:0.90,alpha:j%2 == 0 ? 1 : 0.45))
                cg.fill(CGRect(x:x,y:height-y-stride,width:4*stride-4,height:stride))
                for k in 0..<4 {
                    let pose = SpritePose(facing:heading,action:action,frame:k)
                    cg.draw(Appearance().image(pose:pose)!,in:CGRect(x:x+k*stride+2,y:height-y-82,width:80,height:80))
                }
            }
        }
        text("Wardrobe",22,top+8*stride+50)
        for i in 0..<16 {
            let hair = Haircut.allCases[i%3], coat = Outfit.allCases[(i/3)%3]
            let look = Appearance(species:i < 8 ? .human : .fins,haircut:hair,outfit:coat,
                                  skin:.preset(Palette.skin[i%6]),hair:.preset(hair.color),cloth:.preset(coat.color))
            cg.draw(look.image()!,in:CGRect(x:left+i*stride+2,y:33,width:80,height:80))
        }
        try sheet.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Design/Art/Poses.png"))
    }

    static func main() throws {
        if CommandLine.arguments.contains("--export") { try export() }
        let url = URL(fileURLWithPath:"Art/Swimmer.png")
        let source = CGImageSourceCreateWithURL(url as CFURL,nil)!
        let original = CGImageSourceCreateImageAtIndex(source,0,nil)!
        precondition(original.width == 40 && original.height == 40)
        precondition(rgba(original) == rgba(Appearance().image()!),"Default export differs from the runtime character")
        checkFinn(Appearance())
        let pip = Appearance().pixels(closedEyes:false)
        let indices = pip.indices.filter { pip[$0] != 0 }
        let columns = indices.map { $0 % 40 }
        precondition(columns.min() == 10 && columns.max() == 29)
        precondition(indices.first! / 40 == 4 && indices.last! / 40 == 35)
        let skinTones = Palette.skin.map(Dye.preset) + [.custom(0x852f17)]
        let dyes = Palette.dyes.map(Dye.preset) + [.custom(0x48b6a3)]
        var seen = Set<[UInt32]>()
        for species in Species.allCases {
            for haircut in Haircut.allCases {
                for outfit in Outfit.allCases {
                    checkPoses(Appearance(species:species,haircut:haircut,outfit:outfit))
                    for skin in skinTones {
                        for hair in dyes {
                            for cloth in dyes {
                                let look = Appearance(species:species,haircut:haircut,outfit:outfit,skin:skin,hair:hair,cloth:cloth)
                                let data = try JSONEncoder().encode(look)
                                let loaded = try JSONDecoder().decode(Appearance.self,from:data)
                                precondition(look == loaded)
                                let open = look.pixels(closedEyes:false)
                                precondition(seen.insert(open).inserted,"Duplicate " + look.description)
                                for ramp in [skin.ramp(),hair.ramp(hair:true),cloth.ramp()] {
                                    precondition(open.contains(UInt32(ramp[2]) << 8 | 255),look.description)
                                }
                            }
                        }
                    }
                }
            }
        }
        print("Verified \(seen.count) distinct looks, 4 headings, 8 actions, 4 poses, blinks, export and saves.")
    }
}
