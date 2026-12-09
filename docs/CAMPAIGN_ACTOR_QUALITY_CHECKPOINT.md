# Campaign actor rendering and collision checkpoint

Baseline 76a43f0898de41c1605afc5829f93172866d5bf6 (user verified Stonehaven correction). First commit 08692da0ba7e3ddde4d65bc443137e5f65311a7c introduces shared ActorRules and expands the appearance correction. This second commit extends it to encounter bodies and all campaign NPC placement.

## Scope
- Animated NPC roster, including civilians, guards, bandits, goblins, Black Hand actors, skeletons, the high-resolution sentries and custom manor lord.
- Original village actors and inn patrons, cropped wolf art, original race art, sword and cast animations, optional necromancer player appearance, dialogue portraits.
- Existing source art remains unmodified. Paid optional animation sheets are not altered. Magical scenery, projectile effects and shadows retain their own alpha.
- Physical ground collision on layer 2, with mask 3 for movement, player mask 3. World collision and wall-only combat rays remain on layer 1. Enemy movement respects solid bodies. Defeated actors release their footprint. Summoned allies remain nonblocking.
- Existing scene transitions, recruitment, stats and rewards unchanged. Scripted recruiter guiding tween remains an authored path, not general pathfinding.

## Validation and limitations
Reviewed the shared runtime actor scripts, scenes, factories, player, wolf and village code, encounter movement, projectile masks, and the character art inventory. Exact source anchors checked, scene/script inheritance aligned, default nonblocking presentation preserved for summon and encounter child instances. Prior source-alpha sample from Stonehaven demonstrated widespread partial transparency; this is a shared runtime coverage correction, not a claim that every source image has individually been pixel-tested. Engine unavailable here. Verify in Godot: village NPCs, wolves including sword and fireball damage, Stonehaven patrols, Bonecaller and rival recruit, sanctuary guards, and save/reload. Inspect potential blocked routes or enemies stuck on obstacles, and visually check artwork on both dark and bright ground. Optional local-only art cannot be inspected remotely.
