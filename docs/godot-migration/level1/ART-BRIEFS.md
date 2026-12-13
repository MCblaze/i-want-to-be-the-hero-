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
