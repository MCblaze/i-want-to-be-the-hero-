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
