# Aquarium

Build a multi-level glass aquarium, arrange furniture and watch Pip choose what to visit. The current iPhone prototype runs locally with one customizable swimmer, 26 decorations and two saved cameras.

The default look uses [Finn](Design/Art/README.md), a little sea dragon with a mint hood, soft outlines and a bell. Pip is the resident’s starting name. Saved names, wardrobe choices and rooms stay intact. [See the breathing loop](Design/Art/Breathing.gif) · [Review every pose](Design/Art/Poses.png) · [Check the furniture](Design/Art/Contacts.png) · [Read the animation plan](Design/Animations.md)

Open [Aquarium.xcodeproj](Aquarium.xcodeproj) in Xcode 27, select the **Aquarium** scheme and run it on an iPhone Simulator with iOS 26 or later. The app needs no external packages.

Open **Friends & backups** next to the zoom controls to manage the [Supabase pilot](supabase/README.md). Debug builds include a sample room for offline visit testing. Steer with the left joystick, tap Jump or hold to swim upward, and tap furniture to use it. Pip can learn a favorite without changing the host’s home.

The [game concept](Concept.docx) and [architecture guide](Architecture.docx) describe earlier service proposals. The pilot uses Supabase and saved friend visits. Shared editing, theft, replay, traps, unlocks and a spendable pearl balance are future experiments. All room sizes and decorations are available now. See the [mission board and pearl rules](Design/Gameplay.md) for the proposed daily loop.

[View a furnished room](Previews/IsometricRoom.png) · [Browse the collection](Previews/IsometricCollection.png) · [Preview an expansion](Previews/RoomPlacement.png) · [See stacked rooms](Previews/StackedRooms.png) · [Earlier glass study](Previews/FrontGlass.png) · [See the whole-tank widget](Previews/IsometricWidget.png)

[Draw a floor](Previews/CustomFloors.png) · [See a walkway between levels](Previews/Walkway.png) · [See Pip step onto a rock](Previews/WalkCycle.png)

## Play and decorate

- Tap the resident portrait for the dressing room. Choose Human or Finfolk, edit the name, and try a hood or two hairstyles and three outfits. Each color row includes six preset shades and a custom picker. Tap **Finn** to try the original mint hood, cream face and teal Tide Suit together. This keeps the resident’s name. Use Undo to go back or Save to keep the look. Compare shows the saved look. Undo, Cancel and Save keep edits separate from learned habits.
- Drag with one finger to move the view in any direction. Pinch with two fingers or tap − and + to zoom between 70% and 300%. Tap the percentage to recenter and fit the entire tank.
- Tap the floor to send Pip walking. Tap another spot to change course, even during a walk. Tap Pip to say hello, seaweed to hide, the rock to nap or wake, and the fountain to chase bubbles. After several interactions, Pip offers a choice. Choices have a larger effect on future habits than taps.
- Even when clean, glass has a fine rim, tinted faces, beveled corners and reflections. The ceiling covers the exposed top of each room. Joined rooms stay open. Rear walls and floors darken with distance. Each exposed pane keeps its texture across its full width. Overlapping panes add their own tint wherever they meet on screen. The permanent shell supersedes the optional front glass and open top in the original design documents. The old visibility setting is ignored on load.
- Tap **Glass** at the top left to adjust **Glass opacity**. Select **Front**, **Back**, **Floors** or **Ceiling** and slide from 0% to 100% to preview the tint. The defaults are 15%, 55%, 34% and 12% respectively. **Reset** restores all four defaults. Tap the checkmark to save for the tank and both widget cameras, or × to cancel. Rims, algae and floor coverings remain visible even at 0%.
- Glass floors and raised decks have the same thin rim as the ceiling. You can see furniture and swimmers beneath them. A thick carpet blocks more of the view. The tank extends behind the floating controls when you zoom in.
- Tap the **paintbrush** beside the portrait or choose **Decorate → Brush**. Under **Floor**, pick Moss, Grass or Pebbles and a color. Each pass builds up the covering and fades the natural stones, shells and starfish. Use **Clean** to fade both or **Reef** to restore the original scenery. Placed objects stay put.
- With **Grass** selected, tap **Medium** to choose **Short**, **Medium**, **Tall** or **Grow over 24 hours**. Paint to apply the length. Growing grass starts short and reaches full height in a day, including time away. Other lengths stay fixed. Grass painted before this update uses Medium. Reduce Motion stops the blades swaying.
- Under **Front** or **Back**, choose **Plants** and tap a wall square to plant **Pearl vines**, **Moss ledges** or **Water clover**. Each sprout grows over 24 hours, including time away. Vines trail, moss forms cushions, and clover blooms. Plants wrap around corners and stay rooted when you scrub algae.
- Use **Growth** to choose a starting stage from 0% (sprout) to 100% (fully grown). Tap a marked root with the same species to see its current stage. Drag the slider to adjust the white-outlined plant live in one-hour steps. New plants use the displayed stage. Tap a species button to deselect the root. Plants continue growing from the chosen stage, including while away.
- Choose another species and tap a root to replace it, or use **Remove** to pull it up. Undo restores the previous plant and its age. The checkmark saves your changes. Removing a wall also removes its roots.
- For floor coverings and algae, the brush covers up to nine squares. The center gets 25 percentage points per pass, the four sides get half that and the corners get a quarter. Overlapping samples in a single pass use the strongest touch. Lift your finger or move the brush away and back to add another layer. The brush stops at openings and changes in floor height.
- Choose **Front**, **Back** or **Ceiling**. Each tap or pass of **Algae** adds 25 percentage points of coverage. Growth blends into adjacent glass. Four passes turn a clean square opaque. **Scrub** removes a layer with bubbles. Only plants you place appear on walls. Scrubbing algae leaves them in place. When panes overlap, scrub the nearer one clear and pass again to reach the glass behind it. Pinch to zoom, pan with two fingers, undo one stroke at a time and tap the checkmark to save.
- Growth advances hourly, including time away. Freshly scrubbed squares stay clear for at least six hours. Over several days algae can cover every exterior pane. Older saves keep painted and scrubbed walls and start with clean ceilings.
- While decorating or brushing, pinch or tap **−** and **+** to zoom. Pan with two fingers. Switching tools, colors, objects or surfaces keeps the same zoom and pan. Tap the percentage to center and fit the tank. Room previews still make space for the proposed addition.
- In **Decorate → Objects**, drag a piece or select it in the tray and tap the floor where it belongs. Its base snaps to the surface. Drag toward a wall to place it flush. Most items face inward automatically. **Turn** flips the selected piece.
- Pip and decorations appear behind nearer objects across the whole aquarium. To adjust an overlap, select the piece in the tray, open **Layer** and choose **Bring to Front** or **Send to Back**. The last piece moved to either end goes all the way to that end. The menu shows **Front** or **Back** until you choose **Automatic** or put the piece away. Tap the checkmark to save the order for the app and widget cameras. Cancel discards your changes.
- In **Decorate → Floors**, choose a level and use **Height** to position the grid in 5% steps. Drag between opposite corners to fill a rectangle, or tap one square. Draw adjoining patches to extend a floor across rooms. Select **Erase** and drag at the same height to open a hole. At 0%, you can fill openings over lower rooms. The outside base stays intact. Undo reverses a stroke. The checkmark saves the design and Cancel discards it.
- Choose **Decorate → Add** for the object collection. Tap a card to add that object to the selected decoration’s room. A checkmark means the object is already placed. Tap its card to select it again. Tap another room’s grid to move it. Each card represents one object. The box button puts a new object away for reuse. The three starter objects remain in the tank.
- Select a coffee table, nightstand, desk or bookshelf and tap **Contents** to arrange up to two small objects on top. Turn or move the furniture to bring them along. Allow enough space under the tank roof for the items on top. Removing an upper room returns any items that no longer fit to the collection. The nightstand, desk and bookshelf also hold items in drawers. Return stored items to the collection before putting the furniture away. The local theft eligibility check requires an empty drawer. Multiplayer theft is still a proposal.
- Face a chair toward the TV, set the stool in front, then tap the TV. Pip notices the arrangement automatically. Try the bath with a duck nearby, a lamp and bookshelf beside the reading nook, or a nightstand beside the shell bed. Pip occasionally visits objects independently and remembers favorite activities across launches.
- After saving, tap the duck to lead a parade, the lamp to change its glow, or the mirror to see the previous look. When idle, Pip walks to random nearby spots and favors familiar objects. Tap an object to start its activity. Memories and glints last for this session. The camera print, oyster pearl and outfit tricks are visual effects. See [the interaction catalog](Design/Abilities/README.md) for planned extensions.
- The checkmark saves the layout. Cancel discards edits. Older single-row layouts migrate in left-to-right order and retain Pip’s habits.

## Expand your aquarium

Choose **Decorate → Expand**, tap an existing room’s grid, then tap **+** on a free edge. The preview starts at the parent room’s size when space permits. Drag the preview along that edge or use Slide. Change Size to choose a square from 3 × 3 through 12 × 12. The home room is 8 × 8. The preview snaps to valid positions with at least two shared grid units. The editor excludes overlaps and skips blocked offsets. Tap **Add** to continue building from that square, or tap the checkmark to finish. The × in the preview controls drops just that preview.

Choose **Above** or **Below** to add a centered square on the next level. The editor shows valid sizes only. The main tank is on level 0. Older rooms start there too. Rooms stack flush. Their entire overlap opens into one body of water, just like the shared edge of side-by-side rooms. Matching squares form [one tall tank](Previews/TallTank.png). Different sizes leave an exposed ledge or [overhang](Previews/StackedOverhang.png). The front panes remain visible over stacked rooms.

In Expand, tap a dashed outline to select a level. The guides disappear after editing. When a surface is removed, supported objects settle on the next floor below. Older saves keep their existing object heights until the pieces are moved. Ladders, stairs and railings for travel between floors are planned for a future update.

Chain smaller squares to make a corridor, turn corners or build a loop. Every square accepts furniture. The editor warns when a piece extends beyond a narrow floor. Adjacent rooms share one continuous floor with no connecting piece. Older builds used separate tunnels and alcoves. Loading a save keeps its room IDs, decorations and cameras. Interior sections occupy full cells to preserve all their connections. Narrow end sections stay smaller.

The curved arrow undoes the last room or floor edit. Moving or changing an object clears that history. The trash button removes the selected section if every remaining section can still reach the main tank. Its decorations return to the main tank. Switch to Objects and tap another room’s floor to move the selected decoration. The checkmark commits all edits together.

Pip walks across joined floors, steps onto low objects such as the rock, and finds a way around holes and tall furniture. A surface up to 16 art pixels high is a step. If a bookshelf blocks the only path or the next floor is separate, Pip swims to a landing before continuing on foot. Tap an object to approach and reach for it. Pip can also climb into bed, curl up on the rock or sit on a couch or beanbag. The [whole-tank widget](Previews/StackedWidget.png) fits the full layout and the through-glass camera can follow Pip’s last saved room or stay pinned to a room.

Shared/Habitat.swift defines room geometry, shared edges and swim routes. App/ExpansionTools.swift presents the editor. Each level rises by one wall height. Shared/HabitatView.swift draws only the floor and roof areas exposed to the outside. Each exterior wall uses the same gradient and ripple texture, including recessed walls in stair-step layouts. A physical opening removes glass. A projected overlap blends the panes. The front glass follows the outside edges and courtyard openings. The app, expansion preview, whole-tank widget and swim routes share one projection. Each rotated object reserves the grid columns it touches up to its actual height. Pip checks clearance for the whole body, including the approach and exit on both sides of a vertical opening. A blocked midpoint triggers a search for a clear tile. While crossing an open shaft, Pip stays visible through its near lip. Other platforms and furniture retain their normal depth. A sealed floor still connects the room layout. Travel requires another opening.

## Home Screen

Open the camera editor at the top right. Each camera can show an angled view through the glass or the whole isometric tank. Zooming in the app leaves the widget framing unchanged. Try the small, medium and large previews before saving. The Window picker appears for through-glass cameras when there is more than one room. Recent moments can temporarily frame a visit you requested when Pip reaches a decoration. The timeline requests a return to the saved framing after about 15 minutes. iOS schedules refreshes, so a brief moment may be missed.

Hold the Home Screen, choose Edit → Add Widget and search for Aquarium. Hold a placed widget and choose Edit Widget to select Camera 1 or Camera 2. Add two widgets for both views. Tap the refresh arrow to reread the latest saved snapshot or the rest of the widget to open Aquarium. Widgets show still frames. The app plays the full movement and breathing cycles. See [WidgetKit behavior and device checks](Design/Widget.md).

For a physical device, select a signing team on both targets and register a unique shared App Group. Match the identifier in Config/Aquarium.entitlements and Shared/Tank.swift. Change both bundle IDs if required.

## Working with Codex

Every Aquarium chat starts with `ruby Tools/team.rb status`. Double-click [Open Team Board.command](Design/Agents/Open%20Team%20Board.command) to see assignments, blocked work, Git checkouts, recent handoffs and [project memory](Design/Agents/Memory.md). The [team board guide](Design/Agents/README.md#shared-memory-and-team-board) explains which updates are shared.

Open this folder in Codex and describe all your ideas in one message. For example, “Make straight hallways quick to place, let me bend the last room, and give the duck a bubble trail.” The [coordinator](AGENTS.md) groups related changes, assigns one writer per file and checks the combined result. See [how the hallway example works](Design/Agents/README.md) for conflict resolution and a runnable plan.

Parallel builds use [isolated worktrees and local checkpoints](Design/Agents/README.md#worktrees-and-checkpoints). The main checkout stays available for integration. Ask the coordinator to recover a file by feature and approximate time.

## Project map

- App/DressingRoom.swift edits a draft. Shared/Appearance.swift and Shared/ResidentSprite.swift compose the same 40 × 40 sprite in the editor, aquarium and widget. Art/Swimmer.png is the reference for Finn’s resting pose. After editing Design/Art/Layers, run `ruby Tools/compile_wardrobe.rb` to rebuild Shared/WardrobePixels.swift.
- [Design/Isometric](Design/Isometric) contains the editable SVGs, Pixelmator originals and [sprite scale lineup](Design/Isometric/Scale.png). Both bundles include all 26 transparent 64 × 64 Art/prop-*.png sprites. Each one anchors at (32, 46). Shared/Tank.swift records footprint width and depth in horizontal pixels along the 2:1 diagonals. App/PropActions.swift adds visual reactions.
- Shared/OceanBackdrop.swift draws the floor grid, pixel props and swaying grass. Shared/Atmosphere.swift draws individual pebbles, moss, player-planted wall greenery and algae that players can scrub away. Room coordinates, level and a saved seed keep the scenery stable in the app and widget. Older layouts use a fixed seed.
- Floor taps leave half a tile of space at closed walls. Open joins remain passable. The tank silhouette clips Pip at the outside edges. The top rim crosses in front of the contents. Vertical corners share the depth order of Pip and the grass. Lower rims only cover sprites behind them. Pip’s name stays in the wardrobe and off the tank view. App/PropActions.swift draws the pixel heart, sleep letters and visit effects.
- Shared/Tank.swift stores the world coordinates, projection and versioned local save. Shared/Habitat.swift finds walking routes on exposed floor tiles. App/TankMotion.swift uses the same route planner for taps, visits and random idle trips. It advances steps and swimming strokes with distance traveled. Idle walks and tapped walks use the same travel speed, poses and four-second pause. Only a tap shows a target ring and saves the landing. Between routes, the head and shoulders lift by one pixel while the feet stay planted.
- Shared/WidgetScene.swift renders the preview and widget using the same scene data. Widget/AquariumWidget.swift provides the WidgetKit timeline and camera selection.

## Edit the art

The [reef sheet](Design/Isometric/Reef/Reef.svg) has 16 cells. See the [atlas guide](Design/Isometric/Reef/README.md) for cell anchors and source drawings. Select a different cell to vary the silhouette. All isometric sprites use the same pixel spacing, twelve source pixels per horizontal grid step, even in smaller rooms.

Open the [furniture sheet](Design/Isometric/Furniture/Lineup.svg) or [current object sheet](Design/Isometric/Objects/Objects.svg) in Pixelmator Pro. The original Pixelmator documents predate Finn and the current props. Export the edited 64 × 64 cell with its transparent margins to the matching file in Art. The scripts `ruby Tools/furniture.rb`, `ruby Tools/coastal.rb`, `ruby Tools/objects.rb` and `ruby Tools/reef.rb` regenerate PNG and SVG exports from pixel drawing commands. They overwrite hand-edited exports. Keep the layered originals and back up changes first.

Run `swift Tools/SpriteScale.swift Design/Isometric/Scale.png` after an export. Compare the visible width and height with Pip and related props at the same zoom. Update the [object measurements](Design/Isometric/Objects/README.md), placement footprint, accessory bounds and effect positions together.

## Verify changes

Run the Aquarium scheme’s UI tests in Xcode. The tests use separate saves. Check a turn, an offset room attachment and a relaunch against the corresponding widget preview. To check projection, save migration and visits separately on macOS, run this from the project folder.

```sh
swift Tools/SpriteScale.swift
swiftc Shared/Appearance.swift Shared/WardrobePixels.swift Shared/Tank.swift Shared/Habitat.swift App/TankMotion.swift Tests/TankChecks.swift -o /tmp/AquariumChecks && /tmp/AquariumChecks
swiftc Shared/Appearance.swift Shared/WardrobePixels.swift Shared/Tank.swift Shared/Habitat.swift Tests/GeometryChecks.swift -o /tmp/GeometryChecks && /tmp/GeometryChecks
swiftc Shared/Appearance.swift Shared/WardrobePixels.swift Shared/Tank.swift Shared/Habitat.swift Shared/Atmosphere.swift App/TankMotion.swift Tests/AtmosphereChecks.swift -o /tmp/AtmosphereChecks && /tmp/AtmosphereChecks
swiftc -O Shared/Appearance.swift Shared/WardrobePixels.swift Tests/AppearanceChecks.swift -o /tmp/AppearanceChecks && /tmp/AppearanceChecks
swiftc Shared/{Appearance,WardrobePixels,Tank,Habitat}.swift App/TankMotion.swift Tests/VisitChecks.swift -o /tmp/VisitChecks && /tmp/VisitChecks
swiftc Shared/{Appearance,WardrobePixels,Tank,Habitat}.swift App/{TankMotion,AquariumStore}.swift Tests/HomeChecks.swift -o /tmp/HomeChecks && /tmp/HomeChecks
swiftc Shared/{Appearance,WardrobePixels,Tank,Habitat}.swift App/{TankMotion,AquariumStore,CloudSnapshots,SupabaseClient,CloudSync}.swift Tests/CloudChecks.swift -o /tmp/CloudChecks && /tmp/CloudChecks
(cd Design/Abilities && swift CheckAbilities.swift)
```
