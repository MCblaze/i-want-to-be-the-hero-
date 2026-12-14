# Godot migration plan: I Want to Be the Hero

Status (2026-12-13): the outline was approved by the Creative Director. Phases 0-2 are set up and the Phase 4 port (mechanics, touch, Web export, animation viewer) is merged to `main` (PRs 1-4). Merged is not accepted: the port is not play-tested, the sound is unheard, and art rights are UNKNOWN. Acceptance of the port is the Creative Director's call. See PARITY.md for the port status table and `godot/README.md` for what is not done.
Goal: a clean Godot 4 project at feature parity, ready for the gameplay revamp. The revamp itself is out of scope.

## Source of truth (audit result, see PARITY.md)
- Unity (`unity/`, last commit 2026-09-21) is the newest for levels, art direction, parallax, audio and movement ideas.
- The web build (`web/`, last gameplay commit 2026-09-17) is the only complete, playable loop (Hero Spark, 5 Thornlings, Mossback boss) and the simplest place to read exact mechanics.
- Neither is a superset. Decision: mechanics from web, art/levels/audio direction from Unity. The Creative Director confirms this at the end of Phase 0.

## Phases
0. Audit: parity table, asset inventory (this folder). Done in draft.
1. Workspace: branch `feat/godot-migration`, worktree `../iwtbth-godot`. Godot project under `godot/`.
2. Docs and storage: Notion page, Figma art library, Google Drive folder. Each created only after confirmation.
3. Tool review, two time-boxed blocks (art pipeline before the port, engine add-ons during it). Source list: the Drive research folder. Nothing is installed from an unread README; adopted tools are pinned and licence-checked.
4. (Mechanics port, touch controls, Web export and animation viewer done 2026-12-13, see PARITY.md and godot/README.md; Unity-only content remains and needs a revamp/content decision.) Port in slices: skeleton and input, player controller, animations (56 poses), level and checkpoint, Thornling, boss, audio, parity check.

## Rules
- Unity and web trees stay as read-only reference until parity, then are archived, not deleted.
- Unknown asset provenance is marked UNKNOWN; CREDITS.md says unknown provenance blocks external delivery.
- No paid tools or services without asking. No merge without the Creative Director.
- Do not touch the uncommitted Unity scene changes on `main`.

## Open decisions
- Godot version to pin (verify latest 4.x stable first).
- Paid Aseprite acceptable, or free tools only.
- RESOLVED 2026-12-13: concept art (4 PNGs, about 9.5 MB) is stored in both Figma (Concept Art page) and Drive (`IWTBTH/reference`).

## Links (filled in as created)
- Notion: https://app.notion.com/p/435a2b7d211481fb9294e72eaf03e9fa (private draft)
- Figma: https://www.figma.com/design/f3MS0thjf75GeMqRMKZ0Cu (30 images: 3 characters, 4 enemies/boss, 12 environment, 7 UI/props, 4 concept art; every frame labelled rights UNKNOWN)
- Google Drive: https://drive.google.com/drive/folders/1BT7VhxhwnrLwtz9gfx-m_3lCUydB1KI4 (subfolders: art-source, audio, reference, exports, migration-notes; only `reference` holds files so far: the 4 concept-art PNGs)

## Level 1 revamp status (December 2026)
Branch `feat/level1-revamp`: research, spec, generator, `LevelSim`, bot, renderer and 12 checks done; see `docs/godot-migration/level1/`. Still needs the Creative Director's play-test (feel, sound, fun, real play time against the 15 minute target, touch on a real tablet) and art decisions (`ART-BRIEFS.md`).
