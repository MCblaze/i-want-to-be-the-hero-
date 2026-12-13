# I Want to Be the Hero: Godot 4.8 port

Pinned engine: Godot 4.8-stable (see `../docs/godot-migration/GODOT-PIN.md`). Not the .NET build. Assets are the web build's art; rights are UNKNOWN (see `../CREDITS.md`).

## Run
`Godot_v4.8-stable_win64.exe --path godot` (first run imports assets). Controls as in the web build: A/D or arrows, Space/W/Up jump, J/X attack, Shift/K dash, Esc pause, R restart, Enter/Space start. Gamepad: A jump, X attack, B dash, d-pad or left stick.

## Test
`Godot_v4.8-stable_win64_console.exe --headless --path godot --import` (once), then
`Godot_v4.8-stable_win64_console.exe --headless --path godot --script res://tests/run_tests.gd` (exit code 0 = pass).
The parity tests replay 5 scripted/fuzzed scenarios and compare player, enemy and boss state, animation frames and sound events with traces recorded from the web build's real `web/game.js`. Regenerate the traces with `node tools/gen-parity-trace.cjs`.

## CI
`.github/workflows/godot-tests.yml` runs on pull requests that touch `godot/`, `web/game.js`, `web/animations.js` or the trace generator (and on manual dispatch). Job `godot-tests` downloads Godot 4.8-stable for Linux, checks its SHA-256, imports the project and runs the suite (fails unless the log says `0 failures`). Job `web-golden-traces` runs the web animation tests, regenerates the golden traces from the real web build and fails if they differ from the committed ones. First run on PR 1: both passed.

## Layout
- `scripts/game_sim.gd`: deterministic 60 Hz game logic (port of `web/game.js`). No drawing or audio.
- `scripts/hero_anim.gd`: animation clip player (port of `web/animations.js`).
- `scripts/main.gd`: input, drawing, screens; `scripts/sfx.gd`: synthesized tones.
- `assets/`: sprite sheets, `manifest.json` (regions, pivots, clips), background.
- Screenshot for review: `... --path godot --resolution 1280x720 -- --screenshot=<file.png> --scene-state=title|playing|spark|boss|won --frames=90`.

## Not ported yet / not verified
- Tablet touch controls and the on-screen pause button (the Esc key pauses).
- Web fallback sprites (used only when a sheet fails to load) and the animation viewer page.
- Font is Godot's default, not Trebuchet MS/Impact, so text metrics differ slightly from the web.
- Sound is synthesized to match the web tone parameters (verified by parameter, not by ear). Listening acceptance is pending.
- Camera follow and screen shake are ported but not covered by parity traces (only gameplay state is).
- Not play-tested by a human in the editor window. Screenshots were rendered via the CLI hook above.
- No web export: needs 4.8 export templates (not downloaded).
