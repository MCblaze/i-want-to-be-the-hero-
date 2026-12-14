# Parity audit: web vs Unity (2026-12-13, from repo contents; not a playtest)

| Area | Web build | Unity project |
|---|---|---|
| Last commit | 2026-09-17 | 2026-09-21 |
| Units | pixels, 1280x720, world 5100 px, gravity 2300 | Unity units (e.g. run 5.2, jump 10.6) |
| Core loop | Hero Spark -> dash unlock -> gate -> Mossback boss | Delivery candidate / 12-room route, palette and parallax pilot |
| Enemies / boss | 5 Thornlings, Mossback Guardian, 2 phases | Referenced in HeroPrototype, CandidateRoomGuidance, PrototypeUI (depth UNVERIFIED) |
| Movement | coyote, jump buffer, variable jump, dash | coyote .12, buffer .14, double jump, evade/dash, flip, wand + seed projectile |
| Animation | 56 poses, 3 characters, tested (`tests/animations.test.cjs`) | `PixelSpriteAnimator`, `AnimationArtImporter` |
| Audio | synthesized in-browser | 13 procedural WAVs plus mix director (listening acceptance pending) |
| Presentation | single backdrop | parallax strips, palette pilot, moving platforms, terrain tiles |
| Extras | tablet touch, gamepad, animation viewer | accessibility settings, dev labels |
| Tests | `tests/animations.test.cjs` | none found |

UNVERIFIED: whether Unity enemies and boss reach web parity; Unity Play Mode was not run here.

## Asset inventory (counts from the working tree)
- web/assets: 8 PNG (13 MB): logan, thornling, mossback-guardian, sunleaf-ruins plus animation sheets.
- unity/Assets: 48 PNG/WAV outside fonts. Sunleaf backgrounds, terrain, delivery props, palette/parallax, 20 WAV.
- docs: 42 MB including concept art (OpenAI-generated, not production assets) and audio manifests.
- Provenance (from CREDITS.md): project and AI-generated assets; final client-use rights NOT confirmed by the owner. Procedural audio is original; listening acceptance pending.

## Godot port status (2026-12-13, merged to main in PR 1)
Mechanics ported from the web build into `godot/` and checked by `godot/tests/run_tests.gd` (135 checks, 0 failures; mutation-checked: changing GRAVITY or a sound parameter makes it fail).

| Area | Status | Evidence |
|---|---|---|
| Movement, coyote, jump buffer, variable jump, dash | Ported, exact | 5 scenarios x up to 8000 frames, values within 1e-6 of the web build |
| Attack timing and hits, hazards, respawn, checkpoint, Hero Spark | Ported, exact | same traces |
| 5 Thornlings, Mossback Guardian (2 phases), win | Ported, exact | boss fight and win scenarios reach state `won` |
| 56 animation poses, clip selection and timing | Ported, exact (frame index each sample) | same traces + 30/60/120 Hz timing test |
| Sound | Ported by tone parameters (exact event list) | listening acceptance pending |
| Rendering, HUD, title and result screens | Ported, visually checked by screenshot | not pixel-diffed against the web build |
| Gamepad | Mapped (A/X/B, d-pad, stick) | not tested with hardware |
| Touch controls and on-screen pause button | Ported | 16 automated checks (mutation-checked) and a screenshot; not tried on a real touch device |
| Web export | Builds and runs in desktop Chrome (click-to-start, keyboard movement, viewer) | not tested on mobile or with browser audio; not hosted |
| Animation viewer | Ported (V on the title screen) | 17 automated checks (mutation-checked: rest time, frame cap, pause) and screenshots of Logan and the boss; layout is Godot UI, not the web page's CSS; touch devices get a title-screen button (tested by 2 checks) |
| Unity-only content (parallax, moving platforms, 12-room route, 13 WAVs, wand) | NOT ported | revamp/content decision |

## Level 1 revamp (December 2026)
The revamped level is NOT part of web parity: it is new content on the same player moves. `GameSim` changed only by a `world_width` variable (default equals the old constant), so the 5 golden-trace scenarios and all 170 original checks are unchanged. New behaviour is in `LevelSim` (12 new checks, 182 total). The old level remains reachable with `-- --legacy`.
