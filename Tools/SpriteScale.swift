// From the project root: swift Tools/SpriteScale.swift [comparison.png]
import AppKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

struct Sprite {
    let name: String
    let image: CGImage
    let width, height: Int
    var dimensions: String { "\(width) × \(height)" }

    init(_ file: String) throws {
        let pip = file == "Swimmer.png"
        name = pip ? "Pip" : String(file.dropFirst(5).dropLast(4)).capitalized
        let side = pip ? 40 : 64
        let data = try Data(contentsOf: URL(fileURLWithPath: "Art/" + file))
        guard let bitmap = NSBitmapImageRep(data: data), let image = bitmap.cgImage,
              image.width == side, image.height == side else {
            fail("\(file) needs a \(side) × \(side) canvas.")
        }
        self.image = image
        var bounds = CGRect.null
        for y in 0..<side {
            for x in 0..<side where bitmap.colorAt(x: x, y: y)!.alphaComponent > 0 {
                bounds = bounds.union(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        guard !bounds.isNull else { fail("\(file) has no visible pixels.") }
        width = Int(bounds.width)
        height = Int(bounds.height)
        print("\(name)\t\(dimensions)")
    }
}

func sheet(_ sprites: [Sprite], to path: String) throws {
    let columns = 6, stride = 210, row = 255, zoom = 3
    let w = 48 + columns * stride, h = 84 + row * ((sprites.count + columns - 1) / columns)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    let cg = context.cgContext
    cg.interpolationQuality = .none

    func label(_ text: String, _ x: Int, _ y: Int, _ size: CGFloat, centered: Bool = true) {
        let string = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: size > 14 ? .semibold : .regular),
            .foregroundColor: NSColor(srgbRed: 0.08, green: 0.24, blue: 0.29, alpha: 1)
        ])
        let offset = centered ? (string.size().width / 2).rounded() : 0
        string.draw(at: CGPoint(x: CGFloat(x) - offset, y: CGFloat(y)))
    }
    cg.setFillColor(CGColor(gray: 0.99, alpha: 1))
    cg.fill(CGRect(x: 0, y: 0, width: w, height: h))
    label("Aquarium sprite scale", 24, h - 43, 25, centered: false)
    label("3× view    /    Visible width × height in source pixels    /    Lines mark the floor anchors", 24, h - 66, 14, centered: false)
    for (i, sprite) in sprites.enumerated() {
        let x = 24 + stride * (i % columns) + stride / 2
        let floor = h - 84 - row * (i / columns) - 46 * zoom
        cg.setFillColor(CGColor(srgbRed: 0.66, green: 0.82, blue: 0.81, alpha: 1))
        cg.fill(CGRect(x: x - stride / 2, y: floor, width: stride, height: 1))
        let side = sprite.image.width * zoom
        // AppKit draws from the bottom. Align Pip's feet and each prop's (32, 46) base.
        let bottom = sprite.image.height == 40 ? 4 : 18
        cg.draw(sprite.image, in: CGRect(x: x - side / 2, y: floor - bottom * zoom, width: side, height: side))
        label(sprite.name, x, floor - 78, 17)
        label(sprite.dimensions, x, floor - 98, 14)
    }
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let files = try FileManager.default.contentsOfDirectory(atPath: "Art")
    .filter { $0.hasPrefix("prop-") && $0.hasSuffix(".png") }.sorted()
let pip = try Sprite("Swimmer.png")
let props = try files.map(Sprite.init)
if let output = CommandLine.arguments.dropFirst().first {
    try sheet([pip] + props.sorted { $0.width * $0.height < $1.width * $1.height }, to: output)
}
guard let duck = props.first(where: { $0.name == "Duck" }),
      duck.width <= pip.width, duck.height * 2 <= pip.height else {
    fail("The rubber duck must fit within Pip’s visible width and half of Pip’s height.")
}
