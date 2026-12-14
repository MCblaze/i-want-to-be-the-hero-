# Level 1 revamp test report

Status: DRAFT. Only what was run is listed. Missing evidence is not a pass.

## Verified by checks (headless, Godot 4.8-stable)
- Suite: 182 checks, 0 failures (170 original parity checks plus 12 new level checks). Command: `godot --headless --path godot --script res://tests/run_tests.gd`.
- New checks: level size and zones, moving platform carries its rider, crumble falls and returns, spring rises over 200 px with the jump key released, one-way ledge, save/load replays identically.
- Mutation checks (rule deliberately broken, check must fail): weak spring, crumble that never falls, platforms that do not carry: 3 of 3 caught.
- Generator static checks pass (`node tools/gen-level.cjs`): geometry limits, respawn points safe, spikes fair.

## Playtest bot (lower bound on play time, not a human)
| Run | Level state | Result | Time | Deaths | Seeds | Notes |
|---|---|---|---|---|---|---|
| 1 | 37 rooms, before spring fix | WON | 201 s | 9 | 7/11 | |
| 2 | after spring fix | WON | 294 s | 32 | 6/11 | 29 of 32 deaths in rooms 19-20 and 30 (hard moving-platform pits) |
| 3 | rooms 20 and 30 softened (recovery floor, gentler lift) | WON | 198 s | 5 | 6/11 | deaths spread out (rooms 13, 22, 30 x2, 35); no room above 2 |

The bot does not explore, hesitate or read the screen. A person will take longer, but whether play time reaches the 15 minute target is UNVERIFIED.

## Not verified (needs the Creative Director)
Feel, difficulty, sound, fun, real play time, real-tablet touch, web export in a browser for the new level, art quality. Per-zone screenshots were checked by eye for 4 spots only (rooms 0, about 9, about 15, about 21). Asset rights are UNKNOWN (CREDITS.md). No Codex image generation was run (release readiness BLOCKED, cost UNKNOWN).

## Polish pass verification (2026-12-13)
- Godot suite: 187 checks, 0 failures (5 new: crumble jump-through, reach 110 vs 70 px, layered sound deterministic with echo tail, looping ambient, ring/spiral effects).
- Screenshots reviewed by eye: Trailhead, Ruin Crossing (spitter, pup, marshmallow, lantern, thorn crystals), Canopy (diver), Guardian Court, plus the new HUD (hearts, dash ring, mini progress path, seeds plate, zone banner).
- NOT verified: how it feels to play, sound quality (nobody has listened), difficulty with the longer sword, the real play time (the bot is a lower bound), touch on a tablet, the web export of the new level.
- Third-party art: none added. Candidates are listed in ASSET-LOG.md, not downloaded. Rights remain UNKNOWN.
- Bot after the polish pass: WON, 190 s (3.2 min, a lower bound), 4 deaths, 7/11 seeds. An earlier rerun was STUCK at x=44382: a pit floor with a solid crumble platform 64 px overhead and a 70 px wall, so nobody could climb out. Fix: crumbles can be jumped up through, the last crumble in that room is higher, and the generator now fails if both ends of a pit floor lack head room. A real player could have hit this trap too.

## Scroll-invariance check (2026-12-14)
Defect F1: grass, flowers, pebbles and brick joints were hashed from screen x, so they reshuffled while the camera scrolled.
Tool: `godot/tools/scroll_diff.gd` compares two screenshots taken at camera positions a few pixels apart (`--at=2000` and `--at=2007`, 120 frames each) and measures the mismatch on grass-coloured pixels after the best horizontal shift. Pass is under 3 percent.
Result: old renderer 29.3% mismatch (FAIL, shimmer confirmed); fixed renderer (world-anchored hashing, whole-pixel sway, sim time) 1.2% (PASS). It needs a display, so it is a local dev check, not part of CI. Still UNVERIFIED: how the grass looks in live motion to a human eye.

## Pixel-art sheets wired behind a switch (draft)
- `godot/scripts/tile_sheet.gd` slices a sheet by its manifest and draws whole pixels at 1:1 (nine-patch and world-anchored tiling included).
- `LevelRenderer.enable_pixel_art(true)` swaps in: ground lip + earth + grass sway, ledges, one-way planks, crumble, bridge, rune platform,
  marshmallow, lantern, Hero Seed, thorn crystals, hearts, seed icon, HUD frame. Off by default; `-- --pixel` or F9 turns it on. A sheet that fails to load keeps the vector art.
- NOT yet wired: creatures (spitter, diver, pup), VFX sheets, dash ring, boss plate, buttons, flowers.
- Suite: 193 checks, 0 failures (6 new for the loader and the switch). Sim code untouched, so parity and bot results are unchanged (bot NOT re-run after this commit).
- scroll_diff: INCONCLUSIVE for pixel mode. At --at=2000/2007 both modes give shift 0 (camera did not differ), 3.6% vector vs 4.7% pixel from animated actors; at 6000/6030 both fail (56% vector, 78% pixel) because
  the strip crosses pit geometry. Tile choice is world-anchored by construction (hash of platform world x), but a clean measurement is still owed.
- Seen by eye: ground reads as bricks with a grass lip, planks and thorns look pixel-art; hearts are small, lantern thin, seed edge-on frame thin, marshmallow still a dome. Judgement is the Creative Director's.

## Round 2: dream orbs, Heartbloom, sky beans, Spring Pool, beanstalk, Keeper, Sky Skyway (2026-12-14)
Evidence run on branch `feat/round2-game`. Only what was run is listed.
- Godot suite: 240 checks, 0 failures (193 original, one edited: seeds are now 11 + 5 sky seeds = 16; 47 new). `game_sim.gd` is untouched and the 5 golden parity traces still compare identically.
- New checks cover: orb burst timer set on touch, counts down, saved/restored; sky orb lights only on touch; rising chime + ring/spiral particles; Heartbloom heals +1, capped at max health, persists across respawn, is NOT consumed at full health (chosen so it is never wasted) and can be taken later when hurt; bean pickup, own counter, persistence across death; pool dormant with 0-2 beans, plants with 3 (no input), splash particles/sounds; growth timeline (leaf i solid at 4 s x (i+1)/5, none at 0.5 s, 1 at 0.85 s, 5 after 4 s); a leaf that has not grown lets the hero fall through, a grown leaf holds; leaves and clouds are one-way; stalk survives death; the hero climbs ground -> 5 leaves -> first cloud with normal jumps (brute force over walk/jump/steer patterns); Keeper line for each state and the 220 px range; bubble wrapping at 34 characters; exact save/load round trip of beans, hearts, orb timers, growing stalk.
- Mutation check: a leaf moved 60 px higher made the climb check fail (caught).
- Generator static checks (`node tools/gen-level.cjs`) pass, including the new ones: 3 beans in jump reach of main-path surfaces and before the pool; pool on one solid ground slab with no pit, patrol, extra or spike near; every stalk leaf rise <= 100 px (96 used), leaves 48 px, alternating, y 60-560; clouds y 60-330, every skyway gap <= 150 px and rise <= 100 px; no cloud reachable from any main-path surface (rise > 125 px), so the skyway is reachable only by the stalk; exit cloud over continuous ground with no pit; sky orb sits on a cloud; Heartbloom 1 landing has no standing surface within 150 px and 110 px rise (dash needed), has a dash-start surface 150-230 px away (190 used), more than 100 px wide, solid ground below; Heartbloom 2 needs a precision jump (gap 148, cloud 80 px wide). Existing checks (pit head room, spikes, respawns) still pass.
- Playtest bot, normal run (`level_bot.gd -- --max-min=25 --quiet`): `BOT RESULT: WON`, 194.1 s game time (about 4.5 min of wall clock), 4 deaths, unchanged route.
- Playtest bot, `--sky`: from the real start, `BOT SKY RESULT: WON` (131.7 s game time, 3/3 beans collected by the bot, planted, climbed 5 leaves and 20 clouds, dropped to the main path, 8 sky seeds, 1 death). From room 9 (`--start-room=9`): WON in 99.3 s, 7 sky seeds, took Heartbloom 2. The bot used normal inputs only (no dash on the skyway). During tuning two runs used `--give-beans` (marked in their output); the reported runs did not. The bot did not touch the sky orb in either run, so the sky orb lighting in play is covered by the unit check only.
- Screenshots reviewed by eye: Spring Pool with the dormant prompt "Need 3 sky beans (0/3)", the Keeper with its speech bubble, a dream orb during its burst, the planted stalk with five leaves, the Heartbloom on its island (after the Spark), clouds and Heartbloom 2 on the skyway, the "Sky beans n/3" HUD chip.
- NOT verified: all six optional pixel sheets (`dream_orb`, `heartbloom`, `sky_bean`, `spring_pool`, `beanstalk`, `keeper`) do not exist yet, so the sheet code paths (frame layout, `beanstalk` tiling and flip, pool anchor, keeper facing) are UNVERIFIED; how the Keeper, orb and skyway look and feel in motion; sound of the new chimes (nobody has listened); difficulty of the narrow-cloud Heartbloom and the dash island for a human; touch controls on the skyway; web export. The brief asked for the skyway to join "room 17 or 18"; the generator's rooms are numbered by authoring order, so the Canopy is actual rooms 18-25 and the exit is in actual room 22 (labelled 17 in the generator).
- Design notes: ground dream orbs light in order as the hero passes them (unchanged logic); the sky orb is touch-lit (64 px) so running under it on the ground cannot light it. Respawn after the sky orb is on the skyway. The patrol of the shield pup in the room before the pool was shortened (850-1100) so the pool and the Keeper are not next to it. Respawn restores full health, so a Heartbloom matters only within one life.
