extends SceneTree
# Composes res://assets/pixelart/props/_preview_orb_heart.png (3x nearest) from the dream_orb and heartbloom sheets.
# Run after dream_orb.gd and heartbloom.gd: Godot --headless --path godot --script res://tools/pixelart/preview_r2.gd
const Kit := preload("res://tools/pixelart/pxkit.gd")

func _init() -> void:
	var K = Kit.new()
	var orb := Image.load_from_file(ProjectSettings.globalize_path("res://assets/pixelart/props/dream_orb.png"))
	var hb := Image.load_from_file(ProjectSettings.globalize_path("res://assets/pixelart/props/heartbloom.png"))
	K.setup(16, 16, 1, 1)
	K.preview("res://assets/pixelart/props/_preview_orb_heart.png", [orb, hb], [64, 48], [64, 48], [6, 5], [18, 10], 3)
	quit()
