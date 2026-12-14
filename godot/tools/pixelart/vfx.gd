extends SceneTree
# Deterministic pixel-art VFX sheet generator. Palette-only colours, hard alpha.
# Run: godot --headless --path godot --script res://tools/pixelart/vfx.gd
# Provenance: authored procedurally, no external source; rights UNKNOWN.

const OUT := "res://assets/pixelart/vfx/"
const BG := "1c2f17"

var img: Image
var ox := 0
var oy := 0
var cw := 0
var ch := 0

func C(h: String) -> Color:
	return Color.html(h)

func hash01(x: int, y: int, s: int) -> float:
	var h: int = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0

func px(x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= cw or y >= ch:
		return
	img.set_pixel(ox + x, oy + y, col)

func disc(cx: float, cy: float, r: float, col: Color) -> void:
	for y in range(int(cy - r) - 1, int(cy + r) + 2):
		for x in range(int(cx - r) - 1, int(cx + r) + 2):
			if Vector2(x - cx, y - cy).length() <= maxf(r, 0.72):
				px(x, y, col)

# Shaded stippled puff: light from upper left, shadow lower right.
func puff(cx: float, cy: float, r: float, pal: Array, brk: float, seed: int) -> void:
	for y in range(int(cy - r) - 1, int(cy + r) + 2):
		for x in range(int(cx - r) - 1, int(cx + r) + 2):
			var d := Vector2(x - cx, y - cy).length()
			if d > r:
				continue
			var hh := hash01(x, y, seed)
			if d > r - 1.6 and hh < brk:
				continue
			if hh < brk * 0.25:
				continue
			var s := ((x - cx) + (y - cy)) / (2.0 * r)
			var col: Color = pal[1]
			if s < -0.5 and (x + y) % 2 == 0:
				col = pal[0]
			elif s < -0.3:
				col = pal[0] if s < -0.42 else pal[1]
			elif s > 0.55:
				col = pal[3]
			elif s > 0.2:
				col = pal[2]
			px(x, y, col)

func band(cx: float, cy: float, rx: float, ry: float, t: float, skip: float, seed: int, pal: Array) -> void:
	for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
		for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
			var ddx := (x - cx)
			var ddy := (y - cy)
			var o := (ddx * ddx) / (rx * rx) + (ddy * ddy) / (ry * ry)
			var irx: float = max(rx - t, 0.5)
			var iry: float = max(ry - t * (ry / rx) - 0.2, 0.3)
			var i := (ddx * ddx) / (irx * irx) + (ddy * ddy) / (iry * iry)
			if o <= 1.0 and i >= 1.0:
				if hash01(x, y, seed) < skip:
					continue
				var s := (ddx / rx + ddy / ry) * 0.5
				var col: Color = pal[2]
				if o > 0.7 and i < 1.5 and s < -0.2:
					col = pal[0]
				elif s < -0.1:
					col = pal[1]
				elif s > 0.45:
					col = pal[3]
				px(x, y, col)

# Tapered ray; colour fades from core to tip. pal = [white-ish, light, mid, dark]
func ray(cx: float, cy: float, ang: float, t0: float, t1: float, full: float, wmax: float, pal: Array) -> void:
	var t := t0
	while t <= t1:
		var f := t / full
		var w := floorf(wmax * (1.0 - f))
		var col: Color = pal[3]
		if f < 0.3:
			col = pal[0]
		elif f < 0.55:
			col = pal[1]
		elif f < 0.8:
			col = pal[2]
		disc(cx + cos(ang) * t, cy + sin(ang) * t, w, col)
		t += 0.5

func scatter(cx: float, cy: float, n: int, r0: float, r1: float, seed: int, pal: Array, off: float = 0.0) -> void:
	for k in n:
		var a := TAU * (float(k) / n) + off + hash01(k, 3, seed) * 0.4
		var r := r0 + (r1 - r0) * hash01(k, 7, seed)
		var col: Color = pal[1 + int(hash01(k, 11, seed) * (pal.size() - 1)) % (pal.size() - 1)]
		px(int(round(cx + cos(a) * r)), int(round(cy + sin(a) * r)), col)

func sparkle(x: int, y: int, big: bool, a: Color, b: Color) -> void:
	px(x, y, a)
	px(x - 1, y, b)
	px(x + 1, y, b)
	px(x, y - 1, b)
	px(x, y + 1, b)
	if big:
		px(x - 2, y, b)
		px(x + 2, y, b)
		px(x, y - 2, b)
		px(x, y + 2, b)

# ---------------- effects ----------------
func hit_spark(f: int) -> void:
	var pal := [C("ffffff"), C("fff0a5"), C("ffd15c"), C("c98a2e")]
	var cx := 24.0
	var cy := 24.0
	if f < 3:
		var gap: float = [0.0, 4.0, 10.0][f]
		var card: float = [22.0, 19.0, 17.0][f]
		var diag: float = [15.0, 12.0, 12.0][f]
		var wm: float = [2.4, 2.0, 1.2][f]
		for k in 8:
			var cardinal := k % 2 == 0
			var L: float = card if cardinal else diag
			var g: float = gap if f < 2 else (gap if cardinal else gap - 2.0)
			ray(cx, cy, k * PI / 4.0, g, L, L, wm if cardinal else wm - 0.5, pal)
		var cr: float = [5.0, 3.0, 0.0][f]
		if cr > 0:
			disc(cx, cy, cr + 2.0, pal[3] if f == 0 else pal[2])
			disc(cx, cy, cr + 1.0, pal[2])
			disc(cx, cy, cr, pal[1])
			disc(cx, cy, cr - 1.5, pal[0])
		else:
			sparkle(24, 24, false, pal[0], pal[1])
	else:
		scatter(cx, cy, 14, 15.0, 22.0, 5, [pal[0], pal[2], pal[3], pal[1]])
		scatter(cx, cy, 8, 10.0, 14.0, 9, [pal[0], pal[2], pal[3]], 0.3)

func dust(f: int) -> void:
	var pal := [C("fff0a5"), C("b08a50"), C("8a6a3e"), C("5e4628")]
	var sets := [
		[[16, 24, 5.0], [10, 25, 3.0], [22, 25, 3.0]],
		[[16, 22, 7.0], [8, 24, 4.0], [24, 24, 4.0]],
		[[16, 19, 7.0], [6, 22, 4.0], [26, 22, 4.0], [11, 24, 3.0]],
		[[16, 16, 5.0], [5, 20, 3.0], [27, 20, 3.0], [10, 22, 2.5], [22, 22, 2.5]],
	]
	if f < 4:
		var brk: float = [0.05, 0.2, 0.4, 0.65][f]
		for p in sets[f]:
			puff(p[0], p[1], p[2], pal, brk, 20 + f)
	else:
		scatter(16, 14, 9, 4.0, 12.0, 31, [pal[0], pal[1], pal[2]])

func jump_ring(f: int) -> void:
	var pal := [C("ffffff"), C("fff0a5"), C("b4c2ae"), C("8fa08f")]
	var rx: float = [14.0, 22.0, 28.0, 30.0][f]
	var ry: float = [5.0, 8.0, 11.0, 13.0][f]
	var t: float = [4.0, 3.0, 2.0, 1.2][f]
	var skip: float = [0.0, 0.0, 0.3, 0.6][f]
	band(32, 16, rx, ry, t, skip, 40 + f, pal)

func poof(f: int) -> void:
	var pal := [C("c9ef8a"), C("a6dc6c"), C("6fa044"), C("52803a")]
	var cx := 32.0
	var cy := 34.0
	if f == 0:
		puff(cx, cy, 13.0, pal, 0.02, 50)
		for k in 6:
			var a := k * PI / 3.0 + 0.35
			puff(cx + cos(a) * 12.0, cy + sin(a) * 12.0 * 0.85, 8.0, pal, 0.05, 51 + k)
		puff(cx - 3, cy - 3, 5.0, [C("ffffff"), C("c9ef8a"), C("c9ef8a"), C("a6dc6c")], 0.2, 70)
	elif f < 4:
		var rad: float = [18.0, 23.0, 26.0][f - 1]
		var pr: float = [7.0, 5.0, 3.5][f - 1]
		var brk: float = [0.12, 0.3, 0.5][f - 1]
		for k in 6:
			var a := k * PI / 3.0 + 0.35 + 0.1 * f
			puff(cx + cos(a) * rad, cy + sin(a) * rad * 0.85, pr, pal, brk, 60 + k + f * 7)
		if f < 3:
			for k in 4:
				var a2 := k * PI / 2.0 + 0.9
				puff(cx + cos(a2) * 8.0, cy + sin(a2) * 7.0, 3.0 - f * 0.8, pal, brk, 80 + k)
	elif f == 4:
		scatter(cx, cy, 14, 16.0, 27.0, 90, [C("ffffff"), C("c9ef8a"), C("a6dc6c"), C("6fa044")])
		sparkle(18, 20, false, C("ffffff"), C("c9ef8a"))
		sparkle(47, 24, false, C("ffffff"), C("c9ef8a"))
	else:
		scatter(cx, cy - 2, 7, 20.0, 28.0, 95, [C("ffffff"), C("a6dc6c"), C("6fa044")])

func checkpoint_burst(f: int) -> void:
	var pal := [C("ffffff"), C("fff0a5"), C("ffd15c"), C("c98a2e")]
	var cx := 48.0
	var cy := 48.0
	if f == 0:
		for k in 8:
			var card: float = k % 2 == 0
			var L := 44.0 if card else 30.0
			ray(cx, cy, k * PI / 4.0, 0.0, L, L, 3.4 if card else 2.4, pal)
		band(cx, cy, 20.0, 20.0, 3.0, 0.45, 100, pal)
		disc(cx, cy, 9.0, pal[2])
		disc(cx, cy, 7.0, pal[1])
		disc(cx, cy, 4.0, pal[0])
	elif f == 1:
		for k in 8:
			var card: float = k % 2 == 0
			var L := 42.0 if card else 28.0
			ray(cx, cy, k * PI / 4.0, 10.0, L, L, 2.4 if card else 1.6, pal)
		band(cx, cy, 31.0, 31.0, 3.0, 0.4, 101, pal)
		disc(cx, cy, 5.0, pal[1])
		disc(cx, cy, 3.0, pal[0])
	elif f == 2:
		for k in 8:
			var a := k * PI / 4.0
			var inner := 24.0 if k % 2 == 0 else 20.0
			ray(cx, cy, a, inner, inner + 12.0, 60.0, 1.4, [pal[1], pal[1], pal[2], pal[3]])
		band(cx, cy, 40.0, 40.0, 2.0, 0.45, 102, pal)
		sparkle(48, 48, false, pal[0], pal[1])
		for q in [[22, 22], [74, 26], [26, 74], [72, 72]]:
			sparkle(q[0], q[1], false, pal[0], pal[2])
	elif f == 3:
		band(cx, cy, 44.0, 44.0, 1.5, 0.7, 103, pal)
		scatter(cx, cy, 16, 26.0, 40.0, 110, [pal[0], pal[1], pal[2], pal[3]])
		for q in [[20, 30], [76, 40], [34, 72], [66, 66]]:
			sparkle(q[0], q[1], true, pal[0], pal[1])
	elif f == 4:
		scatter(cx, cy - 6, 18, 20.0, 44.0, 120, [pal[0], pal[1], pal[2], pal[3]])
		for q in [[18, 26], [78, 34], [28, 64], [70, 58]]:
			sparkle(q[0], q[1], false, pal[1], pal[2])
	else:
		scatter(cx, cy - 12, 9, 22.0, 42.0, 130, [pal[1], pal[2], pal[3]])

var sheets := [
	{"name": "hit_spark", "cell": [48, 48], "frames": 4, "fps": 20, "pivot": [24, 24], "fn": "hit_spark"},
	{"name": "dust", "cell": [32, 32], "frames": 5, "fps": 14, "pivot": [16, 26], "fn": "dust"},
	{"name": "jump_ring", "cell": [64, 32], "frames": 4, "fps": 18, "pivot": [32, 16], "fn": "jump_ring"},
	{"name": "poof", "cell": [64, 64], "frames": 6, "fps": 14, "pivot": [32, 34], "fn": "poof"},
	{"name": "checkpoint_burst", "cell": [96, 96], "frames": 6, "fps": 12, "pivot": [48, 48], "fn": "checkpoint_burst"},
]

const GLYPHS := {
	"a": "111101111101101", "b": "110101110101110", "c": "111100100100111", "d": "110101101101110",
	"e": "111100111100111", "f": "111100111100100", "g": "111100101101111", "h": "101101111101101",
	"i": "111010010010111", "j": "001001001101111", "k": "101101110101101", "m": "101111111101101",
	"n": "110101101101101", "o": "111101101101111", "p": "111101111100100", "r": "110101110101101",
	"s": "111100111001111", "t": "111010010010010", "u": "101101101101111", "_": "000000000000111",
}

func label(dst: Image, text: String, x0: int, y0: int, col: Color) -> void:
	for i in text.length():
		var g: String = GLYPHS.get(text[i], "")
		if g == "":
			continue
		for k in 15:
			if g[k] == "1":
				var gx := x0 + i * 4 * 2 + (k % 3) * 2
				var gy := y0 + (k / 3) * 2
				for a in 2:
					for b in 2:
						dst.set_pixel(gx + a, gy + b, col)

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var previews: Array = []
	for s in sheets:
		cw = s.cell[0]
		ch = s.cell[1]
		var n: int = s.frames
		img = Image.create_empty(cw * n, ch, false, Image.FORMAT_RGBA8)
		var frames: Array = []
		for f in n:
			ox = f * cw
			oy = 0
			call(s.fn, f)
			frames.append({"name": "%s_%d" % [s.name, f], "clip": s.name})
		var meta := {"cell": [cw, ch], "columns": n, "rows": 1, "frames": frames, "fps": s.fps, "loop": false, "pivot": s.pivot}
		var base: String = ProjectSettings.globalize_path(OUT) + s.name
		img.save_png(base + ".png")
		var fa := FileAccess.open(base + ".json", FileAccess.WRITE)
		fa.store_string(JSON.stringify(meta, "  ") + "\n")
		fa.close()
		previews.append({"name": s.name, "img": img, "cw": cw, "ch": ch, "n": n})
	# preview: 4x, labelled rows, dark green background
	var sc := 4
	var lab := 80
	var W := lab
	var H := 8
	for p in previews:
		W = max(W, lab + p.n * (p.cw * sc + 8) + 8)
		H += p.ch * sc + 8
	var pv := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	pv.fill(C(BG))
	var y := 8
	for p in previews:
		label(pv, p.name, 4, y + 4, C("c9ef8a"))
		for f in p.n:
			var x0: int = lab + f * (p.cw * sc + 8)
			for yy in p.ch * sc:
				for xx in p.cw * sc:
					var c: Color = p.img.get_pixel(f * p.cw + xx / sc, yy / sc)
					var edge: bool = xx == 0 or yy == 0 or xx == p.cw * sc - 1 or yy == p.ch * sc - 1
					if c.a > 0.5:
						pv.set_pixel(x0 + xx, y + yy, c)
					elif edge:
						pv.set_pixel(x0 + xx, y + yy, C("2d4337"))
		y += p.ch * sc + 8
	pv.save_png(ProjectSettings.globalize_path(OUT) + "_preview.png")
	quit()
