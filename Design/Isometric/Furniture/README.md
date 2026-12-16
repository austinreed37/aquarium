# Open-front furniture

[Previous layered Pixelmator Pro sheet](Lineup.pxd)

[Open Lineup.svg in Pixelmator Pro](Lineup.svg) to edit the eight named sprite groups. Each flat color contains its square pixel runs. Individual SVG files have a 64 × 64 viewBox at 8× display scale. The lineup PNG is a 6× preview.

![A shelf, desk, bed, couch, carpet, ladder, mirror and beanbag](Lineup.png)

[Edit the nine coastal pieces](Coastal.svg) or regenerate the sheet and individual cells with `ruby Tools/coastal.rb`.

![Scallop chair, coffee table, TV, stool, nightstand, reading nook, rug, tub and hamper](Coastal.png)

The ground anchor on each native 64 × 64 sprite is (32, 46). Each piece faces down-left into the room. Mirror the completed sprite horizontally to face down-right. Width runs down-right along the back wall and depth runs down-left. Both advance one vertical pixel for every two horizontal pixels.

| Piece | Floor width | Floor depth | Detail |
| --- | ---: | ---: | --- |
| Bookshelf | 40 | 12 | Two shelves of books and a pair of drawers |
| Desk | 36 | 20 | Open sketchbook, sprout and coral pencil |
| Bed | 24 | 36 | Sea-glass quilt and scalloped headboard |
| Couch | 40 | 20 | Mint seat and coral and yellow pillows |
| Carpet | 36 | 24 | Cream flower on a coral rug |
| Ladder | 24 | 8 | Cream rivets and sea-glass end caps |
| Mirror | 24 | 8 | Arched oak frame with a golden flower |
| Beanbag | 24 | 24 | Tufted peach seat with cream stitching |
| Scallop Armchair | 26 | 20 | Coral velvet and a single pearl button |
| Tidepool Coffee Table | 36 | 20 | Two clear spots above the starfish shelf |
| Fishbowl TV | 26 | 14 | Kelp antennas and a glowing round screen |
| Buoy Footstool | 14 | 14 | Rope trim and a tuft at (32, 38) |
| Seahorse Nightstand | 18 | 16 | Round drawer with a pearl knob |
| Jellyfish Reading Nook | 24 | 22 | Mint canopy over a cream sling |
| Sand Dollar Rug | 19 | 19 | Five petals and a scalloped edge |
| Crabfoot Tub | 32 | 18 | Mint bath with a coral towel |
| Sailboat Hamper | 22 | 14 | Woven hull and a sock on the mast |

The couch, beanbag, armchair, nook, tub and bed share a contact point at (32, 34), twelve source pixels above the ground. Pip’s hips rest there on the seats. On the bed, the pillow is at the upper right before a turn. Mirror the resting pose with the bed. The ladder is a decoration.

The source drawings in [Tools/furniture.rb](../../../Tools/furniture.rb) produce the SVGs, lineup preview and native Art/prop-*.png files for these eight pieces. Rebuild with `ruby Tools/furniture.rb` from the project root. Regeneration replaces all generated files, so keep any manual edits in a separate master and export the full canvas at 64 × 64 with transparency.
