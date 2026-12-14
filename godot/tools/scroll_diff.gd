extends SceneTree
## QA tool (scroll invariance): compare two screenshots whose cameras are a few pixels apart. World-anchored ground art must
## match after the best horizontal shift; art hashed from screen position changes as the camera moves and shows up as a high mismatch.
## Measured on grass-coloured pixels of the ground lip rows. Pass: under 3 percent. Usage:
##   godot --headless --path godot --script res://tools/scroll_diff.gd -- a.png b.png [y0 y1]

func _grass(c: Color) -> bool:
	return c.g > 0.62 and c.r < 0.66 and c.b < 0.5 and c.g - c.b > 0.25


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var a := Image.load_from_file(args[0])
	var b := Image.load_from_file(args[1])
	var y0 := int(args[2]) if args.size() > 2 else 596
	var y1 := int(args[3]) if args.size() > 3 else 626
	var best := 1.0e9
	var best_s := 0
	var best_total := 0
	for s in range(0, 41):
		var total := 0
		var diff := 0
		for y in range(y0, y1):
			for x in range(40, 1200):
				var ca := a.get_pixel(x + s, y)
				var cb := b.get_pixel(x, y)
				if _grass(ca) or _grass(cb):
					total += 1
					if ca != cb:
						diff += 1
		var rate := 100.0 * diff / maxf(1.0, total)
		if total > 500 and rate < best:
			best = rate
			best_s = s
			best_total = total
	print("SCROLL DIFF: best shift %d px, %d grass pixels, %.1f%% mismatch (pass < 3%%)" % [best_s, best_total, best])
	quit(0 if best < 3.0 else 1)
