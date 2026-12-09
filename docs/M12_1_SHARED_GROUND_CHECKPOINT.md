# M12.1 maintenance — shared painted grass

Baseline: fad6c023037c435725a88bee0e1a6d17200e360f. The user confirmed the previous maintenance build opens normally and quickly.

All three regional grass PNGs have identical Git blob SHA 82b6d4ced09588445ac6c7c69b58f8afd16de6e8 (2,819,930 bytes each), identical source hash and matching import parameters. Elderwood Village, original Pinewood and East Pinewood all use PreparedPaintedGround. The village and original Pinewood manifests now explicitly opt in to East Pinewood's texture path. Road atlases, routes, bounds, texture repeat/filter and fallback local loading are unchanged. Using the same resource path permits Godot to reuse the cached resource while it is retained.

The two old files and their import metadata are deliberately retained for now: normal regional transitions and additional repository references must be verified before deletion. Potential checkout saving after safe removal: 5,639,860 bytes plus metadata, not a measured RAM or load-time improvement.

Validation: checked loader anchor, parsed three manifests, verified identical source hash and that only the shared_grass key changes the two manifests. Live engine checks remain pending. Test village, Pinewood, East Pinewood, return travel, road alignment and reload before proceeding. No campaign quests, collision, save or sanctuary resources changed.
