# Tool review, block 1: Aseprite and Godot add-ons (2026-12-13)

Method: GitHub metadata (stars, last push, archived, licence) plus README and licence text, read on 2026-12-13. Nothing was downloaded, installed or run. "UNVERIFIED" means not confirmed from a source. No tool is adopted yet; every decision below needs the Creative Director.

## Engine
| Item | Finding |
|---|---|
| Godot | Latest stable 4.8 (2026-12-10, MIT). Previous line: 4.7.2 (2026-08-18). |
| Recommendation | Pin 4.8-stable, with 4.7.2 as the fallback if an add-on misbehaves. 4.8 is 3 days old, so its stability is UNVERIFIED. Decision needed. |

## Pixel-art editors
| Tool | Licence | Activity | Notes |
|---|---|---|---|
| Aseprite | EULA, not open source. Compiling the source is allowed for personal use only; you may not distribute copies. | Active (push 2026-12-11) | Price not in README: UNVERIFIED. Paid. Do not buy without approval. |
| LibreSprite | GPL-2.0 | Active (2026-12-12) | Fork of the last GPL Aseprite. Older feature set than current Aseprite; how much older is UNVERIFIED. |
| Pixelorama | MIT | Active (2026-12-11) | Built in Godot. Layers, timeline, onion skinning, tags, tilemap layers. Free. |

Recommendation: start with Pixelorama (free, MIT) for the art pipeline test. Buy Aseprite only if Pixelorama fails the Logan-idle test, and only with explicit approval.

### Pixelorama test result (2026-12-13)
- Downloaded v1.2.4 Windows 64-bit zip; SHA-256 matched the GitHub release digest (8ce63c26...da85). Ran from a scratch folder, not installed. The build runs on Godot 4.7.1 (separate from the project's pin).
- Input: the 4 idle frames (top row, 256x256 cells) of `unity/Assets/Resources/Art/Animations/logan-animations.png` (1024x1536, 24 cells).
- Result: CLI opened each frame, reported size 256x256 and framecount 1. A 3x CLI export (without `--quit`, absolute `-o` path) gave a 768x768 PNG; alpha identical everywhere, transparency kept; 4,554 of 247,302 visible pixels (1.8%) differ in colour from a plain 3x enlargement (edge pixels, rounding; magnitude not measured).
- Source observation: Logan has 255 distinct alpha values (soft anti-aliased edges), so it is not hand-pixeled art. The parity port should use the sprites as they are.
- NOT tested (needs a human in the editor): timeline, onion skinning, tags, sprite-sheet import, multi-frame export (CLI cannot build a multi-frame project from PNGs).
- Verdict: no failure found, so no evidence for buying Aseprite. Editor test still open.

## Godot add-ons
| Add-on | Licence | Godot support | Role | Recommendation |
|---|---|---|---|---|
| Aseprite Wizard | MIT | Godot 4 (last push 2026-11-11) | Imports .aseprite files into SpriteFrames or AnimationPlayer. | Only useful if Aseprite is adopted. Whether it needs the Aseprite binary installed is UNVERIFIED. Defer. |
| Phantom Camera | MIT | 4.4+ | Camera follow/priority for Camera2D. | Likely adopt at the level slice if built-in Camera2D proves too limited. Not needed for parity. |
| Dialogue Manager | MIT | 4.6+ | Branching dialogue. | Skip for now: the current game has no dialogue. |
| LimboAI | MIT | Built for 4.8 (older versions have separate builds) | Behaviour trees and state machines. | Skip for parity (web enemy AI is simple). Reconsider for the revamp. Needs a matching build per Godot version. |

## Tilemap tools (not yet deeply reviewed)
- LDtk: MIT, active (2026-11-24). Tiled: active (2026-12-04), licence reported as NOASSERTION: UNVERIFIED, check before use.
- Decide at the level slice; Godot's built-in TileMap may be enough.

## Not yet reviewed (block 2 candidates from the Drive research)
Pixel-art effect and shader repos (e.g. pixelfx), Game Feel Prompts, AI-sprite cleanup tools, Claude/agent skills for pixel art, Godot editor MCP tools, sprite-sheet slicing, dual-grid tilemaps.

## Proposed next steps (each needs approval; downloads need explicit permission)
1. Approve Godot 4.8-stable (or 4.7.2) so I can download and pin it with a hash.
2. Approve downloading Pixelorama to test on `logan.png` idle frames.
3. Decide on Aseprite after that test.
