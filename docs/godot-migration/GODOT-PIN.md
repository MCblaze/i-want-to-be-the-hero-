# Godot engine pin (2026-12-13)

Approved by the Creative Director 2026-12-13: pin Godot 4.8-stable. Fallback if an add-on misbehaves: 4.7.2-stable (needs a new approval to switch).

| Field | Value |
|---|---|
| Version | 4.8-stable (released 2026-12-10), build `4.8.stable.official.6b1d9928d` |
| Asset | `Godot_v4.8-stable_win64.exe.zip` (standard build, GDScript; not the .NET/mono build) |
| Source | https://github.com/godotengine/godot/releases/tag/4.8-stable |
| SHA-256 | `a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001` (matches the GitHub release digest; verified after download) |
| Local install | `C:/Users/marvi/Tools/godot-4.8-stable/` (outside the repo, not committed) |
| Run | `Godot_v4.8-stable_win64_console.exe --version` printed `4.8.stable.official.6b1d9928d` |

Notes
- 4.8 was 3 days old when pinned; its stability is UNVERIFIED. Add-ons must declare 4.8 support before adoption (see TOOL-REVIEW.md).
- The pin is for the Windows 64-bit editor. Export templates: `Godot_v4.8-stable_export_templates.tpz` (1,351,038,273 bytes), SHA-256 `b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78` (matches the GitHub release digest; verified). Only the 4 Web zips and `version.txt` were extracted into `%APPDATA%/Godot/export_templates/4.8.stable/`. The download folder is `C:/Users/marvi/Tools/godot-4.8-templates-download/` (outside the repo).
- `project.godot` must set `config/features` to `4.8` when the project is created.
