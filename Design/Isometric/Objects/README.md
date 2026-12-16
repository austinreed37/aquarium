# Isometric aquarium objects

[Compare these objects with Pip and furniture at the same scale](../Scale.png) · [See them in a furnished room](../../../Previews/SpriteScale.png)

[Editable SVG sheet](Objects.svg) · [Transparent preview](Objects.png) · [Light background](study.png)

![Nine aquarium objects at five times native size](study.png)

Use Objects.svg for the current sizes. The [original Pixelmator sheet](Objects.pxd) preserves the earlier, larger versions. After exporting, run `swift Tools/SpriteScale.swift Design/Isometric/Scale.png` from the project root. Check each silhouette next to Pip and a similar prop. Keep the duck within Pip’s width and half of Pip’s height.

The nine individual SVGs contain whole-pixel paths grouped by ink. Open them at 64 × 64 or an integer multiple in Pixelmator Pro. Keep the transparent margins intact. The floor anchor is (32, 46) on every canvas. The back edge slopes one pixel down for every two to the right. Mirror the full canvas to place objects along the left wall.

| File | Floor footprint in horizontal pixels along each axis | Feature position in the 64 × 64 canvas |
| --- | --- | --- |
| duck | 6 × 8 | Body (32, 44), tail bubbles (38, 42) |
| lamp | 8 × 8 | Light (32, 34) |
| plant | 8 × 8 | Pot lip (38, 38) |
| camera | 14 × 12 | Lens (26, 36), flash (32, 34) |
| bubbler | 20 × 10 | Pipes (24, 34), (32, 30), (40, 38) |
| oyster | 13 × 13 | Pearl (32, 40) |
| seaweed | 25 × 20 | Paddle kelp roots (32, 46) |
| fountain | 21 × 21 | Spout (32, 23) |
| rock | 31 × 23 | Starfish (22, 42) and resting spot (32, 30) |

The rock’s flat top is 16 source pixels above its anchor. The small toys fit within the same transparent margins as before, so the lamp glow, bubbles, camera flash and pearl keep their attachment points when the art is mirrored.

The drawing commands and palette live in [Tools/objects.rb](../../../Tools/objects.rb). Run `ruby Tools/objects.rb` from the project root to rebuild the SVGs, previews and nine runtime PNGs under Art. It replaces any manual changes to those exports. Keep separate Pixelmator working documents for revisions.
