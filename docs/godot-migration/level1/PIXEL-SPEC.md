# Pixel-art spec for Level 1 sheets (draft sheets by workers, final sheets by Codex)

Status: PROPOSED. Palette hex values below were hand-picked by eye from the Sunleaf background and are UNVERIFIED against it.
Every sheet is a draft: provenance "authored procedurally by Claude workers, no external source", rights UNKNOWN until the Creative Director confirms.

## Hard rules (a validator checks these)
- PNG, RGBA, 8 bit, hard edges: every pixel is either alpha 0 or alpha 255. No anti-aliasing, no soft glow in the sheet (glows are drawn by the game).
- Only colours from the palette below (the validator reports any other colour).
- Cell sizes are multiples of 16. Frames fill cells left to right, top to bottom, in the order listed. Unused cells are fully transparent.
- 1 px dark outline (`0a0f0d`) around characters, props and creatures; terrain tiles use a dark rim only on their top and sides.
- Light comes from the upper left; shadows fall lower right.
- Loops: the last frame must differ from the first and lead back into it (no duplicate frame).
- 1 sheet pixel = 1 game pixel at 1280x720 (no scaling in the engine).

## Palette (hex, 38 colours)
darks 0a0f0d 0b1512 14231f 1c2f17 203329 2d4337 3a2f33 | stone 4a5d52 6b7d6e 8fa08f b4c2ae |
greens 1f4a2c 2f6b3a 3f8a40 52803a 6fa044 86bb52 a6dc6c c9ef8a | gold 8a5a1e c98a2e ffd15c fff0a5 |
wood 3e2a1a 5e4628 8a6a3e b08a50 | pink b5457a ff5a6e ff9ec4 ffe0ee | teal 1d7774 45c7b3 a8f0e0 | purple 4a2f63 7a4f96 c9a8e0 | white ffffff

## Output layout
- Generator (GDScript, run headless): `godot/tools/pixelart/<family>.gd`, deterministic, paints pixel by pixel from the palette, writes the PNG with `Image.save_png`.
- Sheets: `godot/assets/pixelart/<family>/<name>.png` plus `godot/assets/pixelart/<family>/<name>.json` (cell size, columns, rows, frame list with names, fps, loop, pivot x/y in cell pixels).
- Run: `godot --headless --path godot --script res://tools/pixelart/<family>.gd`.

## Families
| Family | Sheets (cell size, frames in order) |
|---|---|
| terrain | `ground_lip` 64x32: left cap, mid A, mid B, mid C, right cap, inner corner, outer corner, pit edge L, pit edge R; `grass_sway` 64x32 strip 4 frames (overlay blades, loop); `earth` 64x64: body A, B, C; `ledge` 64x48: left, mid, right; `crumble` 128x32: whole, cracked, falling chunks; `bridge` 64x40: plank, rope rail; `rune_platform` 128x32: 4 glow frames; `oneway` 64x16: plank |
| props | `lantern` 64x96: unlit, lit 1-4 (flame loop); `marshmallow` 128x64: idle, squash, stretch, wobble 1-4; `hero_seed` 32x32: 4 spin frames; `thorn_crystals` 64x48: idle, pulse 1-4; `flowers` 16x32: 4 kinds |
| creatures | `spitter` 96x96: idle 4, telegraph 3, spit 3, hurt 2, die 4; `diver` 96x96: hang 4, tell 3, drop 2, rest 3, die 4; `pup` 96x96: walk 6, guard 2, hurt 2, die 4. Facing right; the engine flips. Hitboxes are unchanged (46x52), pivot at the feet |
| vfx | `hit_spark` 48x48 x4; `dust` 32x32 x5; `jump_ring` 64x32 x4; `poof` 64x64 x6; `checkpoint_burst` 96x96 x6 |
| hud | `frame` nine-patch 48x48 (corners 12 px); `heart` 24x24: full, empty, break 1-3; `dash_ring` 48x48 x12 steps; `seed_icon` 24x24 x4 spin; `boss_plate` 160x32; `button` 96x96: idle, pressed |

## Validator
`tools/validate-sheet.cjs <sheet.png> <sheet.json>` (Node, no installs) checks: PNG decodes, RGBA, size equals columns x rows x cell, alpha only 0/255, colours within the palette,
frame count equals the JSON list, loop sheets do not repeat the first frame at the end, no fully-empty listed frame. Exit 1 on any failure. Missing evidence is never PASS.
