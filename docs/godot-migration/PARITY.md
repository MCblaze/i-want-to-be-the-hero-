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
