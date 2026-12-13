# Level 1 spec: Sunleaf Ruins, about 15 minutes (PROPOSED, awaiting the Creative Director)

Status tags: APPROVED = explicitly approved by the Creative Director; DERIVED = follows from an approved item; PROPOSED = this document's recommendation; UNKNOWN = unresolved.

## Brief
- APPROVED (2026-12-13): revamp level 1 to about 15 minutes, more interesting, same player moves, new elements and enemies allowed, best-in-class visuals using research; document for Level 2.
- APPROVED: setting stays Sunleaf Ruins (approved concept art and the 12-room plan). DERIVED.
- UNKNOWN: real first-time play time (needs the Creative Director's play-test). The bot measures only a lower bound.

## Measured movement (godot/tools/measure_sim.gd, real GameSim, 2026-12-13)
| Move | Measured | Design limit used |
|---|---|---|
| Run | 285 px/s (263 px in the first second) | rooms are 1280 px = about 4.5 s of pure running |
| Full jump | rise 137 px, 200 px far, 0.70 s in the air | required gap at most 150 px (75% of max), required rise at most 110 px |
| Short hop | rise 76 px | |
| Dash (needs Hero Spark) | about 226 px in 20 frames, 0.65 s cooldown | required dash gap at most 230 px, only after Spark |
| Running jump + air dash | about 294 px far | |
| Double jump | NOT in this port (Spark gives the dash, not a second jump) | the old 12-room plan assumed a double jump; do not use it |

## Time budget (DERIVED from the measurements)
15 min = 900 s. A room is one screen (1280 px). Pure running takes 4.5 s per room, so 26 rooms is about 2 min of running; the rest is fighting, platforming retries, reading, secrets and the set pieces. Target about 33 s per room for a careful first-time player; the bot will take roughly 12-18 s per room.
World size: 26 rooms x 1280 px = 33,280 px (the parity level is 5,100 px). Ground line y=620, screen 1280x720.
Split: traversal and exploring 55%, fights 30%, deaths and retries 10%, set pieces 5%.

## Zones (PROPOSED). One concept, one new idea, a checkpoint at the end of each pair of rooms
| Zone | Rooms | Concept | New idea (at most one) | Teach / practice / combine |
|---|---|---|---|---|
| 1 Trailhead | 1-4 | Sunlit forest path into the ruins; the gentle intro (R6) | none: run, jump, attack, Thornlings | flat floor; one Thornling; low ledges; first small gap |
| 2 Broken Approach | 5-8 | A crumbling stone road with gaps | crumbling platforms | safe teach over a floor; practice chain; combine with a patrol |
| 3 Ruin Crossing | 9-13 | A flooded colonnade, upper and lower routes | springs (bounce flowers) and one-way ledges | spring over a pit; upper secret route; seed-spitter intro |
| 4 Canopy | 14-18 | Treetop bridges in wind and light | moving platforms; the diver enemy | ride a platform over a floor; two-platform transfer; collapsing-bridge set piece in room 17 |
| 5 Hero Spark Shrine | 19-22 | A quiet shrine, a vista, the reward | Hero Spark (dash) is taught here | the Spark is collected in room 20; dash gaps only after it; practice room, then combined room |
| 6 Guardian Court | 23-26 | Approach, anticipation, the Mossback Guardian | none (nothing new during the boss) | rooms 23-24 are a mastery run of everything, room 25 a calm threshold with a checkpoint, room 26 is the arena |

## New elements (no new player moves)
| Element | Rule | Safety rule |
|---|---|---|
| Crumbling platform | stands 0.5 s after the player lands, falls, returns after 3 s | always over a floor or a checkpoint-safe drop at most one jump high |
| Spring (bounce flower) | launches the player up about 240 px (a controlled rise, no extra input) | landing area at least 200 px wide |
| One-way ledge | the player jumps up through it and stands on it; hold nothing to drop | |
| Moving platform | horizontal or vertical sine path, carries the player | floor or recovery ledge below the whole path (Unity plan rule) |
| Collapsing bridge (set piece) | sections fall behind the player on a timer while a Thornling wave runs in | gentle timer, checkpoint before it, lethal part is only the pit |
| Secret room (2-3) | reached by the zone's new element, holds a collectible (Hero Seed) | visible hint (a glint or a gap in the wall) |
| Seed-spitter | stationary, shoots a slow seed every 2.2 s in a straight line, 1 hit to kill | telegraph 0.5 s |
| Diver | hangs from foliage, drops when the player is below, then returns | telegraph 0.4 s |
| Shield pup | Thornling with a front guard; attack from behind or after it turns | the guard gap is visible |

New enemies are built from rules the sim already has (contact damage, patrol, 1-3 hits, knockback), written as separate code so the parity level keeps passing.

## Geometry rules (DERIVED from the measurements and the Unity plan)
- Required gap at most 150 px; required rise at most 110 px; landings at least 160 px wide; recovery floor under every new mechanic.
- No required wall or ceiling that blocks the jump arc (clearance at least 150 px above standing surfaces).
- No required use of a move the player has not yet learned (dash only after room 20).
- Enemies never stand on a mandatory takeoff edge. Nothing new in the boss room.
- Checkpoints in rooms 2, 4, 6, 8, ... and always before set pieces and the boss; progress is monotonic.

## Visual direction (PROPOSED; characters keep their approved art)
5 parallax layers (far sky/mountains, mid ruins, near trees, mist, near-foreground foliage), light shafts, a lit path, zone colour grading (dawn gold, mist green, shaded blue, warm shrine gold, storm amber), drifting leaves and motes, stone terrain skinned from sliced art with moss caps, glowing interactive elements, a cleaner HUD with a collectible counter and a zone name banner. All art derived or generated is draft with rights UNKNOWN (CREDITS.md).

## Acceptance checks (QA Gate evidence is produced by tests, not by this document)
1. Every required jump is reachable by the real sim (reachability bot). 2. A full-run bot reaches and defeats the boss without a soft lock. 3. Parity suite unchanged (170+ checks, 0 failures). 4. New element unit checks pass and are mutation-checked. 5. Fuzz runs finish with no crash, no fall through the floor, no stuck state. 6. Screenshots of every zone reviewed. 7. The Creative Director plays it and decides about feel and length.
