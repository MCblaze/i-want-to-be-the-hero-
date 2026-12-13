# Tool review, block 2: effects, AI-sprite cleanup, MCP, tilemaps (2026-12-13)

Method: GitHub API metadata (stars, last push, licence) and README text read on 2026-12-13, plus one web search. Nothing here was downloaded, installed or run. "UNVERIFIED" = not confirmed from a source. No tool is adopted; each decision needs the Creative Director. Star counts are popularity, not quality.

## Pixel effects
| Tool | Licence | Activity | What it is | Recommendation |
|---|---|---|---|---|
| patch-gg/pixelfx | MIT | 12.5k stars, push 2026-11-13 | 244 effects, each a small piece of JavaScript; browser gallery, sprite-sheet export for any engine, plus a Claude Code skill for making new effects. Method credited to Hugo Duprez. | Candidate for the revamp: export sprite sheets of hit/slash/impact effects. Not needed for parity. Whether exports are clean enough to drop in unchanged is UNVERIFIED. |
| norvancc/pixelfx-godot | MIT | 40 stars, push 2026-12-10, unofficial | GDScript CPU port of pixelfx. README: 244 algorithms exist but only 52 fully accepted; latest published release 0.2.0 contains 5. CPU-generated textures, not GPU shaders. | Skip for now. Too immature (self-reported 52/244 accepted, 5 in the release), one maintainer. Prefer exported sprite sheets from the original. |
| Suturobery/pixelforge-ai | AGPL-3.0 | 45 stars, push 2026-12-08 | Local pixel-art studio bundling the 244 effects plus MCP. | Skip. AGPL is a licence risk for a shipped game; unreviewed. |
| cyliacdragon/godotPixelArtShader | none stated | 2 stars, last push 2022 | Simple pixel-art shader. | Skip. Stale, no licence. |

## Game Feel Prompts
No repo or product named "Game Feel Prompts" was found on GitHub or the web (UNVERIFIED whether it exists under another name). The web search surfaced two installable "game feel" skills on TypingMind (a general Game Feel And Juice skill and an Apple-focused one) and a general GitHub list "AI Prompts For Game Development". I did not read their contents, so I make no quality claim. Need from the Creative Director: the exact name or link of the source in the Drive research. If none, use the game-designer skill plus hit-stop/screen-shake/coyote-time notes written into the revamp spec.

## AI-sprite cleanup
| Tool | Licence | Activity | Notes |
|---|---|---|---|
| KennethJAllen/proper-pixel-art | MIT | 627 stars, v2.0.0, push 2026-12-01 | Python CLI/API/local web UI; turns noisy AI "pixel art" with a non-uniform grid into true-resolution pixel art by fitting a mesh. Installs via pip or `uvx` (run without installing). |

Fit to this project: Logan's sprites have soft alpha (255 distinct values, see Pixelorama test), so they are probably not grid-aligned pixel art. This tool could snap them to a true grid, but that CHANGES the art, so it is a revamp decision, not a parity task. Whether it works on these specific sheets is UNVERIFIED; a single-frame trial would settle it (needs approval to install via uvx/pip). Forks and ports (ComfyUI wrapper, TypeScript port) are not needed.

## Claude / agent skills for pixel art
- The pixelfx repo ships its own Claude Code skill (draft, render, look, refine loop for new effects). A skill is instructions the model follows, so read it fully before installing. Not read yet: UNVERIFIED.
- No dedicated, well-established pixel-art skill was found by repo search (queries returned nothing). Do not assume one exists.

## Godot editor MCP servers (they let an agent run and edit a project)
| Server | Licence | Activity | Notes |
|---|---|---|---|
| Coding-Solo/godot-mcp | MIT | 7.0k stars, last push 2026-04-16 | Node/TypeScript server: launch editor, run projects. Most popular but 8 months without a push; compatibility with Godot 4.8 UNVERIFIED. |
| tugcantopaloglu/godot-mcp | MIT | 557 stars, push 2026-12-11 | Claims 162 tools, GDScript and C#. Active. |
| IvanMurzak/Godot-MCP | Apache-2.0 | 424 stars, push 2026-12-12 | C# oriented. Active. |
| youichi-uda/godot-mcp-pro | licence NOASSERTION; $15 one-time (per repo description) | 656 stars, push 2026-12-11 | Paid. Do not buy without approval. |
| Godot-MCP-Native, ee0pdt, DaxianLee, tomyud1 | various | 462 to 896 stars, pushes between 2025-03 and 2026-10 | Older or less active; not reviewed further. |

Risk: an MCP server that runs GDScript or edits scenes executes code on this machine with the agent's authority. Read the source and pin a commit before use; do not install on star count. Recommendation: do not adopt for the parity port. The `godot` CLI (headless, `--import`, GUT or gdUnit tests) gives deterministic checks without a server. Reconsider tugcantopaloglu or IvanMurzak after a source read, if live editor control proves necessary.

## Tilemap tools (corrects block 1)
- Tiled: active (push 2026-12-04, release v1.12.2). The "NOASSERTION" label is because the repo is multi-licensed, per its COPYING file: the Tiled editor and plugins are GPL, libtiled and viewers are BSD. The editor being GPL does not make the maps you make with it GPL (general understanding, not legal advice; UNVERIFIED by a lawyer). Status: licence resolved, no longer a blocker.
- LDtk: MIT, push 2026-11-24.
- Dual-grid tilemaps: only two small Godot repos found (2 and 3 stars, last pushes 2025-07 and 2026-08). Too thin to rely on; the technique can be built on Godot's built-in TileMapLayer terrain if needed.
- Decide at the level slice, as in block 1. Godot's built-in tile tools may be enough.

## Sprite-sheet slicing
Nothing needed: Godot 4 slices a sheet natively (AnimatedSprite2D/SpriteFrames "Add Frames from Sprite Sheet", or AtlasTexture), and Pixelorama imports sheets. The slicer repos found were Unity or macOS tools. The frame slicing for the Pixelorama test took 5 lines of Pillow.

## Summary of decisions needed
1. Source of "Game Feel Prompts" (link or name).
2. Approve a one-frame trial of proper-pixel-art via `uvx` on a Logan frame (revamp question only).
3. Whether to explore patch-gg/pixelfx effect exports at the revamp.
4. Confirm no Godot MCP server for the parity port.
