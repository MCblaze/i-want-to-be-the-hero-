extends SceneTree
# Deterministic pixel-art generator: four "Diver" enemy concept options (round 2).
# Run: Godot --headless --path godot --script res://tools/pixelart/diver_concepts.gd
# Palette-only, hard alpha, 1px outline 0a0f0d, light from upper left. Provenance: authored procedurally, no external source; rights UNKNOWN.
# Each sheet: 96x96 cells, 2 frames: hang (upside down on a vine, calm), dive (dropping, stretched, startled). Facing right.

const CW := 96
const CH := 96
const OL := "0a0f0d"
const OUT_DIR := "res://assets/pixelart/concepts2/"

var fr: Image
var _cc := {}

func col(h: String) -> Color:
	if not _cc.has(h):
		_cc[h] = Color.html(h)
	return _cc[h]

func px(x: int, y: int, h: String) -> void:
	if x < 0 or y < 0 or x >= CW or y >= CH:
		return
	fr.set_pixel(x, y, col(h))

func rect(x: int, y: int, w: int, h: int, hex: String) -> void:
	for j in h:
		for i in w:
			px(x + i, y + j, hex)

func disc(cx: float, cy: float, r: float, hex: String) -> void:
	var m: int = int(ceil(r)) + 1
	for y in range(int(cy) - m, int(cy) + m + 1):
		for x in range(int(cx) - m, int(cx) + m + 1):
			var dx: float = x + 0.5 - cx
			var dy: float = y + 0.5 - cy
			if dx * dx + dy * dy <= r * r:
				px(x, y, hex)

func line(x0: float, y0: float, x1: float, y1: float, hex: String, t: int = 1) -> void:
	var n: int = int(maxf(absf(x1 - x0), absf(y1 - y0)))
	if n < 1:
		n = 1
	for i in n + 1:
		var f: float = float(i) / n
		rect(int(round(x0 + (x1 - x0) * f)), int(round(y0 + (y1 - y0) * f)), t, t, hex)

# filled triangle (no shading)
func tri(ax: float, ay: float, bx: float, by: float, cx: float, cy: float, hex: String) -> void:
	var x0: int = int(minf(ax, minf(bx, cx)))
	var x1: int = int(maxf(ax, maxf(bx, cx)))
	var y0: int = int(minf(ay, minf(by, cy)))
	var y1: int = int(maxf(ay, maxf(by, cy)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var fx: float = x + 0.5
			var fy: float = y + 0.5
			var d1: float = (fx - bx) * (ay - by) - (ax - bx) * (fy - by)
			var d2: float = (fx - cx) * (by - cy) - (bx - cx) * (fy - cy)
			var d3: float = (fx - ax) * (cy - ay) - (cx - ax) * (fy - ay)
			var neg: bool = d1 < 0 or d2 < 0 or d3 < 0
			var pos: bool = d1 > 0 or d2 > 0 or d3 > 0
			if not (neg and pos):
				px(x, y, hex)

# shaded ellipse; ramp = [shade, base, light, (highlight)]; ang rotates; light from the upper left
func ell(cx: float, cy: float, rx: float, ry: float, ramp: Array, ang: float = 0.0, ol: bool = true) -> void:
	var m: int = int(ceil(maxf(rx, ry))) + 3
	var ca: float = cos(ang)
	var sa: float = sin(ang)
	var x0: int = int(cx) - m
	var y0: int = int(cy) - m
	if ol:
		for y in range(y0, y0 + 2 * m + 1):
			for x in range(x0, x0 + 2 * m + 1):
				var dx: float = x + 0.5 - cx
				var dy: float = y + 0.5 - cy
				var a: float = (dx * ca + dy * sa) / (rx + 1.0)
				var b: float = (-dx * sa + dy * ca) / (ry + 1.0)
				if a * a + b * b <= 1.0:
					px(x, y, OL)
	for y in range(y0, y0 + 2 * m + 1):
		for x in range(x0, x0 + 2 * m + 1):
			var dx2: float = x + 0.5 - cx
			var dy2: float = y + 0.5 - cy
			var a2: float = (dx2 * ca + dy2 * sa) / rx
			var b2: float = (-dx2 * sa + dy2 * ca) / ry
			var q: float = a2 * a2 + b2 * b2
			if q > 1.0:
				continue
			var d: float = (dx2 / rx) * 0.5 + (dy2 / ry) * 0.7
			var idx: int = 1
			if d > 0.42 or (q > 0.8 and d > 0.12):
				idx = 0
			elif d < -0.5:
				idx = 2
			if ramp.size() > 3 and d < -0.85:
				idx = 3
			px(x, y, ramp[idx])

# final 1 px outline around everything painted
func finish() -> void:
	var src: Image = fr.duplicate() as Image
	for y in CH:
		for x in CW:
			if src.get_pixel(x, y).a > 0.5:
				continue
			var hit: bool = false
			if x > 0 and src.get_pixel(x - 1, y).a > 0.5: hit = true
			elif x < CW - 1 and src.get_pixel(x + 1, y).a > 0.5: hit = true
			elif y > 0 and src.get_pixel(x, y - 1).a > 0.5: hit = true
			elif y < CH - 1 and src.get_pixel(x, y + 1).a > 0.5: hit = true
			if hit:
				fr.set_pixel(x, y, col(OL))

# deadpan googly eye: ring (outline or coloured), white ball, pupil offset by (pdx,pdy)
func goog(cx: float, cy: float, r: float, pdx: float, pdy: float, pr: float, ring: String = OL) -> void:
	if ring != OL:
		disc(cx, cy, r + 2.0, OL)
	disc(cx, cy, r + 1.0, ring)
	disc(cx, cy, r, "ffffff")
	for y in range(int(cy - r) - 1, int(cy + r) + 2):
		for x in range(int(cx - r) - 1, int(cx + r) + 2):
			var dx: float = x + 0.5 - cx
			var dy: float = y + 0.5 - cy
			if dx * dx + dy * dy <= r * r and dx * 0.6 + dy * 0.8 > r * 0.72:
				px(x, y, "b4c2ae")
	disc(cx + pdx, cy + pdy, pr, OL)
	if pr >= 2.0:
		px(int(cx + pdx - pr * 0.5), int(cy + pdy - pr * 0.5), "ffffff")

func vine(yend: int, leaf: bool = true) -> void:
	for y in range(0, yend):
		px(47, y, "3f8a40")
		px(48, y, "2f6b3a")
	if leaf:
		ell(53, 7, 4, 2, ["2f6b3a", "3f8a40", "6fa044"], -0.5, false)
		px(50, 8, "2f6b3a")
		px(49, 9, "2f6b3a")

# little foot clasping the vine (hang) at x, y
func foot(x: int, y: int, hex: String = "c98a2e") -> void:
	rect(x, y, 3, 3, hex)
	px(x, y, "ffd15c")

func speed_lines(ys: Array) -> void:
	for y in ys:
		px(30, y, "b4c2ae")
		px(30, y + 1, "b4c2ae")
		px(66, y + 3, "b4c2ae")
		px(66, y + 4, "b4c2ae")

# ------------------------------------------------------------ A: Pear-Owl
func draw_a(dive: bool) -> void:
	var pear := ["52803a", "86bb52", "a6dc6c", "c9ef8a"]
	var wing := ["3f8a40", "6fa044", "86bb52"]
	if not dive:
		vine(18)
		foot(43, 17)
		foot(51, 17)
		ell(48, 34, 18, 16, pear)              # wide butt (up)
		ell(30, 40, 5, 10, wing, 0.25)         # tiny wings, hanging
		ell(67, 40, 5, 10, ["2f6b3a", "52803a", "6fa044"], -0.25)
		ell(50, 54, 14, 12, pear)              # head/neck
		rect(46, 45, 8, 3, "86bb52")
		goog(43, 54, 8, 1.5, -2.5, 3, "ffd15c")
		goog(57, 54, 8, 1.5, -2.5, 3, "ffd15c")
		tri(48, 62, 58, 62, 54, 70, "c98a2e")  # beak
		rect(51, 63, 3, 2, "ffd15c")
		rect(51, 70, 2, 4, "5e4628")            # stem
		ell(57, 77, 5, 2.5, ["2f6b3a", "3f8a40", "6fa044"], 0.4)
	else:
		vine(9)
		px(46, 9, "3f8a40")
		px(45, 10, "3f8a40")
		speed_lines([14, 24, 36])
		ell(48, 32, 14, 19, pear)               # stretched
		ell(34, 24, 3, 11, wing, 0.35)          # wings swept up
		ell(63, 24, 3, 11, ["2f6b3a", "52803a", "6fa044"], -0.35)
		ell(51, 58, 12, 13, pear)
		goog(45, 60, 8, 0, 0, 1.5, "ffd15c")
		goog(58, 60, 8, 0, 0, 1.5, "ffd15c")
		tri(51, 69, 56, 69, 54, 77, "c98a2e")
		px(53, 70, "ffd15c")
		rect(52, 77, 2, 5, "5e4628")
		ell(53, 86, 4, 2.5, ["2f6b3a", "3f8a40", "6fa044"], 1.4)
	finish()

# ------------------------------------------------------------ B: Plum-Bat
func draw_b(dive: bool) -> void:
	var plum := ["4a2f63", "7a4f96", "c9a8e0"]
	var leaf := ["1f4a2c", "2f6b3a", "6fa044", "86bb52"]
	if not dive:
		vine(16)
		rect(47, 14, 2, 6, "5e4628")           # plum stem on the vine
		# leathery leaf wings wrapped around, hanging
		ell(27, 44, 7, 17, leaf, 0.2)
		ell(70, 44, 7, 17, ["1f4a2c", "2f6b3a", "52803a"], -0.2)
		line(27, 32, 27, 55, "1f4a2c")
		line(70, 32, 70, 55, "1f4a2c")
		ell(49, 42, 16, 18, plum)
		px(41, 33, "c9a8e0")
		px(42, 32, "c9a8e0")
		tri(36, 55, 43, 58, 38, 66, "4a2f63")    # ears (point down)
		tri(60, 58, 67, 55, 65, 66, "4a2f63")
		tri(38, 57, 42, 58, 39, 63, "7a4f96")
		goog(43, 47, 6, 1, -1.5, 2.5)
		goog(56, 47, 6, 1, -1.5, 2.5)
		rect(42, 55, 15, 6, "b5457a")           # toothy grin
		for k in range(0, 5):
			rect(43 + k * 3, 55, 2, 2, "ffffff")
			rect(44 + k * 3, 59, 2, 2, "ffffff")
		rect(43, 57, 13, 2, "ff5a6e")
	else:
		vine(9)
		px(46, 9, "3f8a40")
		px(45, 10, "3f8a40")
		speed_lines([12, 22, 34])
		# wings flared back up
		ell(31, 30, 5, 15, leaf, 0.6)
		ell(68, 30, 5, 15, ["1f4a2c", "2f6b3a", "52803a"], -0.6)
		ell(49, 50, 14, 22, plum)
		px(43, 36, "c9a8e0")
		px(44, 35, "c9a8e0")
		rect(47, 14, 2, 6, "5e4628")
		tri(38, 66, 44, 70, 39, 79, "4a2f63")
		tri(57, 70, 63, 66, 61, 79, "4a2f63")
		goog(44, 60, 6, 0, 0, 1.2)
		goog(55, 60, 6, 0, 0, 1.2)
		rect(44, 70, 12, 7, "b5457a")           # open yell
		rect(45, 71, 10, 5, "4a2f63")
		rect(45, 70, 2, 2, "ffffff")
		rect(48, 70, 2, 2, "ffffff")
		rect(51, 70, 2, 2, "ffffff")
		rect(46, 75, 2, 2, "ffffff")
		rect(52, 75, 2, 2, "ffffff")
	finish()

# ------------------------------------------------------------ C: Melon-Moth
func melon_body(cx: float, cy: float, rx: float, ry: float) -> void:
	var rind := ["2f6b3a", "52803a", "86bb52"]
	ell(cx, cy, rx, ry, rind)
	# darker meridian stripes, curved with the body
	for y in range(int(cy - ry), int(cy + ry) + 1):
		for x in range(int(cx - rx), int(cx + rx) + 1):
			var dx: float = x + 0.5 - cx
			var dy: float = y + 0.5 - cy
			var a: float = dx / rx
			var b: float = dy / ry
			if a * a + b * b > 0.9:
				continue
			var u: float = a / sqrt(maxf(0.15, 1.0 - b * b))
			for s in [-0.72, -0.26, 0.26, 0.72]:
				if absf(u - s) < 0.1:
					px(x, y, "1f4a2c" if a > 0.0 else "2f6b3a")

func antenna(x0: float, y0: float, x1: float, y1: float, bend: float) -> void:
	var n: int = 9
	for i in n + 1:
		var f: float = float(i) / n
		var x: float = x0 + (x1 - x0) * f + sin(f * 3.14159) * bend
		var y: float = y0 + (y1 - y0) * f
		rect(int(x), int(y), 2, 2, "2d4337")
		if i > 1 and i < n:
			rect(int(x) - 2, int(y), 2, 2, "ffe0ee")
			rect(int(x) + 2, int(y), 2, 2, "ffe0ee")
	disc(x1, y1 + 1, 2, "ffd15c")

func moth_wing(cx: float, cy: float, rx: float, ry: float, ang: float, lit: bool) -> void:
	var ramp := ["c9a8e0", "ffe0ee", "ffffff"] if lit else ["b5457a", "ff9ec4", "ffe0ee"]
	ell(cx, cy, rx, ry, ramp, ang)
	var ex: float = cx + (4.0 if lit else -4.0)
	disc(ex, cy + 2, 3, "4a2f63")
	disc(ex, cy + 2, 1.5, "ffd15c")

func draw_c(dive: bool) -> void:
	if not dive:
		vine(20)
		rect(47, 17, 2, 5, "5e4628")
		moth_wing(28, 38, 11, 17, 0.5, true)
		moth_wing(70, 38, 11, 17, -0.5, false)
		melon_body(49, 41, 15, 17)
		goog(43, 50, 6, 1, -2, 2.5)
		goog(56, 50, 6, 1, -2, 2.5)
		rect(46, 58, 8, 3, "ff5a6e")            # little cut-melon mouth
		rect(47, 58, 6, 1, "ffe0ee")
		antenna(44, 56, 38, 76, -3)
		antenna(55, 56, 62, 76, 3)
	else:
		vine(9)
		px(46, 9, "3f8a40")
		px(45, 10, "3f8a40")
		speed_lines([12, 22, 34])
		moth_wing(30, 28, 6, 17, 0.75, true)     # wings flutter up
		moth_wing(68, 28, 6, 17, -0.75, false)
		melon_body(49, 46, 12, 21)
		rect(47, 22, 2, 5, "5e4628")
		goog(44, 58, 6, 0, 0, 1.2)
		goog(55, 58, 6, 0, 0, 1.2)
		rect(46, 68, 8, 5, "ff5a6e")
		rect(47, 69, 6, 3, "4a2f63")
		antenna(44, 66, 41, 90, -2)
		antenna(55, 66, 59, 90, 2)
	finish()

# ------------------------------------------------------------ D: Acorn-Gull
func acorn_cap(cx: float, cy: float, rx: float, ry: float) -> void:
	var wood := ["5e4628", "8a6a3e", "b08a50"]
	ell(cx, cy, rx, ry, wood)
	# crosshatch scales
	for y in range(int(cy - ry), int(cy + ry) + 1):
		for x in range(int(cx - rx), int(cx + rx) + 1):
			var dx: float = x + 0.5 - cx
			var dy: float = y + 0.5 - cy
			if (dx / rx) * (dx / rx) + (dy / ry) * (dy / ry) < 0.8 and (x + y) % 4 == 0:
				px(x, y, "3e2a1a")

func draw_d(dive: bool) -> void:
	var gull := ["8fa08f", "b4c2ae", "ffffff"]
	var wing := ["4a5d52", "6b7d6e", "8fa08f"]
	if not dive:
		vine(19)
		foot(43, 17, "ff9ec4")
		foot(51, 17, "ff9ec4")
		tri(40, 22, 56, 22, 48, 14, "8fa08f")
		ell(48, 36, 15, 16, gull)
		ell(31, 40, 5, 13, wing, 0.18)          # folded wings, dark tips down
		ell(66, 40, 5, 13, ["3a2f33", "4a5d52", "6b7d6e"], -0.18)
		rect(30, 49, 4, 3, "0b1512")
		rect(64, 49, 4, 3, "0b1512")
		ell(50, 56, 11, 9, gull)                # head
		acorn_cap(50, 62, 12, 7)                # helmet (cap crown faces down)
		rect(49, 68, 3, 4, "3e2a1a")
		rect(49, 68, 2, 3, "5e4628")
		goog(45, 56, 5, 1.5, -2, 2.5)
		goog(55, 56, 5, 1.5, -2, 2.5)
		tri(58, 52, 58, 59, 74, 58, "ffd15c")   # beak, hooked tip
		tri(58, 58, 74, 58, 69, 62, "c98a2e")
		px(74, 59, "ff5a6e")
		px(73, 59, "ff5a6e")
	else:
		vine(9)
		px(46, 9, "3f8a40")
		px(45, 10, "3f8a40")
		speed_lines([12, 24, 38])
		ell(48, 42, 10, 25, gull)               # torpedo
		ell(40, 38, 3, 18, wing, 0.05)          # wings pinned flat
		ell(57, 38, 3, 18, ["3a2f33", "4a5d52", "6b7d6e"], -0.05)
		rect(38, 53, 4, 3, "0b1512")
		rect(56, 53, 4, 3, "0b1512")
		ell(49, 62, 9, 8, gull)
		acorn_cap(49, 72, 10, 8)
		rect(48, 79, 3, 6, "3e2a1a")
		rect(48, 79, 2, 5, "5e4628")
		goog(45, 62, 5, 0, 0, 1.3)
		goog(54, 62, 5, 0, 0, 1.3)
		tri(56, 61, 56, 65, 66, 64, "ffd15c")
		tri(56, 65, 66, 64, 62, 67, "c98a2e")
		px(66, 64, "ff5a6e")
	finish()

# ------------------------------------------------------------ output
func build(file: String, which: int) -> Array:
	var sheet: Image = Image.create(CW * 2, CH, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	var imgs: Array = []
	for i in 2:
		fr = Image.create(CW, CH, false, Image.FORMAT_RGBA8)
		fr.fill(Color(0, 0, 0, 0))
		match which:
			0: draw_a(i == 1)
			1: draw_b(i == 1)
			2: draw_c(i == 1)
			3: draw_d(i == 1)
		sheet.blit_rect(fr, Rect2i(0, 0, CW, CH), Vector2i(i * CW, 0))
		imgs.append(fr)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	sheet.save_png(OUT_DIR + file + ".png")
	var meta: Dictionary = {
		"cell": [CW, CH], "columns": 2, "rows": 1,
		"frames": [{"clip": "hang", "name": "hang"}, {"clip": "dive", "name": "dive"}],
		"fps": 0, "loop": false, "pivot": [48, 0],
		"provenance": "authored procedurally by a Claude worker, no external source; rights UNKNOWN",
	}
	var fa: FileAccess = FileAccess.open(OUT_DIR + file + ".json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "  "))
	fa.close()
	return imgs

func write_preview(all: Array) -> void:
	var sc: int = 3
	var pw: int = CW * sc
	var img: Image = Image.create(2 * pw + 24, 4 * (CH * sc + 8) + 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.html("14231f"))
	var k: int = 0
	for imgs in all:
		for fi in imgs:
			var ox: int = 8 + (k % 2) * (pw + 8)
			var oy: int = 8 + (k / 2) * (CH * sc + 8)
			for yy in CH * sc:
				for xx in pw:
					img.set_pixel(ox + xx, oy + yy, Color.html("1c2f17"))
			for yy in CH:
				for xx in CW:
					var c: Color = fi.get_pixel(xx, yy)
					if c.a > 0.5:
						for dy in sc:
							for dx in sc:
								img.set_pixel(ox + xx * sc + dx, oy + yy * sc + dy, c)
			k += 1
	img.save_png(OUT_DIR + "_preview.png")

func _init() -> void:
	var all: Array = []
	all.append(build("diver_a_pear_owl", 0))
	all.append(build("diver_b_plum_bat", 1))
	all.append(build("diver_c_melon_moth", 2))
	all.append(build("diver_d_acorn_gull", 3))
	write_preview(all)
	print("diver_concepts: done")
	quit()
