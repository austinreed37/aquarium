# Finn’s wardrobe

[Compare Pearl, Poppy and Finn](PipPrototypes.png) · [Check breathing](Breathing.gif) · [Inspect all poses](Poses.png) · [Check furniture contacts](Contacts.png)

**Finn** is the production template. The mint hood, two little dots on the crest, cheek fins and tail come from study C. The white face runs into the body. The hand and foot poses use soft teal outlines. **Pearl** and **Poppy** remain design references for a future wardrobe expansion. Their original pixel rows and blink and wave studies live in [Tools/PipStudies.swift](../../Tools/PipStudies.swift).

The default appearance is Finfolk, Porcelain, Teal Finn Hood and Teal Tide Suit. Choosing Human removes the cheek fins and tail. The hood keeps the original crest identifier, so older saves can still decode their style and dyes. A resident keeps its name independently of its look.

## Editing the artwork

Each editable SVG in [Layers](Layers) contains three 40 × 40 views in a 120 × 40 strip. From left to right they face forward, right and away. The renderer mirrors the finished right-facing frame for left. Preserve the canvas and indexed pixel runs. The body, fins, three head styles and three outfits share one set of joint positions. Skin, hair and cloth colors each have their own four indexed shades. Eyes, blush, outlines and highlights stay independent of custom dyes.

Use integer coordinates from the top left of each 40 × 40 cell. At rest, Finn occupies columns 10–29 and rows 4–35. Keep the feet on row 35. See the [animation plan](../Animations.md) before adding a new pose or piece of furniture.

## Rebuilding and checking

From the project root, run `ruby Tools/characters.rb` to regenerate the strips from indexed rows. This overwrites edits to the SVGs. For edits made directly in the strips, start with the compiler below.

```sh
ruby Tools/compile_wardrobe.rb
swiftc -O Shared/Appearance.swift Shared/WardrobePixels.swift Tests/AppearanceChecks.swift -o /tmp/AppearanceChecks
/tmp/AppearanceChecks --export
swiftc Shared/Appearance.swift Shared/WardrobePixels.swift Tools/PreviewPoses.swift -o /tmp/PreviewPoses
/tmp/PreviewPoses
swift Tools/SpriteScale.swift Design/Isometric/Scale.png
```

The appearance check compares the default against the approved pixels in PipPrototypes.png and covers all four directions, eight actions and the wardrobe combinations. Keep that reference stable. To reproduce the comparison sheet from the original three designs, run `swift Tools/PipStudies.swift`.

Lineup.pxd, Lineup.png, Pieces.svg and Lineup.svg archive the earlier wardrobe studies and inventory ideas. The current runtime reads Shared/WardrobePixels.swift.
