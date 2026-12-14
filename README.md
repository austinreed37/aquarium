# Aquarium

Build a multi-level glass aquarium, arrange furniture and watch Pip choose what to visit. The current iPhone prototype runs locally with one customizable swimmer, 17 decorations and two saved cameras.

Open [Aquarium.xcodeproj](Aquarium.xcodeproj) in Xcode 27, select the **Aquarium** scheme and run it on an iPhone Simulator with iOS 26 or later. The app needs no external packages.

See the [game concept](Concept.docx) for the design decisions and the [architecture guide](Architecture.docx) for the implementation and proposed online service. Friend visits, theft, replay, traps, unlocks and a spendable pearl balance are future experiments. All room sizes and decorations are available now. See the [mission board and pearl rules](Design/Gameplay.md) for the proposed daily loop.

[View a furnished room](Previews/IsometricRoom.png) · [Browse the collection](Previews/IsometricCollection.png) · [Preview an expansion](Previews/RoomPlacement.png) · [See stacked rooms](Previews/StackedRooms.png) · [Show front glass](Previews/FrontGlass.png) · [See the whole-tank widget](Previews/IsometricWidget.png)

## Play and decorate

- Tap the resident portrait for the dressing room. Choose Human or Finfolk, edit the name, and try three hairstyles and three outfits. Each color row includes six preset shades and a custom picker. Compare shows the saved look. Undo, Cancel and Save keep edits separate from learned habits.
- Tap a room to call Pip or tap Pip to say hello. In a single room, hold and drag at 100% zoom or below to guide a swim. Tap seaweed to hide, the rock to nap or wake, and the fountain to chase bubbles. After several interactions, Pip offers a choice. Choices have a larger effect on future habits than taps.
- The tank opens in a 2:1 isometric cutaway. Tap the **cube** beside the portrait to show the front panes and glass roof. Tap again to see the interior with the front and top open. The app saves this choice for the whole aquarium and its whole-tank widget. Pinch or tap − and + to zoom between 70% and 300%. Drag to pan above 100%. Tap the percentage to fit the entire tank.
- Choose Decorate. In this mode, use two fingers to pan or zoom. Drag a decoration across the grid or select one in the tray and tap a point on the grid. Height lifts the object and its placement plane. Tap Floor to lower it to the current level’s grid. The grid can span open water. Drag toward the wall to snap the base flush with that edge. Most items face inward automatically. The round arrows turn the selected piece and remember its orientation. Objects can overlap. Use the tray to select a covered object.
- Choose **Decorate → Add** for the object collection. Tap a card to add that object to the selected decoration’s room. A checkmark means the object is already placed. Tap its card to select it again. Tap another room’s grid to move it. Each card represents one object. The box button puts a new object away for reuse. The three starter objects remain in the tank.
- After saving, tap the duck to lead a parade, the lamp to change its glow, or the mirror to see the previous look. Autonomous visits work too. Memories and glints last for this session. The camera print, oyster pearl and outfit tricks are visual effects. See [the interaction catalog](Design/Abilities/README.md) for planned extensions.
- The checkmark saves the layout. Cancel discards edits. Older single-row layouts migrate in left-to-right order and retain Pip’s habits.

## Expand your aquarium

Choose **Decorate → Expand**, tap an existing room’s grid, then tap **+** on a free edge. The preview starts at the parent room’s size when space permits. Drag the preview along that edge or use Slide. Change Size to choose a square from 3 × 3 through 12 × 12. The home room is 8 × 8. The preview snaps to valid positions with at least two shared grid units. The editor excludes overlaps and skips blocked offsets. Tap **Add** to continue building from that square, or tap the checkmark to finish. The × in the preview controls drops just that preview.

Choose **Above** or **Below** to add a centered square on the next level. The editor shows valid sizes only. The main tank is on level 0. Older rooms start there too. Rooms stack flush. Their entire overlap opens into one body of water, just like the shared edge of side-by-side rooms. Matching squares form [one tall tank](Previews/TallTank.png). Different sizes leave an exposed ledge or [overhang](Previews/StackedOverhang.png). Compare the [open interior](Previews/StackedCutaway.png) with the [glass enclosure](Previews/StackedRooms.png).

In Expand, tap a dashed outline to select a level. Each level keeps its placement grid and saved furniture. The guides disappear after editing. Adding a room underneath can leave furniture suspended in open water. The design goal is for players to define floors with landings, ladders, stairs and railings in a future update.

Chain smaller squares to make a corridor, turn corners or build a loop. Every square accepts furniture. The editor warns when a piece extends beyond a narrow floor. Adjacent rooms share one continuous floor with no connecting piece. Older builds used separate tunnels and alcoves. Loading a save keeps its room IDs, decorations and cameras. Interior sections occupy full cells to preserve all their connections. Narrow end sections stay smaller.

The curved arrow undoes the last expansion edit. The trash button removes the selected section if every remaining section can still reach the main tank. Its decorations return to the main tank. Switch to Objects and tap another room’s grid to move the selected decoration. The checkmark commits both types of edits together.

Pip swims between connected rooms. You can tap a room or its decorations to encourage a visit. The [whole-tank widget](Previews/StackedWidget.png) fits the full layout and the through-glass camera can follow Pip’s last saved room or stay pinned to a room.

Shared/Habitat.swift defines room geometry, shared edges and swim routes. App/ExpansionTools.swift presents the editor. Each level rises by one wall height. Shared/HabitatView.swift draws only the floor and roof areas exposed to the outside. The cutaway keeps only the farthest back wall along each line of sight in [stair-step layouts](Previews/GlassEdges.png). The [glass enclosure](Previews/GlassSteps.png) traces the outside edges and courtyard openings. The app, expansion preview, whole-tank widget and swim routes share one projection. Pip crosses levels at the midpoint of the overlapping area.

## Home Screen

Open the camera editor at the top right. Each camera can show an angled view through the glass or the whole isometric tank. Zooming in the app leaves the widget framing unchanged. Try the small, medium and large previews before saving. The Window picker appears for through-glass cameras when there is more than one room. Recent moments can temporarily frame a visit you requested when Pip reaches a decoration. The timeline requests a return to the saved framing after about 15 minutes. iOS schedules refreshes, so a brief moment may be missed.

Hold the Home Screen, choose Edit → Add Widget and search for Aquarium. Hold a placed widget and choose Edit Widget to select Camera 1 or Camera 2. Add two widgets for both views. Tap the refresh arrow to reread the latest saved snapshot or the rest of the widget to open Aquarium. Continuous swimming runs inside the app. See [WidgetKit behavior and device checks](Design/Widget.md).

For a physical device, select a signing team on both targets and register a unique shared App Group. Match the identifier in Config/Aquarium.entitlements and Shared/Tank.swift. Change both bundle IDs if required.

## Working with Codex

Open this folder in Codex and describe all your ideas in one message. For example, “Make straight hallways quick to place, let me bend the last room, and give the duck a bubble trail.” The [coordinator](AGENTS.md) groups related changes, assigns one writer per file and checks the combined result. See [how the hallway example works](Design/Agents/README.md) for conflict resolution and a runnable plan.

## Project map

- App/DressingRoom.swift edits a draft. Shared/Appearance.swift and Shared/ResidentSprite.swift compose the same 40 × 40 sprite in the editor, aquarium and widget. Art/Swimmer.png is the reference for the original look. After editing Design/Art/Layers, run `ruby Tools/compile_wardrobe.rb` to rebuild Shared/WardrobePixels.swift.
- [Design/Isometric](Design/Isometric) contains the editable SVGs, Pixelmator originals and [sprite scale lineup](Design/Isometric/Scale.png). Both bundles include all 17 transparent 64 × 64 Art/prop-*.png sprites. Each one anchors at (32, 46). Shared/Tank.swift records footprint width and depth in horizontal pixels along the 2:1 diagonals. App/PropActions.swift adds visual reactions.
- Shared/OceanBackdrop.swift draws the placement grid and loads pixel props. Shared/Atmosphere.swift places reef clusters, drifting plankton and bubbles. Room coordinates, level and a saved seed keep the scenery stable in the app and widget. Older layouts use a fixed seed. Reduce Motion freezes the drift.
- Shared/Tank.swift stores the world coordinates, projection and versioned local save. App/TankMotion.swift runs the simulation.
- Shared/WidgetScene.swift renders the preview and widget using the same scene data. Widget/AquariumWidget.swift provides the WidgetKit timeline and camera selection.

## Edit the art

The [reef sheet](Design/Isometric/Reef/Reef.pxd) has 16 layers. See the [atlas guide](Design/Isometric/Reef/README.md) for cell anchors and source drawings. Select a different cell to vary the silhouette. All isometric sprites use the same pixel spacing, twelve source pixels per horizontal grid step, even in smaller rooms.

Open the [furniture sheet](Design/Isometric/Furniture/Lineup.pxd) or [current object sheet](Design/Isometric/Objects/Objects.svg) in Pixelmator Pro. The original Objects.pxd predates the smaller accessories. Export the edited 64 × 64 cell with its transparent margins to the matching file in Art. The scripts `ruby Tools/furniture.rb` and `ruby Tools/objects.rb` regenerate PNG and SVG exports from pixel drawing commands. They overwrite hand-edited exports. Keep the layered originals and back up changes first.

Run `swift Tools/SpriteScale.swift Design/Isometric/Scale.png` after an export. Compare the visible width and height with Pip and related props at the same zoom. Update the [object measurements](Design/Isometric/Objects/README.md), placement footprint, accessory bounds and effect positions together.

## Verify changes

Run the Aquarium scheme’s UI tests in Xcode. The tests use separate saves. Check a turn, an offset room attachment and a relaunch against the corresponding widget preview. To check projection, save migration and visits separately on macOS, run this from the project folder.

```sh
swift Tools/SpriteScale.swift
swiftc Shared/Appearance.swift Shared/WardrobePixels.swift Shared/Tank.swift Shared/Habitat.swift App/TankMotion.swift Tests/TankChecks.swift -o /tmp/AquariumChecks && /tmp/AquariumChecks
swiftc Shared/Appearance.swift Shared/WardrobePixels.swift Shared/Tank.swift Shared/Habitat.swift Tests/GeometryChecks.swift -o /tmp/GeometryChecks && /tmp/GeometryChecks
swiftc Shared/Appearance.swift Shared/WardrobePixels.swift Shared/Tank.swift Shared/Habitat.swift Shared/Atmosphere.swift App/TankMotion.swift Tests/AtmosphereChecks.swift -o /tmp/AtmosphereChecks && /tmp/AtmosphereChecks
swiftc -O Shared/Appearance.swift Shared/WardrobePixels.swift Tests/AppearanceChecks.swift -o /tmp/AppearanceChecks && /tmp/AppearanceChecks
(cd Design/Abilities && swift CheckAbilities.swift)
```
