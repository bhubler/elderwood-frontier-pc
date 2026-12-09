# M12.1 maintenance — shared ground manifest validation

Baseline: db88f6086b89da66f4233d5566df53786df85388. User confirmed the shared grass update looks good.

- Consolidated the route-coordinate validation used by PreparedPaintedGround (village, original Pinewood and East Pinewood) and PreparedStonehavenSurface into a single static helper.
- Valid manifests preserve the exact coordinate equality checks, warning strings, bounds, texture loading and drawing behavior. Malformed nested route entries now return false cleanly in both loaders.
- Existing grass fallback files remain until a complete reference audit can be performed. Remote code search covers the default branch and bulk file retrieval was limited; do not treat an incomplete search as proof of no references.
- No assets or .import/.uid metadata deleted. No quest, save, collision or animation changes.
- Validation: exact source anchors and shared comparison checked; live Godot parse and regional entry/re-entry testing pending. No speedup claimed.
