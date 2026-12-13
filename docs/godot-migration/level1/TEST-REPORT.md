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
