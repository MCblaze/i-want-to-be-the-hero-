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
