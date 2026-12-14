# Aquarium art and interactions

[Open the interactive dressing room](Creator/DressingRoom.html) to try both character types, three hairstyles, three outfits and custom dyes. The preview works offline in a browser. Saved edits stay in the prototype.

![The Tide Suit, Rain Slicker, Courier Coat, Shell Key and Bubble Satchel](Art/Lineup.png)

| Outfit | Fitting room ID | Outfit effect |
| --- | --- | --- |
| Tide Suit | `tide` | Ride a bubble at the fountain. |
| Rain Slicker | `slicker` | Shake droplets onto the seaweed. |
| Courier Coat | `courier` | Dream of a postcard while resting on a rock. |

Choose a look freely. Skin, fins, hair and dyes are cosmetic. Pip’s habits continue to develop through play.

## Source files

- [Pixelmator Pro lineup](Art/Lineup.pxd) and [40 × 40 layer guide](Art/README.md)
- [Creator flow and Swift handoff](Creator/Creator.md)
- [Item rules and future travel gear](Abilities/README.md), [catalog](Abilities/Catalog.json) and [Swift checks](Abilities/CheckAbilities.swift)
- [Isometric objects](Isometric/Objects/README.md) and [furniture](Isometric/Furniture/README.md) with layered Pixelmator Pro sheets
- [Widget sizes, alignment and refresh](Widget.md)

Tap the resident’s portrait in the Swift app to open the native dressing room. The app and widget share the same compiled layer data. Run `ruby Tools/compile_wardrobe.rb` from the project root after changing layer paths. The original skin, crest, suit, outline and eye colors reproduce the exported Swimmer.png in sRGB.
