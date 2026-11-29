# World visual overhaul — milestone 1

Base: cdb97b175a8354d43c837d36a795970596a8991b. Main remains untouched.

Local audit of seven uploaded archives (26 nested packages): 4,251 leaf files, 2,176 distinct SHA-256 hashes, 2,075 redundant copies, 3,118 PNGs. A separate local staging ZIP contains 308 decoded master-art PNG candidates under art/overhaul/ and a provenance manifest. No binaries or vendor assets are committed by this change.

## Dependency safeguards
- scripts/wilderness_terrain.gd directly loads the existing Wilderness Bundle tileset; retain its terrain IDs and paths until replacement is tested.
- scripts/wilderness_vegetation.gd discovers vendor tree scenes; preserve collision and reserved-space logic.
- scripts/frontier/pinewood_woodland.gd streams 880-unit chunks and protects landmark positions.
- scripts/frontier/prepare_east_pinewood.gd uses existing chapter cache logic; preserve resumable preparation and cache behavior. Version new cache formats separately.
- Keep purchased artwork and derived vendor cache local, per AGENTS.md.

## Next implementation gate
Review candidate texture provenance and compare generator versions, then implement a small Pinewood visual slice with existing gameplay geometry, prepared terrain and collision intact. Test fresh and returning entries, route traversal, and cache reuse on target PC. No Godot runtime tests, generator execution or playable visual changes have occurred yet.
