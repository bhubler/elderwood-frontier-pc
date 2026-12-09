extends RefCounted
## Shared route validation for offline-baked regional terrain manifests.

static func routes_match(baked: Variant, routes: Array, mismatch_warning: String) -> bool:
    if not baked is Array or baked.size() != routes.size():
        return false
    for i in range(routes.size()):
        if not baked[i] is Array or baked[i].size() != routes[i].size():
            return false
        for j in range(routes[i].size()):
            var p: Variant = baked[i][j]
            if not p is Array or p.size() != 2:
                return false
            if Vector2(float(p[0]), float(p[1])) != routes[i][j]:
                push_warning(mismatch_warning)
                return false
    return true
