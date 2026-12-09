# Stonehaven NPC opacity and physical footprints

Baseline: 9556557e7502a534bfee4ac399bf26170f2ed886. User approved the previous terrain update and reported translucent-looking town NPCs and walk-through actors in Stonehaven.

## Evidence
- AnimatedNPC was a Node2D with no collision shape; the player uses a CharacterBody2D with a 10-unit foot circle and default layer/mask 1.
- Decoded RGBA source sheets (sweeper, townsman, townswoman, guard_sword) showed widespread partial alpha, including visible painted pixels: sweeper had 16,827 pixels in alpha 192–254 and only 1,357 fully opaque pixels. Wardrobe variants used 0.78 dye strength. These are plausible contributors to the washed-out appearance, not a live-render diagnosis.

## Changes
- Shared animated scene now supports opt-in solid CharacterBody2D ground footprints (9-unit radius at visual foot origin). Stonehaven actors opt in; other instances remain on layer/mask 0 and use their prior movement. Patrols use move_and_collide for solid actors and pause/reverse when blocked.
- Stonehaven artwork uses a shared shader coverage correction (soft edges remain), with gentler wardrobe dye. Original artwork, atlases, timings, dialogue portraits and quest logic retained. Explicit CanvasItem opacity remains respected.
- No geometry, terrain, save, quest or combat balance changes. Combat presentations, recruits, summons and sanctuary actors have not been opted into collision in this pass to avoid changing their behavior or narrow-room access before testing.

## Validation
Exact source anchors matched; scene/script base classes agree; city-only opt-in confirmed; player's existing collision mask matches the new footprint. No Godot executable available here; verify actual shader appearance, walk-around behavior, patrols, dialogue, city gates and save/reload in Godot. Confirm NPCs do not obstruct the main entrances. Expand opt-in to other civilian regions only after checking local routes and room clearances.
