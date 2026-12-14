# Reef details

[Open the layered SVG in Pixelmator Pro](Reef.svg) · [View the eightfold preview](Reef.png)

Each of these 16 silhouettes was drawn individually on a 32 × 32 pixel grid. The runtime file [Art/Reef.png](../../../Art/Reef.png) is a transparent 128 × 128 sRGB sheet with four columns and four rows. Crop cells before drawing and use nearest-neighbor sampling at the room’s pixel spacing. Twelve source pixels span one world grid unit.

Coordinates start at the upper left, counting from zero. The two hanging patches attach at (16, 2). All other cells rest at (16, 29). The table gives the actual painted width and height of each sprite.

| Row | Column 0 | Column 1 | Column 2 | Column 3 |
| --- | --- | --- | --- | --- |
| 0 | Chip 5 × 3 | Pebbles 9 × 5 | Moss rock 15 × 9 | Basalt cluster 21 × 15 |
| 1 | Fire coral 10 × 10 | Rose coral 15 × 15 | Lace fan 22 × 22 | Sun sponges 25 × 28 |
| 2 | Hanging velvet 13 × 10 | Hanging pearls 19 × 20 | Moss tuft 19 × 15 | Ribbon algae 26 × 28 |
| 3 | Moon shell 12 × 10 | Anemone 17 × 14 | Eelgrass 16 × 17 | Sun star 17 × 12 |

In the SVG, each object has a named group with one path per ink. Edit at 8-pixel increments and export the complete canvas at 128 × 128 with transparent margins. Keep hand revisions separately. Running `ruby Tools/reef.rb` from the project root rebuilds the sheet, preview and SVG from the [original pixel rows](../../../Tools/reef.rb), overwriting those exports.
