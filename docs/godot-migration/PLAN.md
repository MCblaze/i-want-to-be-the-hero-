# Godot migration plan: I Want to Be the Hero

Status: DRAFT, approved in outline by the Creative Director on 2026-12-13. Nothing here is accepted work.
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
4. Port in slices: skeleton and input, player controller, animations (56 poses), level and checkpoint, Thornling, boss, audio, parity check.

## Rules
- Unity and web trees stay as read-only reference until parity, then are archived, not deleted.
- Unknown asset provenance is marked UNKNOWN; CREDITS.md says unknown provenance blocks external delivery.
- No paid tools or services without asking. No merge without the Creative Director.
- Do not touch the uncommitted Unity scene changes on `main`.

## Open decisions
- Godot version to pin (verify latest 4.x stable first).
- Paid Aseprite acceptable, or free tools only.
- Where `docs/concept-art` (42 MB) lives: Figma, Drive, or both.

## Links (filled in as created)
- Notion: PENDING
- Figma: PENDING
- Google Drive: PENDING
