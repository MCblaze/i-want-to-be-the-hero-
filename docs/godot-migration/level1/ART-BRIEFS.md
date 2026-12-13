# Level 1 art briefs (for you to run in Codex)

Status: PROPOSED. Nothing here was generated. Why: `npm run release:readiness` in the studio repo returned BLOCKED and the cost of image
generation is UNKNOWN, so the studio rules say stop before a paid or cost-unknown call. The level is built with drawn shapes plus the existing
approved sprites, so these briefs are an upgrade path, not a dependency.

Rules for every brief: prompts hold art direction only (no project, person or account details). Save each output in its own new folder, treat it as
untrusted, record tool + date + prompt in CREDITS.md, rights UNKNOWN until you confirm. Look: mossy charcoal-green stone, lime moss, bronze/gold
leaf accents, upper-left light, transparent background (RGBA), pixel-art style matching the existing Sunleaf ruins, 1280x720 game.

| # | Asset | Size | What the game currently draws instead |
|---|---|---|---|
| 1 | Seed-spitter enemy sheet: idle, telegraph (mouth glows), spit; 4 frames each, facing right | 4x3 grid, 96 px cells | purple blob with a glowing mouth |
| 2 | Diver enemy sheet: hang, tell (shakes), drop, rest; 4 frames | 4x2 grid, 96 px cells | green orb on a thread |
| 3 | Shield pup enemy sheet: walk (6 frames), guard-block flash (2) | 4x2 grid, 96 px cells | olive body with a plank shield |
| 4 | Crumbling platform, 3 states (whole, cracked, falling chunks), 120x24 each | strip | brown slab with a crack |
| 5 | Moving rune platform, glowing teal rune, 110x28 | single | green slab with a glow |
| 6 | Bounce flower (spring), idle and squashed | 2 frames, 80x40 | pink circle on a stem |
| 7 | Collapsing wooden bridge section with rope rail, 133x40 | single, tileable | brown plank |
| 8 | Hero Seed (collectible): golden seed crystal with glow | 32x32 | gold diamond |
| 9 | Zone parallax plates, 6 zones x 3 layers (far ruins, mid trees, near fog), seamless horizontally | 2560x720 each | one background image plus flat shapes |
| 10 | Foreground foliage strips, top and bottom edge, seamless | 2560x180 | dark polygons |

Integration note: each approved sheet goes through the existing sheet/manifest path (`godot/assets/animations/manifest.json`) for characters,
and `LevelRenderer` for props. Ask for a new check in `run_tests.gd` per new sheet (frame count, region bounds).

## Polish pass additions (Logan, 2026-12-13): run these in Codex yourself

These replace sheet art that the Creative Director flagged. Same rules as above: art direction only in the prompt, rights UNKNOWN until you
confirm, record tool + date + prompt in CREDITS.md. Keep Logan identical to `godot/assets/animations/logan-animations.png`
(same outfit, proportions, outline weight and palette); supply a reference crop of one existing idle frame to Codex.

| # | Asset | Size | Why |
|---|---|---|---|
| 11 | **Idle facing the viewer** (fourth wall): 4 frames, 1 loop. Logan turns to face the camera (front or three-quarter), eyes looking straight out, soft smile; frame 2 a blink, frame 3 a small wave or thumbs-up, frame 4 back to the smile. Transparent background. | 4 frames, same cell size as the current sheet | Idle currently shows only side-view frames; the game falls back to the victory wave after 3 s |
| 12 | **Cleaner run cycle**: 6 frames. One arm swings forward while the other swings back (opposite to the legs); no two fists in front. Contact and passing poses clear, loop seamless. | 6 frames | The current run frames show both fists forward, which reads as strange |
| 13 | **Longer sword swing**: 5 frames. Wind-up, fast cut, full-extension frame with the blade reaching about 1.6x the old length, follow-through, recover. Leave the crescent trail out; the game draws it. | 5 frames | Sword reach was increased to 110 px in the new level; the art should match |

Suggested prompt skeleton (art direction only): "Pixel-art sprite sheet, side-scroller hero in a green hooded tunic, same character as the
reference, transparent background, consistent outline and palette, <the row description above>, evenly spaced frames in one row."

Integration: add the sheet rows to `godot/assets/animations/manifest.json` (frame rects and pivots), then switch `main.gd` idle
(`idle_t > 3.0`) to the new "idle-front" clip and `run`/`attack` to the new rows. Add run_tests checks for frame count and region bounds.
