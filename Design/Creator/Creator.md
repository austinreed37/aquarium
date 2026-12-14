# Dressing room

Open [the interactive prototype](DressingRoom.html) in a browser. All artwork is embedded. Save updates the browser preview only, with a session fallback if storage is unavailable. It leaves the Swift aquarium untouched.

## Player flow

1. Tap Pip’s name to rename the resident. Switch between Human and Finfolk without resetting hair or clothing.
2. Choose Hair or Outfit. Each new piece starts in its illustrated palette. Choose a swatch or the rainbow + to pick a custom color. The highlights and shadows change together.
3. The outfit’s trick appears beneath the preview. Changing a dye, hairstyle or character type leaves the trick alone. The demo describes the proposed tricks. Gameplay triggers belong to the simulation.
4. Compare shows the saved look. Back to draft returns to edits. Undo reverses one edit at a time. Save commits the draft. Reload discards unsaved changes.

## Swift integration

The resident portrait opens App/DressingRoom.swift. Each sheet starts with a new draft and discards it on cancellation. Resident.appearanceV1 holds species, haircut, outfit and three dyes, each a preset ID or custom sRGB value. Older saves use Human, Coral Crest, Tide Suit, Peach, Coral and Teal. Changing appearance preserves learned habits and resident identity.

Use the 40 × 40 canvas in Pieces.svg. Composite body, optional fins, outfit and hair at the same origin before mirroring, scaling or animating. Map only the numbered skin, hair and cloth paths to their palette ramps. Keep the dark outlines and eye highlights unchanged. The thumbnail crops are for preview only. Reuse the same finished sprite for the aquarium and widget. Save through the existing shared store and reload its widget timeline once.

Use the stable outfit ID to look up the behavior. Later, show locked styles as previewable choices with an unlock explanation and require ownership on save. Leave all current choices available.
