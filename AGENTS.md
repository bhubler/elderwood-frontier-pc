# Elderwood Frontier content standards

## Match the game art in the first playable version

- Use existing Elderwood artwork and in-game scenes as visual references when creating sprites, structures, or environment pieces. Match the elevated three-quarter camera, detailed painted pixel art, muted fantasy palette, readable silhouettes, and lighting. Check scale and ground alignment beside existing characters, buildings, and terrain.
- Use the Wayfarer Inn and Stonehaven Gate as structure references, the Human and village NPCs as character references, and the village and Pinewood Wilderness Bundle setup as the reference for outdoor materials. Reuse existing materials where appropriate. Use ImageGen with project references for new original art when available.
- Integrate the styled artwork in the same update as the feature, then refine it in context. A request for a playable feature does not require a separate placeholder-art pass.
- Keep purchased third-party art local and out of the public repository.

## Ship characters with their animations and behavior

- Define what a new player character, NPC, or enemy needs to do in its first playable encounter. Create and wire the matching animations as part of that work. Cover the relevant actions, such as idle, movement, interaction, attack or cast, hit reaction, and defeat. Match the animation and behavior to the role and equipment.
- A melee bandit, for example, should already idle or patrol, notice and pursue the player, visibly wind up and swing, deal damage at contact, react to hits, and play its defeat animation. A merchant needs the movement and interaction their gameplay calls for.
- Verify new content through its normal in-game entry point. Check animation transitions and timing, silhouettes at gameplay scale, and alignment with terrain and collision. A character is ready for playtesting when its expected actions work in the game.

## Show public routes in the game

- Use a soft gold glow at public thresholds and a fainter red glow for hidden entrances. Use gold exclamation and question marks above quest givers for offers and turn-ins. Keep proximity prompts and clickable art as the interaction targets.

- Give public destinations a visible sign, door, gate, or other landmark in Elderwood's art style. Make the landmark clickable from a comfortable interaction distance, with a readable destination and a keyboard interaction. Keep intentionally hidden areas discoverable through their own clues.

## Keep outdoor regions consistent

- Use the existing Godot Wilderness Bundle tilemap for new outdoor terrain, dirt roads, and cobbled streets, and reuse its tree scenes for woodland. Keep the licensed pack local.
- Put outdoor landmarks and encounters on their regional map. Use scene changes for interiors such as crypts, and return the player to the entrance they used.

## Prepare large outdoor regions before play

- Use East Pinewood as the reference for large tiled regions. Generate connected terrain in a separate, resumable editor preparation scene and reuse the finished local cache across playthroughs.
- Keep full-region terrain generation out of gameplay and gate transitions. Keep cache data derived from licensed assets local. As regions grow, load prepared terrain in sections if loading the whole cache starts to slow down entry.
- Check the first entry with the prepared cache on the target PC, then walk representative routes in both directions, including map edges. Verify that the prepared routes queue no terrain generation and that travel and exploration stay smooth.

## Build and verify complete areas

- Design flooring, terrain transitions, environmental props, lighting, and boundaries together before handing off a new area. Match nearby finished areas and use the established tilesets, palette, scale, and perspective.
- Assign matching sprites to every visible character, enemy, landmark, and required interactable before marking a new area ready. Reuse existing artwork where it fits. Create and integrate matching artwork for missing pieces in the same update.
- Check the area from its normal entrance, including encounter spawns, combat, object interactions, and exits. Verify both a fresh playthrough and returning with existing progress when saved state affects the area.
- Give dismissible menus, tabs, and dialogs a clickable X in the upper-right corner. Route it through the same close behavior as the keyboard shortcut so focus, input, and state recover consistently.

## Present NPC interactions with portrait dialogue

- Use the inventory's matte charcoal panels and aged brass trim for dialogue, quest offers, quest turn-ins, and choices. Use the shared DialoguePanel for its square portrait frame, centered heading, boxed dialogue, and close button. Give independently accepted contracts separate illustrated cards and actions.
- Show the speaking NPC's in-world art in the panel, including their wardrobe variant. Use the same layout for ordinary conversation, merchants, and quest NPCs. Reserve brief HUD messages for system feedback and interactions with objects.
- Verify each new conversation through its normal interaction prompt. Check that the correct speaker appears, the dialog can be dismissed, and any quest or dialogue choices still work.

- Present quest-chain handoffs in the speaking NPC’s dialogue with an explicit Accept action. Keep pending offers available after dismissal. Show illustrated reward tiles with hover details when turning in quests.

## Permanent interior generation standard — two separate architectural workflows

Choose the workflow independently for each playable floor before designing or generating its layout. Room count and connectivity, not the building's size, importance, theme or number of stories, determine the default.

- **Single-room floor (Wayfarer Inn / Lord's Manor):** Use the approved simple interior style with a textured playable floor, straightforward wall treatment, furniture, wall-mounted decorations, lighting and appropriate collision. Do not add a surrounding non-playable background, compound-style exterior wall depth, or elaborate 3D wall geometry merely for consistency with larger interiors. A large open hall is still a single room. A building with multiple stories may use this workflow on each independently loaded single-room floor.
- **Multi-room floor (Black Hand Sanctuary / Crypt of the Bonecaller):** Use the approved connected-compound architecture with inward-facing three-quarter wall depth, straight exterior faces, consistent junctions, wall transparency, and continuous detailed non-playable surroundings. Apply the standards below; adapt layouts, room shapes, corridors, materials and scenery to each location rather than copying the sanctuary's floor plan.
- Maintain these as separate architectural workflows. Reuse common assets and gameplay systems where appropriate (character scale, collision, lighting, interactions, animation and transitions), but do not force the simple single-room renderer to adopt the compound renderer or vice versa. Preserve approved existing interiors; no retroactive redesign is implied. Review each new floor at normal gameplay zoom using its chosen workflow.

### Multi-room architecture and scenery

- Use the approved M11.8 Black Hand Sanctuary as the reference for multi-room interior architecture. Build straight square exterior faces and corners, with recessed/sloped inward-facing wall planes for elevated three-quarter depth. Align caps, returns and corridor junctions; keep physics independent of wall opacity.
- Separate playable floor, structural walls, non-playable ground, scenic facades and decoration. Non-playable ground should use richer painted detail than walkable floor, never a duplicate painted room or full concept illustration masquerading as game output.
- Classify walls by exposed compound perimeter versus internal subdivision, not simply by facing south. Exposed perimeter facades may carry detailed waterworks, sewers, carved rock, magical architecture or other setting-appropriate scenery. Internal south walls remain ordinary unless a specific feature is justified. Use prepared sprites or bounded shaders; inherit wall opacity where needed. Scenic objects do not create new gameplay mechanics or collision.
- Place complete high-quality non-playable props close to room walls, reachable player sightlines and pockets between rooms. Use coherent storage groups, correct foot anchors, full transparent silhouettes and consistent player scale. Exclude walkable surfaces, doors, water and overlapping props. Keep distant unseen corners sparse. Validate at normal camera zoom, not only in overview.
- Entrances require clear thresholds, enclosed stairs or equivalent visual boundaries and matching physical restrictions. Do not imply access to decorative ground.
### Shared requirements for both workflows

- Keep runtime lean: load only resources used by the active region, deduplicate identical assets, prepare art offline, and separate source atlases, generators, obsolete revisions and debug previews from shipped runtime. Do not generate terrain or art on entry. Check actual Godot load times separately from archive size.
- Preserve existing campaign actors, inventory, combat, dialogue, progression, entrance/exit routes and saved games when installing prepared interiors. Validate resource references, collision, room reachability, wall fading, animations, and actual player-camera visibility. Keep third-party purchased assets local. Test normal entry and return before marking integrated content final.

## Periodic maintenance and regression checkpoints

- Treat completion and acceptance of a major region, quest chain, interior, combat system or substantial integration as a natural maintenance checkpoint. Proactively remind the user when a cleanup is warranted, particularly after repeated revisions or before starting another large system.
- Before auditing, synchronize the approved local campaign with the active GitHub integration branch. Verify the revision and keep a recoverable commit. Do not refactor stale repository code over newer local work.
- Review the complete affected runtime and shared dependencies: remove demonstrably unused or superseded code, consolidate equivalent helpers and resources, and simplify unnecessary branches, repeated calculations, loading and per-frame work. Trace dynamic resource paths, save migrations, alternate quest routes and fallback behavior before deleting anything. Do not remove functional content or purchased local assets.
- Keep debug previews, backup folders, source artwork, generated caches and authoring tools out of shipped runtime as appropriate. Keep licensed third-party assets local; distinguish runtime dependencies from authoring-only files.
- Prefer small behavior-preserving refactors with a clear before/after report. Run available static and engine checks, verify fresh and existing saves, normal entrances/exits, quest progression, interactions, combat and representative loading/travel performance. Do not claim measured speedups without measurements.
- Use the normal GitHub commit/pull workflow for routine development after synchronization; reserve local installers for unusually large binary transfers or isolated tests. Finish each checkpoint with the exact remaining user-side verification steps.

## Permanent physical character artwork and collision standard

- Check all new character sprite sheets and individual creature sprites on both light and dark in-game backgrounds. Solid living characters and corporeal undead must not appear translucent from incorrect source alpha; preserve antialiased silhouettes, intentional magical translucency, hit tint and scripted fades.
- Use the shared actor appearance material and restrained wardrobe recoloring for physical character artwork. Apply it to the sprite, not its shadows, health bars, spell effects or scenery. Preserve source textures, frame sizes, foot alignment and animation timing. Inspect actual runtime results at normal gameplay zoom.
- Use the shared actor ground footprint (layer 2, movement mask 3), with a small shape at the feet, and player movement mask 3. Walls remain on layer 1 so existing wall-only line-of-sight and projectile checks remain valid. Normal NPCs, wolves and corporeal enemies should block movement; moving actors should respect walls and other actors. Release collision on defeat. Summoned allies may remain nonblocking for passage safety; spectral actors require an explicit exception.
- Validate player movement, patrols, access to quest speakers, enemy melee and spell damage, defeat cleanup, and room entrance clearance when adding a new actor. Do not blindly change licensed art or make decorative visual effects opaque.

## Character and loot visibility

- Preserve opaque scenery and existing player visibility behavior. In supported outdoor areas, show a render-only silhouette for nearby detected hostiles, neutral NPCs, known friendly actors, summons or collectible ground items when approved foreground scenery covers them. Crimson for hostile, amber for neutral, green for friendly, purple for summons, pale gold for loot. Never use silhouettes as collision or combat targets.
- Player visibility takes priority: registered forest trees fade smoothly when their painted pixels cover the player's stable body probe, independent of idle, walk/run, sword, cast or alternate-race artwork. Restore original alpha when clear, on chunk hide, and on region exit. Faded trees remain eligible for the player query to prevent flicker; NPC silhouettes keep their separate opacity threshold.
- Register only eligible static foreground scenery in a region-local spatial index. Test actual sprite alpha and depth, not whole transparent sprite rectangles. Keep checks bounded and reuse the current animated frame; no duplicate AI, physics or texture loading. The first implementation highlights the full silhouette when meaningful coverage is detected.
- Ground pickups and future dropped loot use the same visibility hook on the actual pickup sprite. Keep collection radius, inventory rewards, persistence and discovery rules independent of rendering. Do not expose enemies or loot through unexplored rooms, solid dungeon partitions or fog of war. Indoor support requires explicit same-room visibility rules.

## Permanent Elderwood Development Protocol

- Implementation is the default. When the user says generate it, create it, make it, do it, or proceed, they mean actual implementation using reusable game assets, functional code, and generator systems.
- Never generate concept art unless the user explicitly requests concept art. An explicit request for concept art is a one-time exception, not a change to this standing rule.
- Artwork approval must be based on actual reusable assets and composites assembled from those assets.
- Never present AI-generated illustrations as actual game screenshots or generator outputs.
- Automatically complete asset creation, processing, implementation, testing, rendering, and packaging wherever possible.
- Do not stop prematurely or require the user to repeatedly request the next step.
- Every development task must conclude with the next genuine user action, including review, download, file placement, or testing instructions as applicable.
- If resources are unavailable, explain the limitation rather than substituting concept artwork.
- Use existing approved game assets, artwork, proportions, perspective, and technical standards.
- Include actual player character sprites for scale reference in major environment previews whenever available.
- These instructions apply to all Elderwood development unless explicitly revised by the user.