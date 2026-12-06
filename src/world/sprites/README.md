# Legacy 2D Procedural Sprite Cache (`src/world/sprites`)

## Overview
The live world in **Evolution** now renders natively in 3D via `EvoWorldMeshKit`, `EvoHexTerrain3D`, `EvoFloraProps3D`, `EvoSettlements3D`, and `EvoInteractions3D`.

This package (`src/world/sprites/*`), fronted by `EvoPixelArtGen` (`src/world/pixel_art_gen.gd`, `ASSET_SCHEMA_VERSION = "v5_diorama_craft"`), is retained as a **legacy 2D procedural sprite cache** registering **154 sprite keys** cached to disk under `assets/sprites/`:
- **Active runtime consumer**: Used solely by `EvoUiStyle.get_pixel_icon()` to supply **6 HUD hotbar tool icons** in `EvoHudHotbarDock` (`tool_inspect`, `tree_tropical`, `tree_savanna`, `bush_arid`, `tree_tundra`, `tool_sealevel`).
- **Regression coverage**: All 154 registered keys remain verified by `tests/test_ui_and_world.gd`.

### `v5_diorama_craft` Asset Registry Counts (`EvoPixelArtGen`)
- **`HEX_TILE_SPRITES`**: `7` hex tile sprites (`256×224`)
- **`TERRAIN_SPRITES`**: `27` terrain & flora prop sprites (`128×128` to `160×160`)
- **`VILLAGE_SPRITES`**: `83` settlement, rural, ruin, effect & villager sprites (`48×48` to `160×160`)
- **`UI_SPRITES`**: `37` 2D HUD, status & icon sprites (`64×64`)
- **Total**: **`154`** registered keys (with `ALIAS_MAP` deduplicating convenience aliases onto canonical disk images)

## Interface
- `[pixel_canvas.gd:EvoPixelCanvas]` — Base procedural vector/raster illustrated canvas helper extending `RefCounted`.
  - Constants: `[pixel_canvas.gd:C_OUTLINE]` (`#23150c`)
  - Noise & Hashing Helpers: `[pixel_canvas.gd:_hash2d]`, `[pixel_canvas.gd:_value_noise2d]`, `[pixel_canvas.gd:_fbm2d]`
  - Raster & Outline Methods: `[pixel_canvas.gd:_new_canvas]`, `[pixel_canvas.gd:_px]`, `[pixel_canvas.gd:_blend_px]`, `[pixel_canvas.gd:_rect]`, `[pixel_canvas.gd:_rect_outlined]`
  - High-DPI Anti-Aliased & Isometric Architecture/Foliage Helpers: `[pixel_canvas.gd:_drop_shadow]`, `[pixel_canvas.gd:_aa_circle]`, `[pixel_canvas.gd:_aa_circle_outlined]`, `[pixel_canvas.gd:_aa_ellipse]`, `[pixel_canvas.gd:_aa_ellipse_outlined]`, `[pixel_canvas.gd:_aa_line]`, `[pixel_canvas.gd:_poly_filled]`, `[pixel_canvas.gd:_poly_outlined]`, `[pixel_canvas.gd:_draw_isometric_box]`, `[pixel_canvas.gd:_draw_pitched_roof]`, `[pixel_canvas.gd:_draw_roof_courses]`, `[pixel_canvas.gd:_draw_iso_window]`, `[pixel_canvas.gd:_draw_foliage_clump]`
- `[terrain_sprites.gd:EvoTerrainSprites]` — Procedural generator for biome hex tiles (`256×224`, `7` keys) and terrain flora/geology sprites (`128×128` to `160×160`, `27` keys) extending `EvoPixelCanvas`.
  - Static Methods: `[terrain_sprites.gd:draw_terrain_sprite]`, `[terrain_sprites.gd:draw_hex_tile]`
- `[village_ui_sprites.gd:EvoVillageUiSprites]` — Procedural generator for isometric settlement architecture, fortifications, rural & ruin props, combat/diplomatic totems (`83` village/prop keys), and `48×48` villagers, delegating `64×64` UI icons to `EvoUiIconSprites`.
  - Constants: `[village_ui_sprites.gd:C_TINT_CLOTH]` (`#f0e9df`, base neutral cloth swatch for tinting)
  - Static Methods: `[village_ui_sprites.gd:draw_village_or_ui_sprite]`, `[village_ui_sprites.gd:draw_villager_unit]` (`(pose: String, tunic_color: Color) -> Image`), `[village_ui_sprites.gd:draw_villager]` (`(step: int, tunic_color: Color) -> Image` convenience wrapper delegating to `draw_villager_unit`)
- `[ui_icon_sprites.gd:EvoUiIconSprites]` — Procedural `64×64` 2D UI and icon generator (`37` keys: `tool_*`, `season_*`, `status_*`, decision glyphs `icon_forage`..`icon_custom`, geopolitical badges `icon_war`..`icon_siege`, link icons, and readability icons `icon_epidemic`..`icon_migrants`) extending `EvoPixelCanvas`.
  - Static Methods: `[ui_icon_sprites.gd:draw_ui_icon_sprite]`

## Invariants
- `[pixel_canvas.gd:_new_canvas]` creates uncompressed `Image.FORMAT_RGBA8` images filled with transparent black `Color(0, 0, 0, 0)`.
- `[pixel_canvas.gd:_px]` and `[pixel_canvas.gd:_blend_px]` bounds-check coordinates (`0 <= x < img.get_width()`, `0 <= y < img.get_height()`) before writing or alpha-compositing pixels.
- `[terrain_sprites.gd:draw_hex_tile]` returns a `256×224` illustrated `Image` for any biome name (`tropical_forest`, `savanna`, `arid_steppe`, `tundra`, `high_mountain`, `coastal_shallows`, or ocean fallback).
- `[terrain_sprites.gd:draw_terrain_sprite]` returns `128×128` (or `160×160` for `rock_mountain` / `mountain_peak`) sprites with `#23150c` ink outlines.
- `[village_ui_sprites.gd:draw_village_or_ui_sprite]` returns `128×128`–`160×160` isometric building/rural/ruin sprites (`48×48` for villager poses) and delegates `64×64` UI icons to `[ui_icon_sprites.gd:draw_ui_icon_sprite]`.
- `[village_ui_sprites.gd:draw_villager_unit]` renders `48×48` villager sprites tinted with `tunic_color` across poses (`villager_idle`, `villager_walk_1`, `villager_walk_2`, `villager_work`, `traveler`, `raider`).

## Side Effects
- None in `src/world/sprites/*` (pure in-memory `Image` allocation and pixel/scanline manipulation; disk caching under `assets/sprites/` and mipmap generation are handled by `EvoPixelArtGen`).

## Verification
- Run: `godot --headless --path . --script res://tests/test_runner.gd`
