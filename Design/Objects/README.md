# Aquarium objects

Open [Objects.pxd](Objects.pxd) in Pixelmator Pro to edit the 35 named layer groups. The nine objects are arranged in reading order. The original shapes use hand-authored rows of square pixels, imported as layered SVG paths. Pixelmator Pro exported the transparent sheet and each individual PNG.

![Nine aquarium objects](Objects.png)

| ID | Name | Interaction point (x, y) | Editable detail |
| --- | --- | --- | --- |
| oyster | Pearl Oyster | 15, 18 | Toggle the pearl and glints separately |
| mirror | Tide Mirror | 15, 13 | Change the glass inside its gold frame |
| bed | Shell Bed | 16, 19 | Lift the quilt above a resting character |
| camera | Flash Clam | 15, 19 | Pulse the flash at 24, 10 |
| bubbler | Bubbler | 15, 20 | Separate bubbles from the three nozzles |
| ladder | Ladder | 15, 6 | Change the vine without moving the rungs |
| duck | Rubber Duck | 16, 18 | Move the wing independently of the head |
| lamp | Pearl Lamp | 15, 11 | Dim the pearl and hide the light rays |
| plant | Potted Kelp | 16, 21 | Change the buds separately from the fronds |

Each 384 × 384 cell on the sheet uses 12 display pixels per source pixel. In [Sprites](Sprites/), each object has a 32 × 32 transparent PNG and a matching editable SVG. Coordinates start at the upper left (0, 0). The floor is row 30. Preserve the transparent margins and use nearest-neighbor scaling.

For the proposed effects and triggers, see the [ability catalog](../Abilities/Catalog.json).
