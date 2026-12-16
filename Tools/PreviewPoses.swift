import AppKit
import ImageIO

/// Render the game's four standing frames at 8× scale for art review.
@main struct PreviewPoses {
    static func main() throws {
        let path = URL(fileURLWithPath:"Design/Art/Breathing.gif")
        let output = CGImageDestinationCreateWithURL(path as CFURL,"com.compuserve.gif" as CFString,4,nil)!
        CGImageDestinationSetProperties(output,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        for i in 0..<4 {
            let sheet = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:864,pixelsHigh:352,bitsPerSample:8,
                samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
            let graphics = NSGraphicsContext(bitmapImageRep:sheet)!
            let cg = graphics.cgContext
            cg.interpolationQuality = .none
            cg.scaleBy(x:8,y:8)
            cg.setFillColor(CGColor(srgbRed:0.83,green:0.95,blue:0.90,alpha:1))
            cg.fill(CGRect(x:0,y:0,width:108,height:44))
            for (index,heading) in [SpriteFacing.down,.right,.up].enumerated() {
                let x = 18+index*36
                cg.setFillColor(CGColor(srgbRed:0.67,green:0.87,blue:0.81,alpha:1))
                cg.fill(CGRect(x:x-7,y:5,width:14,height:2))
                let pose = SpritePose(facing:heading,action:.stand,frame:SpritePose.breathingFrame(at:Double(i)*0.8))
                cg.draw(Appearance().image(pose:pose)!,in:CGRect(x:x-20,y:2,width:40,height:40))
            }
            CGImageDestinationAddImage(output,sheet.cgImage!,[
                kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.8]
            ] as CFDictionary)
        }
        precondition(CGImageDestinationFinalize(output))
        try contacts()
    }

    static func contacts() throws {
        let size = 288
        let out = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size*4,pixelsHigh:size*2,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let context = NSGraphicsContext(bitmapImageRep:out)!
        let c = context.cgContext
        c.interpolationQuality = .none
        c.setFillColor(NSColor(srgbRed:0.73,green:0.93,blue:0.79,alpha:1).cgColor)
        c.fill(CGRect(x:0,y:0,width:size*4,height:size*2))
        c.scaleBy(x:4,y:4)
        for (index,name) in ["bed","couch","beanbag","rock"].enumerated() {
            let item = NSBitmapImageRep(data:try Data(contentsOf:URL(fileURLWithPath:"Art/prop-"+name+".png")))!.cgImage!
            for turned in [false,true] {
                let isBed = index == 0 || index == 3
                let action: SpriteAction = isBed ? .sleep : .sit
                let heading: SpriteFacing = isBed == turned ? .left : .right
                let lift = index == 0 ? 12 : index == 3 ? 16 : 20
                c.saveGState()
                c.translateBy(x:CGFloat(36+72*index),y:turned ? 22:94)
                func prop() {
                    c.saveGState()
                    c.scaleBy(x:turned ? -1:1,y:1)
                    c.draw(item,in:CGRect(x:-32,y:-18,width:64,height:64))
                    c.restoreGState()
                }
                prop()
                let person = Appearance().image(pose:SpritePose(facing:heading,action:action,frame:3))!
                c.draw(person,in:CGRect(x:-20,y:lift-20,width:40,height:40))
                if index == 0 {
                    for x in -20..<20 {
                        let y = 12 - Int(floor(Double(x)/2))
                        c.addRect(CGRect(x:turned ? -1-x : x,y:-14,width:1,height:y+14))
                    }
                    c.clip()
                    prop()
                }
                c.restoreGState()
            }
        }
        try out.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Design/Art/Contacts.png"))
    }
}
