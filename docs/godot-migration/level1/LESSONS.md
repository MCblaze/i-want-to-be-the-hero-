# Lessons from the Level 1 revamp

- **Measure before designing.** Real sim numbers (run 285 px/s, full jump 137 px up, 200 px across, dash about 226 px) turned "make it longer" into
  concrete gap and rise limits, and the generator now enforces them.
- **Keep parity code untouched.** The only edit to `GameSim` is a `world_width` variable. Everything new lives in `LevelSim`, so the 170 parity checks never moved.
- **A bot finds fairness bugs fast, but fix the bot first.** Early "stuck" reports were bot flaws (running off ledges because its lookahead ended before the fall killed it,
  macros that were too short). After fixing those, real level faults showed: a diver at a respawn point, a spike under a ledge, a Thornling parked on a landing,
  a Spark pickup too high for a plain run, a gap that needed a dash before the Spark.
- **Respawn points need their own rules.** Five of the first deaths loops were respawns beside an enemy.
- **Repeat deaths need variation.** The bot adds timing noise after repeated deaths at one spot, like a person changing approach.
- **Springs must not depend on the jump key.** The parent cuts rising jumps when jump is released; `LevelSim.spring_hold` keeps the bounce.
- **Bot time is a lower bound.** The bot finished in about 3.4 minutes. Real play time is UNVERIFIED and likely shorter than 15 minutes; judge it in a play-test,
  then add rooms, fights or secrets rather than stretching distances.
- **Process:** one change, one bot run, read the death positions, repeat. Handoff after each milestone kept long sessions recoverable.

## For Level 2
Start from `LEVEL-TEMPLATE.md`. Candidates: double-jump or dash upgrade gating, secret rooms with a map, a mid-level mini-boss, more varied pacing (calm rooms between fights), and real art from `ART-BRIEFS.md`.

## Polish pass lessons (2026-12-13)
- Flat translucent silhouettes in the background read as "shadow columns and doors". Depth should come from the painted background itself drawn twice at two speeds, never from invented shapes.
- Grass drawn as separate triangles at a fixed step reads as a dotted line. Draw one continuous wavy strip (dark rim, moss body, bright edge) first, then add blades on top.
- Checkpoint flags and spring flowers meant nothing to the player. Use objects with an obvious purpose: a lantern that lights, a big soft marshmallow that squashes.
- Animation clips authored for fast sprites look frantic at 285 px/s: slow the clip, not the movement. Keep the sim untouched and change only the animation clock.
- Editing GDScript with a script that opens files without `encoding="utf-8"` on Windows can write a stray non-UTF-8 byte; the game then fails to compile while the headless tests (which do not load the renderer) still pass. Always take a screenshot after a renderer edit.
- Layered sound lives in `Sfx.synth_rich`, outside the sim, so the sound-event parity checks are untouched.
- A pit with a recovery floor needs head room at one end: solid platforms overhead can make it an inescapable trap. The bot found it only after the polish pass changed its path; the generator now checks it.
