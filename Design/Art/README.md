# Aquarium · Wardrobe art

Open **Lineup.pxd** in Pixelmator Pro to edit the three characters and two objects side by side. I drew the new silhouettes and color clusters as explicit pixel rows, imported the resulting vector paths into Pixelmator Pro, then saved the document and exported the transparent preview. The 12 named layer groups preserve the original square pixels at 8×. No generative image tool was used.

![Pip, two new looks, the Shell Key and Bubble Satchel](Lineup.png)

| Cell | Character or item | Named groups in the lineup, back to front |
| --- | --- | --- |
| 0 | Pip, human | 0-body · 0-tide · 0-crest |
| 1 | Human in a Rain Slicker with a Pearl Bob | 1-body · 1-slicker · 1-bob |
| 2 | Finfolk in a Courier Coat with a Kelp Braid | 2-body · 2-fins · 2-courier · 2-braid |
| 3 | Shell Key | 3-key |
| 4 | Bubble Satchel | 4-satchel |

Each lineup cell measures 320 × 320. For production, open any source in **Layers/** for a transparent 40 × 40 piece. Keep the entire canvas on export. Snap all edits to whole pixels and use nearest-neighbor display. The body is a template with an empty clothing slot. Always pair it with one outfit. The Shell Key and Bubble Satchel are inventory objects.

## Alignment

- Coordinates start at the top left, counting from zero. Eyes remain at x 17 and 22, rows 14–15. The collar starts at row 19 or 20. Feet end on row 35.
- Register every layer at (0, 0), then composite body → optional fins → outfit → hair. Mirror the assembled character for left-facing motion. Keep hair, fins and carried items in the same coordinate frame.
- The body, Tide Suit and Coral Crest reconstruct the current 40 × 40 Pip sprite pixel for pixel. The other styles are proposals. Check the eye overlay and both shoulders after each edit.

## Color slots

**Pieces.svg** is the prototype's shared library of overlaid groups. Use IDs to select layers, or open one file in Layers to view it alone. Preserve the named color classes when preparing new styles. CSS classes use a zero-based index, darkest to lightest. The original three-tone skin and Tide Suit use indices 1–3. Outlines, eye whites and accent hardware are independent of dye.

| Dye | 0 | 1 | 2 | 3 |
| --- | --- | --- | --- | --- |
| skin | — | bd6e5e | f2a980 | ffd6a1 |
| hair · Coral | 744d8b | bc6596 | f89999 | ffdbb2 |
| hair · Lilac | 4d427c | 7962ab | b1a0ee | f5d6ff |
| hair or fin · Teal | 145069 | 137c90 | 25bec1 | b4ffec |
| cloth · Tide | — | 0b7689 | 16b8b9 | a4f6df |
| cloth · Gold | 98434e | d7753c | ffb332 | fff1a4 |
| cloth · Indigo | 37345e | 44468d | 6275c6 | b6ddff |

These files are a design kit. They leave the shipped swimmer, pixel source and runtime unchanged.
