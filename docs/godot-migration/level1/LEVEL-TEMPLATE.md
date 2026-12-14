# Level template (use this for Level 2)

A level is data plus a generator, not code.

1. **Spec first** (`LEVEL-SPEC.md` pattern): measured movement numbers, time budget, zone table, new element per zone, acceptance checks.
2. **Author in the generator** (`tools/gen-level.cjs`): helpers `ground, pitfloor, ledge, oneway, crumble, moving, bridge, spike, spring, thorn, extra, seed, cp, room`.
   Rooms are numbered by authoring order; `zone(name, palette)` marks a zone start. Output: `godot/levels/<name>.json`.
3. **Static checks run inside the generator** and fail the build: platforms inside the world, patrols and extras on ground, gaps within the jump limits
   (150 px, 230 px after the dash), recovery floor under teaching pits, no enemy near a respawn point, spikes get a clear jump arc and no enemy nearby.
4. **Bot proof**: `godot --headless --path godot --script res://tools/level_bot.gd -- --max-min=25` (options `--start-room=N`, `--debug`, `--trace`, `--frames-from=S`).
   It plays the real sim with input macros on saved copies of the state. WON means completable; per-room times give a pacing curve.
5. **Unit checks** for each new element in `godot/tests/run_tests.gd` (`_test_level`), then a mutation check (break the rule, see the check fail).
6. **Screenshots**: `-- --screenshot=<png> --scene-state=playing --at=<world x> --frames=40`, one per zone.
7. **Docs**: TEST-REPORT, LESSONS, ART-BRIEFS, CREDITS entry (rights UNKNOWN until confirmed).

Level 2 needs: a `LevelSim` subclass or extra element kinds, a new palette per zone, and a boss config in the JSON (`wake_x, min_x, max_x`).

## Round-2 elements (dream orbs, Heartbloom, sky beans, Spring Pool, beanstalk, Keeper, Sky Skyway)
All are plain level data written by `tools/gen-level.cjs` and played by `LevelSim`; the main path never needs them.

| JSON | Meaning | Sim behaviour |
|---|---|---|
| `checkpoints [[x,y]]` | dream orbs (centre sits `y+10`); `y < 400` marks a **sky orb** | ground orbs light when passed (in order); a sky orb lights only when touched (64 px). `orb_burst_t` counts down from 0.5 s, saved in `save_state` (`ob`) |
| `hearts [[x,y,hint]]` (36x36 box, top-left) | Heartbloom, exactly 2 | touch while hurt: heal +1 (capped at `max_health`), taken flag persists across death like seeds. At full health it is NOT consumed (never wasted), it only sparkles. Not dropped by enemies |
| `beans [[x,y,hint]]` (22x22) | 3 sky beans, own counter `beans_collected` | taken flags persist across death. HUD "Sky beans n/3" |
| `pool {x,y,w}` | Spring Pool standing zone on solid ground | with 3 beans, standing in it plants the stalk (no input); with fewer nothing happens (renderer shows "Need 3 sky beans (n/3)") |
| `stalk {x, grow, leaves [[x,y,48]]}` | stem centre, grow time (4 s), leaf tops | leaf `i` becomes solid at `grow_t >= 4 * (i+1) / n`; one-way, 96 px rise each, alternating sides. State `{stalk_planted, stalk_grow_t}` in `save_state` (`sk`) |
| `npc {x,y,name}` | the Keeper | within 220 px `keeper_line()` returns a line derived from state only (0..2 beans / 3 beans / growing / grown) |
| platform kind `cloud` | Sky Skyway platform (one-way) | gaps <= 150 px, rises <= 100 px, y 60-330 |

Authoring notes: place beans before the pool so nobody backtracks; keep every cloud out of reach of main-path surfaces (rise > 125 px) so the skyway is reachable only by the stalk; end the skyway with a drop-down over solid ground (no pit). A dash-only Heartbloom needs a landing 150-230 px beyond the nearest stair and more than 110 px above the ground.
Optional pixel sheets (props family, loaded only under `enable_pixel_art`, vector art otherwise): `dream_orb` (64x64, 6 cols, rows idle/lit/burst), `heartbloom` (48x48, idle 0-3, collect 4-9), `sky_bean` (32x32, 4), `spring_pool` (128x48, 6), `beanstalk` (96x96, stages 0-3, sway 4-7), `keeper` (64x64, idle 0-3, talk 4-7). None of them exist yet, so the sheet code paths are UNVERIFIED.
Bot: `level_bot.gd -- --sky [--start-room=N]` plays the sky route.
