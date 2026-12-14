# Open-front furniture

[Edit the layered Pixelmator Pro sheet](Lineup.pxd)

[Open Lineup.svg in Pixelmator Pro](Lineup.svg) to edit the eight named sprite groups. Each flat color contains its square pixel runs. Individual SVG files have a 64 × 64 viewBox at 8× display scale. The lineup PNG is a 6× preview.

![A shelf, desk, bed, couch, carpet, ladder, mirror and beanbag](Lineup.png)

The ground anchor on each native 64 × 64 sprite is (32, 46). Each piece faces down-left into the room. Mirror the completed sprite horizontally to face down-right. Width runs down-right along the back wall and depth runs down-left. Both advance one vertical pixel for every two horizontal pixels.

| Piece | Floor width | Floor depth | Detail |
| --- | ---: | ---: | --- |
| Bookshelf | 40 | 12 | Three shelves with gilt spines |
| Desk | 36 | 20 | Open notebook, kelp pot and pen cup |
| Bed | 24 | 36 | Starfish appliqué on a striped tide quilt |
| Couch | 40 | 20 | Buttoned teal back, apricot and coral cushions |
| Carpet | 36 | 24 | Woven starfish medallion |
| Ladder | 24 | 8 | Brass rivets and blue caps |
| Mirror | 24 | 8 | Glass highlights and maple frame |
| Beanbag | 24 | 24 | Tufted seat with corded edging |

The source drawings in [Tools/furniture.rb](../../../Tools/furniture.rb) produce the SVGs, lineup preview and native Art/prop-*.png files for these eight pieces. Rebuild with `ruby Tools/furniture.rb` from the project root. Regeneration replaces all generated files, so keep any manual edits in a separate master and export the full canvas at 64 × 64 with transparency.
