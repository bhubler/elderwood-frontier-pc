# M12.1 maintenance checkpoint — initial audit

Baseline: 6387617916182a4d8f2e95ce3fd71fb0d658e18e (approved M12.1 synchronized integration branch).

## Inventory
- 2,005 tracked files, including 63 GDScript files and 885 Godot import metadata files.
- 31 groups of byte-identical PNG/JPG/WebP images (34 extra copies). Identical bytes establish candidates, not proof that paths can be deleted.
- Largest scripts: forsaken_chapter.gd (2,177 lines), village_interactions.gd (64,604 bytes), player.gd (23,119 bytes).
- The older black_hand_m103 assets remain in use by the cellar and oath vault, and by the fallback hideout. Preserve until their references and fallback policy are audited.
- Three terrain grass images are identical and have matching import parameters; all three manifests currently refer to region-local filenames. Consolidation requires checking all loaders, tools and resource UID references, then testing region transitions.

## First small refactor
- Share the legacy candle SpriteFrames resource within each room installation (separate animation playback remains per sprite).
- Use one polygon decoder for the sanctuary's walkable and collision data. No geometry, layers, art, animation timings or quest/save fields changed.
- No asset deletion in this first pass. Godot .import and .uid files are not presumed disposable.

## Validation status
Exact source anchors checked against baseline; both changes are limited to two scripts. Live Godot execution and performance measurements have not been performed. Verify the cellar and oath vault candles, normal sanctuary entry, collision, wall fade, water and exit/re-entry before larger refactors.

## Remaining audit scope
Trace full code and data dependencies, including dynamic loading and editor tools; review duplicate image paths and older asset variants; review repeated resource construction and per-frame work; identify safe subsystem boundaries in the two large campaign controllers. Make small independently reversible changes with regression checks. Do not delete licensed local assets or rewrite tested progression simply to shorten code.
