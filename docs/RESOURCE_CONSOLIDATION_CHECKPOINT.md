# Final resource consolidation before the next development milestone

Baseline 26360c4447194db037e76b39ecb38adb820456a3. No source art, collision, actor positions, quest flags, saves or animation timing changed.

- Four initial Pinewood wolves use two sprite variants. The forest now reads the 360x120 atlas once and creates at most two tight cropped textures instead of repeating the crop/upload for each wolf. Cache lifetime is the forest instance; missing artwork still falls back to procedural rendering.
- Lysa's four idle frames are cropped to the same union of original opaque bounds as before. All four verified SpriteFrames entries use one atlas. The atlas image is read once and the cropped frame resources are reused across village and inn instances. Each actor retains its own elapsed time and frame index.
- The NPC factory reuses up to nine immutable wardrobe ShaderMaterials instead of recreating them for every recolored actor. Palette selection, shader parameters and the existing plain ink material are unchanged. Individual future material overrides must duplicate a cached material before changing parameters.

Static validation: exact anchors, source frame manifest, original four wolf variants, texture crop formulas and shader parameters reviewed. No live engine test or performance benchmark was performed. Test village, inn, Pinewood wolf artwork and combat, Stonehaven wardrobes and portraits after pulling.

## Deferred deliberately
The earlier duplicate-image inventory identified 34 extra byte-identical images (including two regional grass copies). No deletion without a complete dynamic-reference and local-authoring-tool audit. Keep the old Black Hand cellar and oath vault resources until their functionality is replaced. The large campaign and interaction controllers merit incremental subsystem extraction when the next related feature is developed, not a wholesale rewrite merely to reduce line count.

This is a sensible stopping point for the maintenance milestone after PC regression testing. Resume normal feature development and revisit maintenance at the next major accepted system.
