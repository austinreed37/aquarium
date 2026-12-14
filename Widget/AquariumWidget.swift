import SwiftUI
import WidgetKit
import AppIntents

enum CameraChoice: String, AppEnum {
    case first, second
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Camera"
    static var caseDisplayRepresentations: [CameraChoice:DisplayRepresentation] = [
        .first: "Camera 1", .second: "Camera 2"
    ]
}

struct AquariumIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Aquarium camera"
    @Parameter(title:"Camera", default:.first) var camera: CameraChoice
}

private struct AquariumEntry: TimelineEntry {
    let date: Date
    let tank: Tank
    let index: Int
}

private struct AquariumProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> AquariumEntry {
        AquariumEntry(date:.now,tank:Tank.read(),index:0)
    }
    func snapshot(for configuration: AquariumIntent, in context: Context) async -> AquariumEntry {
        AquariumEntry(date:.now,tank:Tank.read(),index:configuration.camera == .first ? 0:1)
    }
    func timeline(for configuration: AquariumIntent, in context: Context) async -> Timeline<AquariumEntry> {
        let entry=await snapshot(for:configuration,in:context)
        var entries=[entry]
        if let event = entry.tank.moment, entry.tank.cameras[entry.index].highlights,
           event.started <= entry.date, event.until > entry.date {
            // The timer counts down locally. Use an entry for the change back
            // to the saved framing, with enough spacing for WidgetKit.
            let end = max(event.until,entry.date.addingTimeInterval(5*60))
            entries.append(AquariumEntry(date:end,tank:entry.tank,index:entry.index))
        }
        // App saves and the refresh button are the primary update triggers.
        // Recover from a missed reload without requesting new data every minute.
        return Timeline(entries:entries,policy:.after(entry.date.addingTimeInterval(3600)))
    }
}

private struct AquariumEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AquariumEntry
    var body: some View {
        let scene = WidgetScene(tank:entry.tank,compact:family == .systemSmall,large:family == .systemLarge,standalone:false,index:entry.index,date:entry.date)
        scene.containerBackground(for:.widget) { scene.backdrop }
            .overlay(alignment:.topTrailing) {
                Button(intent:RefreshAquariumIntent()) { RefreshGlyph() }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Refresh aquarium")
                    .accessibilityHint("Reads the latest saved view")
            }
            .widgetURL(URL(string:"aquarium://tank"))
    }
}

@main
struct AquariumWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind:"AquariumWidget",intent:AquariumIntent.self,provider:AquariumProvider()) { entry in
            AquariumEntryView(entry:entry)
        }
        .configurationDisplayName("Aquarium")
        .description("Choose a saved camera. Tap the arrow to refresh or the aquarium to visit your resident.")
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
        .contentMarginsDisabled()
    }
}
