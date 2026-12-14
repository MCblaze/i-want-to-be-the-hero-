extends SceneTree
## Dev tool: write enlarged (nearest-neighbour) copies of every pixel-art sheet on a dark backing, plus meta.json for labelling.
## Usage: godot --headless --path godot --script res://tools/figma_sheets.gd -- <output dir (absolute)>

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var meta := []
	var srcs := []
	var only_concepts := OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "concepts2"
	if only_concepts:
		var dc := DirAccess.open("res://assets/pixelart/concepts2")
		for f in dc.get_files():
			if f.ends_with(".png") and not f.begins_with("_"):
				srcs.append(["concepts2", "res://assets/pixelart/concepts2/" + f.get_basename(), f.get_basename()])
	for fam in ([] if only_concepts else ["terrain", "props", "creatures", "vfx", "hud"]):
		var d := DirAccess.open("res://assets/pixelart/" + fam)
		for f in d.get_files():
			if f.ends_with(".png") and not f.begins_with("_"):
				srcs.append([fam, "res://assets/pixelart/%s/%s" % [fam, f.get_basename()], f.get_basename()])
	for id in ([] if only_concepts else ["logan-animations", "thornling-animations", "mossback-guardian-animations"]):
		srcs.append(["approved", "res://assets/animations/" + id, id])
	for e in srcs:
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(e[1] + ".png")) != OK:
			print("SKIP ", e[1])
			continue
		img.convert(Image.FORMAT_RGBA8)
		var k := clampi(int(2400 / img.get_width()), 1, 4)
		var big := Image.create(img.get_width() * k, img.get_height() * k, false, Image.FORMAT_RGBA8)
		big.fill(Color("17231f"))
		var scaled := img.duplicate()
		scaled.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
		big.blend_rect(scaled, Rect2i(Vector2i.ZERO, scaled.get_size()), Vector2i.ZERO)
		var name: String = "%s__%s" % [e[0], e[2]]
		big.save_png(out + "/" + name + ".png")
		var m := {"file": name, "family": e[0], "id": e[2], "scale": k, "w": big.get_width(), "h": big.get_height()}
		if FileAccess.file_exists(e[1] + ".json"):
			var j = JSON.parse_string(FileAccess.get_file_as_string(e[1] + ".json"))
			if typeof(j) == TYPE_DICTIONARY:
				m["cell"] = j.get("cell"); m["columns"] = j.get("columns"); m["rows"] = j.get("rows"); m["fps"] = j.get("fps"); m["loop"] = j.get("loop")
				if j.has("frames") and typeof(j["frames"]) == TYPE_ARRAY:
					var clips := {}
					for fr in j["frames"]:
						var cl: String = str(fr.get("clip", "")) if typeof(fr) == TYPE_DICTIONARY else ""
						clips[cl] = int(clips.get(cl, 0)) + 1
					m["clips"] = clips
		meta.append(m)
	var fa := FileAccess.open(out + "/meta.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "  "))
	fa.close()
	print("WROTE ", meta.size(), " sheets")
	quit()
