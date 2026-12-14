# Credits and asset provenance

## Project

**I Want to Be the Hero** — MCblaze

## Current project assets

- Logan, Thornling, Mossback Guardian and Sunleaf Ruins raster sources are project assets tracked in this repository. Their final client-use rights and provenance must be confirmed by the project owner before external release.
- Text rendering includes Unity TextMesh Pro Essential Resources and Liberation Sans under the SIL Open Font License. The bundled license is at `unity/Assets/TextMesh Pro/Fonts/LiberationSans - OFL.txt`.
- Unity packages retain their own notices and licenses.

## AI-assisted concept work

The terrain and environment prop sheets under `docs/concept-art/client-ready-audit/` were generated with OpenAI image generation on 15 September 2026 as art-direction concepts. They are not integrated production assets. Before client release, selected work must be converted to clean source assets, reviewed for visual consistency and accepted by the project owner.

## Integrated production sources — September 2026

- Six Sunleaf zone backgrounds, StaticMossyLedge, MovingTealPlatform, the Sunleaf UI panel and ThornHazard were generated with OpenAI image generation for this project. Original PNGs remain in Unity; native sprite crops preserve their source textures. The thorn cluster was generated on 16 September and corrected to genuine transparency before import. Visual direction and validation are recorded in `docs/PLAYTEST-2026-09-16.md`.
- Thirteen deterministic music/SFX WAVs were authored through the project's original procedural generator. Source, manifest, hashes and technical checks are in `docs/audio/sunleaf-procedural/`. Listening and final mix acceptance remain pending.
- `ProgressionProps.png` was generated with OpenAI image generation on 16 September 2026 for the checkpoint lantern and Hero Seed crystal. Its native Unity sprite crops preserve the original RGBA sheet. Visual direction and alpha validation are recorded in the playtest document.

## Release requirement

Every music track, sound effect, font, image, animation and third-party package included in the client build must have an attributable source and release-compatible license recorded here. Unknown provenance blocks external delivery.

### Sunleaf delivery props — 16 September 2026
Original AI-generated sources using Codex built-in image generation: SunleafRuneBarrier.png, SwordTarget.png, WandTarget.png under Assets/Art/Sunleaf/DeliveryGenerated. Art direction: orthographic mossy charcoal-green stone, lime moss, bronze/gold leaf rune, upper-left light, transparent RGBA; slender magical barrier and square weapon-emblem plaques. WandTarget is an edit of SwordTarget preserving the frame and replacing the sword/disk with a teal Sunseed-wand emblem. Original source files retained; Unity uses native Sprite crops. These assets are not a claim of final client approval.

### Logan wand and audio finish — 17 September 2026
Logan-wand.png is original AI-assisted production artwork generated with OpenAI image generation using the existing project character as reference. Sixteen individually bounded frames preserve the transparent source. Dedicated hurt/victory/dash poses remain provisional. Seven original procedural WAVs and reproducible generator, manifest and technical checks are retained in docs/audio/sunleaf-finish. These sources are integrated but do not constitute client art or listening approval.

### Level 1 revamp — December 2026
The revamped Sunleaf level (`godot/levels/sunleaf_1.json`, `godot/scripts/level_renderer.gd`) uses no new image files. Terrain, props, the three new enemies, light shafts, mist and foliage are drawn from code primitives over the existing `sunleaf-ruins.png` background; characters use the existing sprites. Rights of the underlying existing art remain UNKNOWN as stated above. Proposed generated art is described in `docs/godot-migration/level1/ART-BRIEFS.md` and was NOT generated.
