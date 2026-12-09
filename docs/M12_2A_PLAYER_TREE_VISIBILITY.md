# M12.2a — Player tree visibility

Baseline: 227c5badc7ab7d2e94dbf8e247b40a05643ef74e. User verified wolf silhouettes and reported that the player can disappear behind the approved forest tree art. The shared tree renderer had native depth sorting and NPC silhouette support but no player fade pass for the custom trees.

- Add a stable player body probe based on existing character height, visual scale and feet anchor. No dependence on a particular race sprite, swing frame, cast frame, optional animation atlas or the necromancer toggle.
- Both Pinewood loaders inherit the new fade pass. Query the existing spatial index at 20 Hz; check actual tree alpha at 15 body samples and fade all foreground trees with at least two hits. Fade toward 18% of original self alpha and restore smoothly at 7 alpha units/second. Only active/recovering trees are updated each frame. No tree assets, physics, player animation logic or attack parameters altered.
- Player queries include already-faded trees so they do not flicker; wolf/NPC/item silhouette queries retain their existing opacity threshold. Restore alpha on chunk hide, release, region hide and exit.
- Extend the existing regression test with player coverage, faded tree persistence and hidden tree rejection. Static anchors checked; live Godot rendering and regression test execution pending. Verify walking, standing still, running, sword, casting, alternate race/necromancer, multiple trees, wolf silhouettes when scenery is opaque, and exit/reentry. Scope is custom forest trees; licensed fallback vegetation and buildings remain unchanged.
