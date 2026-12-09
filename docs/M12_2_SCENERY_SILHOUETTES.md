# M12.2 — Scenery silhouettes

Baseline c3991d45692ca0fceadcd8f726f7078512a44c06. Implements a first playable outdoor visibility system without altering the loot economy.

## Runtime
- Spatial buckets (256 world units), existing tree and city art registered once, nearby targets (320 units), coverage checks at 10 Hz, 7x7 actual sprite alpha samples and 30% meaningful coverage threshold. A single render-only copy follows the current sprite/atlas frame and orientation; it disappears when clear. This is a whole-sprite silhouette rather than pixel-exact clipping.
- Original Pinewood wolves (engaged only), East Pinewood bandit (existing encounter range), Stonehaven civic NPCs (amber) and East Pinewood collectible guild herbs (gold) use the shared hook. Custom forest actors/pickups now use the same native depth-sort layer as tree art. No change to tree positions, collision, damage, or pickup actions.
- No dungeon wall, fog, shadow, or ground decal registration. No enemy silhouettes in indoor regions. The existing skeleton summon uses purple in the supported outdoor regions; its persistent marker is rebound or disabled on every region transition. Green is available for future friendly companion integrations. Existing player visibility is untouched. Optional fallback vegetation is not registered.
- Current game awards enemy rewards directly; no general physical enemy loot drop system exists. Real woodland herb pickups exercise the same reusable watch() interface future dropped item sprites can use. No new rewards or save changes introduced.

## Test
Fetch/pull, run Godot, approach a Pinewood wolf until it engages, maneuver around a tree, verify crimson silhouette only on overlap and normal art when clear, defeat it and verify no marker. Check East Pinewood bandit and the guild herb quest (gold while hidden, still collected via E); check Stonehaven NPC behind civic props and a summoned skeleton (purple). Confirm the summon marker does not follow into crypts or the sanctuary. Test travel, visibility reset and combat through tree trunks. Review performance on PC.
Static source anchors checked; live Godot and measured performance not verified. No concept art or new asset duplication.
