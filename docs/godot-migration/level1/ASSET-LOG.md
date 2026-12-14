# Level 1 asset log

Nothing third-party has been downloaded or added to the game. Rights for all existing art stay UNKNOWN (see CREDITS.md).

## Candidates found by search (2026-12-13), NOT downloaded, NOT approved

Licences below come from the search listing only (UNVERIFIED until the licence file in each download is read).

| Candidate | Source | Licence (listing) | Fit for the game |
|---|---|---|---|
| Tiny Creatures (180 sprites, 100+ monsters, 50+ animals, 16x16) | OpenGameArt, Clint Bellanger with Kenney | CC0 1.0 | Many creatures, but 16x16 is far lower resolution than Logan; would need scaling, style clash likely |
| Tiny RPG - Forest (tileset, Treant and Mole enemies, 16x16) | OpenGameArt, ansimuz | public domain per author | Forest mood fits; low resolution |
| Forest Animals Sprite Sheet (wolf, bear, rats, boar) | OpenGameArt, Vomdrache | CC0 (a licence question was raised in comments; check) | Animals, not dream creatures |
| Pixel Platformer (tiles, items, enemies) | itch.io, Kenney | CC0 | Clean, but flat 18x18 style |
| Platformer Pack Redux (360 assets) | kenney.nl | CC0 | Vector-like style, clashes with the painted pixel background |

Honest assessment: every free pack found is much lower resolution or a different style than Logan and the painted background, so a mix
will look inconsistent. The code-drawn creatures remain the default until the Creative Director approves a specific download, or runs
the Codex briefs 1-3 in ART-BRIEFS.md for matching art.

## Downloads
None. Each download needs the Creative Director's approval of file name, source and size first; each goes into its own new folder
under `godot/assets/third_party/<pack>/`, is treated as untrusted, and its licence file is read before use.

## Draft pixel-art sheets (2026-12-14), authored procedurally by Claude workers
No external source, no download, no image-generation service. Rights UNKNOWN until the Creative Director confirms. Drafts: they are NOT wired into the game yet,
NOT approved. 27 sheets validated by `tools/validate-sheet.cjs` (palette, hard alpha, grid, frame counts): terrain 8, props 5, creatures 3, vfx 5, hud 6.
Generators: `godot/tools/pixelart/<family>.gd`; outputs and `_preview.png` per family in `godot/assets/pixelart/<family>/`.
Known weak spots (from my review of the previews): jump ring thin, dust muddy brown, pup legs stubby and guard pose too like walking, diver front-on,
marshmallow reads as a dome, lantern flame small, crumble falling-chunks single frame, boss-plate crest clipped, broken-heart shards plain.
Deviations from spec: 32 px cells for heart and seed icon, bridge cell 64x48 (validator wants multiples of 16).
Not yet checked: fit with hitboxes, look next to the painted Thornling and background, in-engine pivots and fps.
