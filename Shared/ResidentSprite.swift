import SwiftUI
import WidgetKit

enum SpriteCache {
    private static let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 64
        return cache
    }()

    static func image(_ look: Appearance, closedEyes: Bool = false, pose: SpritePose = .init()) -> UIImage {
        let key = "\(look.description)-\(pose.facing)-\(pose.action)-\(pose.frame)-\(closedEyes)" as NSString
        if let image = images.object(forKey:key) { return image }
        guard let cg = look.image(closedEyes:closedEyes,pose:pose) else { return UIImage() }
        let image = UIImage(cgImage:cg)
        images.setObject(image,forKey:key)
        return image
    }
}

struct ResidentSprite: View {
    let resident: Resident
    let phase: Double
    let pose: SpritePose
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let blink = !reduceMotion && phase.truncatingRemainder(dividingBy:4.4) > 4.23
        Image(uiImage:SpriteCache.image(resident.look,closedEyes:blink,pose:reduceMotion ? pose.still : pose))
            .renderingMode(.original).resizable().interpolation(.none)
            .widgetAccentedRenderingMode(.fullColor)
            .aspectRatio(1,contentMode:.fit)
            .accessibilityLabel(resident.name)
            .accessibilityValue(resident.look.description)
    }
}
