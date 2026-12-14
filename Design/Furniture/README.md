# Tidepool furniture

[Edit the lineup in Pixelmator Pro](Lineup.pxd) · [View the SVG](Lineup.svg)

![Writing desk, carpet, bookshelf, beanbag and couch](Lineup.png)

Each object has its own editable SVG and a transparent 32 × 32 PNG. I drew the sprites as whole-pixel color rows and exported each format from the same grid. All five share the aquarium palette and a one-pixel navy outline.

| Cell | Asset | Distinguishing detail | Ink bounds, inclusive |
| --- | --- | --- | --- |
| 0 | [Writing Desk](desk.svg) | Open journal and a turquoise quill | x 2–28, y 4–30 |
| 1 | [Carpet](carpet.svg) | A gold starfish on a blue field | x 1–30, y 15–30 |
| 2 | [Bookshelf](bookshelf.svg) | Coral shell between books and teal drawers | x 4–27, y 3–30 |
| 3 | [Beanbag](beanbag.svg) | Lavender folds and star pillow | x 3–27, y 9–30 |
| 4 | [Couch](couch.svg) | Teal cushions with coral and gold pillows | x 1–30, y 9–30 |

## Placement and editing

Anchor each sprite at (16, 30) from the top-left corner, counting from zero. Keep the transparent outer pixels and use nearest-neighbor display. The carpet is drawn flat and should sit below swimmers and other furniture.

The Pixelmator Pro source measures 1600 × 320. Each named object occupies one 320 × 320 cell. Keep edits snapped to ten-pixel steps at that size. For game assets, export the entire corresponding cell at 32 × 32. The separate SVG files also open at native size.
