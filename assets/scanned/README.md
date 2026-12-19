This folder is populated by `python tools/fetch_assets.py`.

The build pipeline downloads pinned 2K PBR maps from Poly Haven and verifies each file against the API-provided MD5. Godot import settings are generated alongside the images so normal maps are imported as normal maps.

If the asset fetch step is skipped or the API is unavailable, the game falls back to the original bundled texture set in `assets/textures`.
