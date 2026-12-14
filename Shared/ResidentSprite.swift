import SwiftUI
import WidgetKit

enum SpriteCache {
    private static let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 64
        return cache
    }()

    static func image(_ look: Appearance, closedEyes: Bool = false) -> UIImage {
        let key = (look.description + (closedEyes ? "-sleep" : "")) as NSString
        if let image = images.object(forKey:key) { return image }
        guard let cg = look.image(closedEyes:closedEyes) else { return UIImage() }
        let image = UIImage(cgImage:cg)
        images.setObject(image, forKey:key)
        return image
    }
}

struct ResidentSprite: View {
    let resident: Resident
    let phase: Double
    let facingLeft: Bool
    let sleeping: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let closed = sleeping || (!reduceMotion && phase.truncatingRemainder(dividingBy:4.4) > 4.23)
        Image(uiImage:SpriteCache.image(resident.look,closedEyes:closed))
            .renderingMode(.original).resizable().interpolation(.none)
            .widgetAccentedRenderingMode(.fullColor)
            .aspectRatio(1,contentMode:.fit)
            .scaleEffect(x: facingLeft ? -1 : 1, y:1)
            .rotationEffect(.degrees(reduceMotion ? 0 : (sleeping ? 10 : sin(phase*2.1)*3.5)))
            .accessibilityLabel(resident.name)
            .accessibilityValue(resident.look.description)
    }
}
