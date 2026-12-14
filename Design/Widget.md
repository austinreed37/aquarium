# Aquarium Home Screen windows

## Camera behavior

Hold an Aquarium widget and choose **Edit Widget** to select Camera 1 or Camera 2. The app lets each camera frame a room through the glass or fit the entire connected aquarium. The camera’s saved view works at all three sizes. You can place multiple windows on the Home Screen.

- **Small** favors a close view of the resident. The square frame keeps the resident prominent.
- **Medium** uses a wider scene with larger sprites relative to its height. It suits a row of furniture and a resident together.
- **Large** leaves more room around the resident. Whole tank is a good starting point for larger layouts.

Through glass uses a saved room when pinned. A resident visiting another room disappears from a pinned window. An unpinned window tracks the resident’s last saved room. If a pinned room disappears, framing falls back to following the resident. Whole tank fits all sections regardless of the app’s current pan and zoom.

## Alignment

The camera editor and the WidgetKit extension draw the same `WidgetScene`. The in-app view previews the usual framing. In the actual widget, enabling **Show recent moments** permits a temporary close-up. A pinned camera ignores moments in other rooms.

`WindowLens` rotates each world point and the saved camera focus by the same angle. It maps the difference to fractions of the visible window, then multiplies by the actual width and height. The focus always lands at the center. A prop’s feet anchor its position, and the resident is centered on the projected point. Square sprites preserve their aspect ratio. Whole tank uses the same floor plan and fitted isometric projection in both views. Different device aspect ratios and system corner radii can change edge clipping slightly.

The live app’s angled isometric tank and a head-on view through the glass use different projections. The app’s camera editor provides the framing preview. A future visitor detection system should evaluate the projected position against the selected room and normalized camera bounds at simulation time. Capture events independently of widget updates so visits between updates remain discoverable.

## Update policy

A Home Screen window shows the most recent saved state. iOS renders the widget separately and chooses update timing. Continuous swimming runs inside Aquarium. Apple describes these constraints in [Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets) and limits [widget update animations](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities) to two seconds.

1. The app saves a shared snapshot, then asks WidgetKit for a new timeline after changes to appearance, layout, framing, captured moments and the final position when backgrounded. Requests can be coalesced. The budget varies with usage. Apple gives about 40–70 daily reloads as a typical range for frequently viewed widgets. [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date/)
2. A moment lasts 15 minutes. A [system-rendered countdown](https://developer.apple.com/documentation/widgetkit/displaying-dynamic-dates) updates without asking for a new timeline every second. A future entry restores the saved framing. Entries are spaced at least five minutes apart, so a late reload can leave a close-up visible briefly at zero. The hourly fallback asks for a fresh snapshot if a change was missed. iOS can defer it.
3. Tap the refresh arrow on the Home Screen to reread the latest saved state. The [interactive widget button](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities) automatically reloads its widget after the action completes. It does not advance the simulation. Tap the rest of the scene to open Aquarium. The arrow in the editor shows where this control will sit.
4. Once friend visits exist, save each visit on the server and request a [WidgetKit push update](https://developer.apple.com/documentation/widgetkit/updating-widgets-with-widgetkit-push-notifications) for meaningful events. The provider will need to sync those events before rendering. This requires notification entitlements, a token registry and an APNs server. Delivery is opportunistic. These network features are outside the current local prototype.

## Device checks

Install the app and extension with the same App Group entitlement. Compare all three sizes to the matching editor preview at the same saved state. Try a high-contrast outfit and hairstyle, a pinned empty room, a raised decoration, and a whole-tank layout. Trigger a visit, check the countdown, then verify the normal framing returns. Check the refresh arrow and tap-to-open separately. Repeat outside Xcode to observe normal scheduling and the system’s tinted or clear Home Screen treatment.
