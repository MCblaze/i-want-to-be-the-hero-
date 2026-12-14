# I Want to Be the Hero: Godot 4.8 port

Pinned engine: Godot 4.8-stable (see `../docs/godot-migration/GODOT-PIN.md`). Not the .NET build. Assets are the web build's art; rights are UNKNOWN (see `../CREDITS.md`).

## Run
`Godot_v4.8-stable_win64.exe --path godot` (first run imports assets). Controls as in the web build: A/D or arrows, Space/W/Up jump, J/X attack, Shift/K dash, Esc pause, R restart, Enter/Space start. Gamepad: A jump, X attack, B dash, d-pad or left stick.

## Test
Test runner choice: the plain headless GDScript runner is kept. It needs no add-on, ran unchanged on Godot 4.8 locally and in CI, and the 4.8 support of gdUnit4 (dev build only) and GUT (nothing past 4.7.x) is unconfirmed. Neither is adopted; adopting one would need the Creative Director's approval.
`Godot_v4.8-stable_win64_console.exe --headless --path godot --import` (once), then
`Godot_v4.8-stable_win64_console.exe --headless --path godot --script res://tests/run_tests.gd` (exit code 0 = pass).
The parity tests replay 5 scripted/fuzzed scenarios and compare player, enemy and boss state, animation frames and sound events with traces recorded from the web build's real `web/game.js`. Regenerate the traces with `node tools/gen-parity-trace.cjs`.

## Level 1 (revamped)
The game now starts the data-driven Sunleaf level (`godot/levels/sunleaf_1.json`, 37 rooms, 47,360 px, six zones). `-- --legacy` plays the original 5,100 px level (the parity fixture).
- Generate: `node tools/gen-level.cjs` (also runs the static fairness checks).
- Playtest bot: `godot --headless --path godot --script res://tools/level_bot.gd -- --max-min=25` (`--start-room=N`, `--debug`, `--trace`). Prints WON/STUCK and per-room times; a lower bound on play time.
- Screenshot a spot: `-- --screenshot=out.png --scene-state=playing --at=<world x> --frames=40`.
- Docs: `docs/godot-migration/level1/` (RESEARCH, LEVEL-SPEC, ART-BRIEFS, TEST-REPORT, LESSONS, LEVEL-TEMPLATE).

## Animation viewer
`scenes/viewer.tscn` + `scripts/anim_viewer.gd` port `web/animation-preview.*`: every clip of Logan, Thornling or the Mossback Guardian plays in its own card (loop/action badge, note), with Pause/Play, Flip and ¼×/½×/1×/2× speed. A finished action clip holds its last pose for 0.55 s, then restarts, as on the web page. Open it from the title screen with V (Esc or the Back button returns), or run it directly: `Godot_v4.8-stable_win64.exe --path godot res://scenes/viewer.tscn`. On touch devices the title screen also shows an "Animation viewer" button. Screenshot hook: `-- --character=<id> --screenshot=<path>`.

## Touch controls
`scripts/touch_controls.gd` ports the web build's on-screen buttons (left, right, dash, hit, jump) and the pause button, laid out in the 1280x720 viewport like the web CSS. They press the same InputMap actions as the keyboard, support several fingers at once, and release when play ends. They show when the device reports a touchscreen or after the first touch; `-- --touch` forces them on a desktop. The title/result panel button can be tapped or clicked. Portrait windows show the web build's "turn your tablet sideways" notice. The project turns off touch/mouse emulation so one tap is never counted twice.

## Web export
Needs the 4.8-stable export templates (Web only is enough; see `docs/godot-migration/GODOT-PIN.md`). Preset `Web` in `export_presets.cfg` is single-threaded, so it does not need special server headers. Build:
`Godot_v4.8-stable_win64_console.exe --headless --path godot --export-release Web build/web/index.html`, then serve `godot/build/web/` over http (opening the file directly will not work). `godot/build/` is git-ignored. Size: about 7 MB game package plus a 32 MB engine file. CI does not build it (the templates are about 1.3 GB).

## CI
`.github/workflows/godot-tests.yml` runs on pull requests that touch `godot/`, `web/game.js`, `web/animations.js` or the trace generator (and on manual dispatch). Job `godot-tests` downloads Godot 4.8-stable for Linux, checks its SHA-256, imports the project and runs the suite (fails unless the log says `0 failures`). Job `web-golden-traces` runs the web animation tests, regenerates the golden traces from the real web build and fails if they differ from the committed ones. First run on PR 1: both passed.

## Layout
- `scripts/game_sim.gd`: deterministic 60 Hz game logic (port of `web/game.js`). No drawing or audio.
- `scripts/hero_anim.gd`: animation clip player (port of `web/animations.js`).
- `scripts/main.gd`: input, drawing, screens; `scripts/sfx.gd`: synthesized tones.
- `assets/`: sprite sheets, `manifest.json` (regions, pivots, clips), background.
- Screenshot for review: `... --path godot --resolution 1280x720 -- --screenshot=<file.png> --scene-state=title|playing|spark|boss|won --frames=90`.

## Not ported yet / not verified
- Touch controls (and the title screen's Animation viewer button) are ported (see below) but have only been exercised by automated tests and desktop screenshots, not on a real touch device.
- Web fallback sprites (used only when a sheet fails to load).
- Font is Godot's default, not Trebuchet MS/Impact, so text metrics differ slightly from the web.
- Sound is synthesized to match the web tone parameters (verified by parameter, not by ear). Listening acceptance is pending.
- Camera follow and screen shake are ported but not covered by parity traces (only gameplay state is).
- Not play-tested by a human in the editor window. Screenshots were rendered via the CLI hook above.
- Web export builds and runs in desktop Chrome: click-to-start, keyboard movement (checked by the hero reaching and being hurt by a Thornling), and the viewer (V) all work, with no console errors. Not tested on a phone/tablet or with audio in the browser (unheard). Not hosted anywhere.
