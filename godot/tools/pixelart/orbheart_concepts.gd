extends SceneTree
# Deterministic concept-sprite generator: dream orbs (64x64) and heartblooms (48x48).
# Run: Godot --headless --path godot --script res://tools/pixelart/orbheart_concepts.gd
# Output: res://assets/pixelart/concepts2/<name>.png + .json, _preview_orbs.png, _preview_hearts.png
# Provenance: authored procedurally, no external source; rights UNKNOWN.
# Only palette colours, hard alpha, 1px 0a0f0d outline on bodies, light from the upper left, no glow.

const OUT_DIR := "res://assets/pixelart/concepts2/"
const OUTLINE := "0a0f0d"

var S: Image
var CW := 0
var CH := 0
var COLS := 3
var _cc := {}
var sheets: Array = []

func c(h: String) -> Color:
	if not _cc.has(h):
		_cc[h] = Color8(h.substr(0, 2).hex_to_int(), h.substr(2, 2).hex_to_int(), h.substr(4, 2).hex_to_int(), 255)
	return _cc[h]

func new_sheet(cw: int, ch: int) -> void:
	CW = cw
	CH = ch
	S = Image.create_empty(cw * COLS, ch, false, Image.FORMAT_RGBA8)
	S.fill(Color(0, 0, 0, 0))

func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < CW and p.y < CH

func put(L: Dictionary, x: int, y: int, h: String) -> void:
	L[Vector2i(x, y)] = c(h)

func stamp(L: Dictionary, i: int, outline: bool = true) -> void:
	var o := Vector2i(i * CW, 0)
	if outline:
		for k in L.keys():
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = k + d
				if not L.has(n) and inside(n):
					S.set_pixelv(o + n, c(OUTLINE))
	for k in L.keys():
		if inside(k):
			S.set_pixelv(o + k, L[k])

func line(L: Dictionary, x0: int, y0: int, x1: int, y1: int, h: String) -> void:
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	while true:
		put(L, x0, y0, h)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy

# light value 0..1 (1 = bright upper-left) -> palette pick; cols dark..light
func pick(v: float, cols: Array, thr: Array) -> String:
	var r: String = cols[0]
	for i in range(thr.size()):
		if v >= thr[i]:
			r = cols[i + 1]
	return r

func light_of(nx: float, ny: float) -> float:
	# ny down-positive
	return 0.5 - 0.42 * nx - 0.42 * ny

func disc(L: Dictionary, cx: float, cy: float, r: float, cols: Array, thr: Array) -> void:
	for y in range(int(cy - r - 1), int(cy + r + 2)):
		for x in range(int(cx - r - 1), int(cx + r + 2)):
			var nx := (x + 0.5 - cx) / r
			var ny := (y + 0.5 - cy) / r
			if nx * nx + ny * ny <= 1.0:
				put(L, x, y, pick(light_of(nx, ny) - 0.22 * (nx * nx + ny * ny) + 0.1, cols, thr))

func ellipse(L: Dictionary, cx: float, cy: float, rx: float, ry: float, cols: Array, thr: Array) -> void:
	for y in range(int(cy - ry - 1), int(cy + ry + 2)):
		for x in range(int(cx - rx - 1), int(cx + rx + 2)):
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			if nx * nx + ny * ny <= 1.0:
				put(L, x, y, pick(light_of(nx, ny), cols, thr))

# heart: cy is the vertical centre of the heart; s = px per unit (width ~ 2.3*s)
func in_heart(nx: float, v: float) -> bool:
	var a := nx * nx + v * v - 1.0
	return a * a * a - nx * nx * v * v * v <= 0.0

func heart(L: Dictionary, cx: float, cy: float, s: float, cols: Array, thr: Array, hl: String = "") -> void:
	var R := int(s * 1.5) + 2
	for y in range(int(cy) - R, int(cy) + R):
		for x in range(int(cx) - R, int(cx) + R):
			var nx := (x + 0.5 - cx) / s
			var v := -(y + 0.5 - cy) / s + 0.12
			if in_heart(nx, v):
				var l := 0.5 - 0.30 * nx + 0.34 * v
				var col := pick(l, cols, thr)
				if hl != "":
					var hx := nx + 0.52
					var hy := v - 0.5
					if hx * hx + hy * hy < 0.05:
						col = hl
				put(L, x, y, col)

func sparkle(L: Dictionary, x: int, y: int, n: int, col: String, core: String) -> void:
	for k in range(1, n + 1):
		put(L, x + k, y, col)
		put(L, x - k, y, col)
		put(L, x, y + k, col)
		put(L, x, y - k, col)
	put(L, x, y, core)

func dot2(L: Dictionary, x: int, y: int, col: String) -> void:
	put(L, x, y, col)
	put(L, x + 1, y, col)
	put(L, x, y + 1, col)
	put(L, x + 1, y + 1, col)

func rays(L: Dictionary, cx: int, cy: int, r0: float, lens: Array, col: String, tip: String) -> void:
	var n := lens.size()
	for i in range(n):
		var a := TAU * float(i) / float(n) + 0.2
		var l: float = lens[i]
		var x0 := cx + roundi(cos(a) * r0)
		var y0 := cy + roundi(sin(a) * r0)
		var x1 := cx + roundi(cos(a) * (r0 + l))
		var y1 := cy + roundi(sin(a) * (r0 + l))
		line(L, x0, y0, x1, y1, col)
		put(L, x1, y1, tip)

func spiral(L: Dictionary, cx: float, cy: float, r0: float, a0: float, dirn: float, turns: float, col: String, dot: String = "") -> void:
	var steps := int(turns * 24)
	var lx := -999
	var ly := -999
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := a0 + dirn * t * turns * TAU
		var r := r0 * (1.0 - t * 0.85)
		var x := roundi(cx + cos(a) * r)
		var y := roundi(cy + sin(a) * r)
		if x != lx or y != ly:
			put(L, x, y, col)
			lx = x
			ly = y
	if dot != "":
		put(L, lx, ly, dot)

func save_sheet(sname: String, frames: Array, pivot: Array) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var fl: Array = []
	for f in frames:
		fl.append({"name": f, "clip": f})
	var meta := {
		"cell": [CW, CH], "columns": COLS, "rows": 1, "frames": fl, "fps": 0,
		"loop": false, "pivot": pivot,
		"provenance": "authored procedurally by a Claude worker, no external source; rights UNKNOWN",
	}
	S.save_png(ProjectSettings.globalize_path(OUT_DIR + sname + ".png"))
	var fa := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + sname + ".json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "\t") + "\n")
	fa.close()
	sheets.append({"name": sname, "img": S.duplicate(), "cw": CW, "ch": CH})
	print("wrote ", sname, " ", S.get_width(), "x", S.get_height())

# ================================================================ DREAM ORBS (64x64, centre 32,32)
const RAY_A := [7, 4, 8, 4, 7, 4, 8, 4, 7, 4, 8, 4]

func orb_a(i: int, st: int) -> void:
	var cy := 33.0 if st != 0 else 34.0
	if st == 0 and i == 0:
		cy = 34.0
	var L := {}
	var body: Array
	var thr := [0.30, 0.46, 0.64, 0.80]
	if st == 0:
		body = ["14231f", "1d7774", "2d4337", "4a2f63", "7a4f96"]
		body = ["14231f", "2d4337", "1d7774", "4a2f63", "7a4f96"]
	else:
		body = ["2d4337", "1d7774", "4a2f63", "7a4f96", "c9a8e0"]
	var cx := 32
	var r := 15.0 if st < 2 else 13.0
	if st == 0:
		cy = 33.0
	else:
		cy = 33.0
	if st == 0 and i == 0:
		cy = 33.0
	# floating bob on idle/lit handled by caller via cy shift
	var shift := 0
	if st == 0:
		shift = 1
	cy += shift
	disc(L, cx, cy, r, body, thr)
	var cyi := int(cy)
	# dream cloud inside
	var cl := "7a4f96" if st == 0 else "ffe0ee"
	var cl2 := "4a2f63" if st == 0 else "c9a8e0"
	var puffs := [[-5, 3, 3.6], [-1, 0, 4.8], [4, 2, 3.8], [8, 4, 2.6], [-8, 5, 2.4]]
	for p in puffs:
		for y in range(cyi - 8, cyi + 12):
			for x in range(cx - 14, cx + 14):
				var nx: float = (x + 0.5 - (cx + p[0])) / p[2]
				var ny: float = (y + 0.5 - (cyi + p[1])) / p[2]
				if nx * nx + ny * ny <= 1.0 and y <= cyi + 6:
					var dx := x - cx
					var dy := y - cyi
					if dx * dx + dy * dy < (r - 2.0) * (r - 2.0):
						put(L, x, y, cl if ny + nx * 0.4 < 0.1 else cl2)
	# tiny stars
	var stars := [[-8, -6], [7, -8], [9, 6], [-9, 7], [2, -10]]
	var sc := "a8f0e0" if st == 0 else "ffffff"
	for k in range(stars.size()):
		if st == 0 and k > 2:
			continue
		var sx: int = cx + stars[k][0]
		var sy: int = cyi + stars[k][1]
		put(L, sx, sy, "fff0a5" if st == 0 else "ffffff")
		if st >= 1 and k % 2 == 0:
			put(L, sx - 1, sy, "ffd15c")
			put(L, sx + 1, sy, "ffd15c")
			put(L, sx, sy - 1, "ffd15c")
			put(L, sx, sy + 1, "ffd15c")
	# glass rim and highlight
	for y in range(int(cyi - r - 1), int(cyi + r + 2)):
		for x in range(int(cx - r - 1), int(cx + r + 2)):
			var nx := (x + 0.5 - cx) / r
			var ny := (y + 0.5 - cyi) / r
			var d := nx * nx + ny * ny
			if d <= 1.0 and d > 0.76:
				var ang := nx * 0.7 + ny * 0.7
				if ang > 0.25:
					put(L, x, y, "0b1512" if st == 0 else "1d7774")
				elif ang < -0.15:
					put(L, x, y, "45c7b3" if st == 0 else "a8f0e0")
				else:
					put(L, x, y, "1d7774" if st == 0 else "45c7b3")
	# highlight streak upper left
	var hlc := "a8f0e0" if st == 0 else "ffffff"
	put(L, cx - 9, cyi - 7, hlc)
	put(L, cx - 8, cyi - 8, hlc)
	put(L, cx - 7, cyi - 9, hlc)
	put(L, cx - 6, cyi - 10, hlc)
	put(L, cx - 10, cyi - 5, hlc)
	put(L, cx - 11, cyi - 3, "a8f0e0")
	if st == 0:
		stamp(L, i)
		return
	if st == 1:
		stamp(L, i)
		sparkle_free(i, 8, 12, 2, "ffd15c", "fff0a5")
		sparkle_free(i, 55, 20, 1, "a8f0e0", "ffffff")
		sparkle_free(i, 49, 54, 2, "ffd15c", "fff0a5")
		sparkle_free(i, 10, 46, 1, "a8f0e0", "ffffff")
		return
	var R := {}
	rays(R, cx, cyi, r + 3, RAY_A, "ffd15c", "fff0a5")
	stamp(R, i, false)
	stamp(L, i)
	var P := {}
	for k in [[6, 8], [57, 12], [58, 52], [5, 55], [32, 4], [32, 60]]:
		dot2(P, k[0], k[1], "ffffff")
	stamp(P, i, false)

func sparkle_free(i: int, x: int, y: int, n: int, col: String, core: String) -> void:
	var L := {}
	sparkle(L, x, y, n, col, core)
	stamp(L, i, false)

# --- B: star-seed in a thin ring with two motes
func orb_b(i: int, st: int) -> void:
	var L := {}
	var cx := 32
	var cy := 33
	var shift := 1 if st == 0 else 0
	cy += shift
	# back half of ring then star then front half
	var ring_c := ["1d7774", "45c7b3"] if st == 0 else ["45c7b3", "a8f0e0"]
	var rx := 19.0 if st < 2 else 16.0
	var ry := 8.0 if st < 2 else 7.0
	var ring := {}
	for y in range(cy - 12, cy + 13):
		for x in range(cx - 22, cx + 23):
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			var d := nx * nx + ny * ny
			if d <= 1.0 and d >= 0.62:
				var col: String = ring_c[1] if (nx * -0.5 + ny * -0.9) > 0.0 else ring_c[0]
				ring[Vector2i(x, y)] = c(col)
	# tilt: shear ring slightly by shifting y with x
	var tilt := {}
	for k in ring.keys():
		var ky: int = k.y + int(round((k.x - cx) * -0.18))
		tilt[Vector2i(k.x, ky)] = ring[k]
	for k in tilt.keys():
		L[k] = tilt[k]
	# star seed: 4 point astroid
	var sr := 12.5 if st < 2 else 10.0
	var scol := ["4a2f63", "b5457a", "ff5a6e", "ff9ec4", "ffe0ee"] if st == 0 else ["b5457a", "ff5a6e", "ff9ec4", "ffe0ee", "ffffff"]
	var sthr := [0.28, 0.44, 0.60, 0.78]
	for y in range(cy - 13, cy + 14):
		for x in range(cx - 13, cx + 14):
			var nx := absf((x + 0.5 - cx) / sr)
			var ny := absf((y + 0.5 - cy) / sr)
			if pow(nx, 0.62) + pow(ny, 0.62) <= 1.0:
				var sx := (x + 0.5 - cx) / sr
				var sy := (y + 0.5 - cy) / sr
				put(L, x, y, pick(light_of(sx, sy) + 0.12, scol, sthr))
	# bright core
	var coreh := "ffd15c" if st == 0 else "fff0a5"
	put(L, cx - 1, cy - 1, "ffffff" if st > 0 else "ffe0ee")
	put(L, cx, cy - 1, coreh)
	put(L, cx - 1, cy, coreh)
	put(L, cx, cy, "c98a2e" if st == 0 else "ffd15c")
	# motes
	var ang: Array = [[0.9, 3.4], [2.2, 4.6], [0.2, 2.9]][st]
	for k in range(2):
		var a: float = ang[k]
		var mx := cx + roundi(cos(a) * rx)
		var my := cy + roundi(sin(a) * ry) + int(round(cos(a) * rx * -0.18))
		var mcol := "c9a8e0" if k == 0 else "ffd15c"
		var mdark := "7a4f96" if k == 0 else "c98a2e"
		put(L, mx, my, mcol)
		put(L, mx + 1, my, mcol)
		put(L, mx, my + 1, mdark)
		put(L, mx + 1, my + 1, mdark)
		if st > 0:
			put(L, mx - 1, my - 1, "ffffff")
	if st == 2:
		var R := {}
		rays(R, cx, cy, 15.0, RAY_A, "ffd15c", "fff0a5")
		stamp(R, i, false)
	stamp(L, i)
	if st == 1:
		sparkle_free(i, 9, 14, 2, "ffd15c", "fff0a5")
		sparkle_free(i, 54, 12, 1, "a8f0e0", "ffffff")
		sparkle_free(i, 52, 52, 2, "ffd15c", "fff0a5")
		sparkle_free(i, 12, 50, 1, "a8f0e0", "ffffff")
	if st == 2:
		var P := {}
		for k in [[6, 10], [56, 8], [58, 54], [5, 52], [31, 3], [31, 59]]:
			dot2(P, k[0], k[1], "ffffff")
		stamp(P, i, false)

# --- C: moon-pearl, crescent shine, pink-teal swirl
func orb_c(i: int, st: int) -> void:
	var L := {}
	var cx := 32
	var cy := 33 + (1 if st == 0 else 0)
	var r := 15.0 if st < 2 else 13.0
	var cols: Array
	if st == 0:
		cols = ["4a5d52", "6b7d6e", "8fa08f", "b4c2ae", "ffe0ee"]
	else:
		cols = ["c9a8e0", "ffe0ee", "ffe0ee", "ffffff", "ffffff"]
	disc(L, cx, cy, r, cols, [0.26, 0.46, 0.66, 0.90])
	# pearly rim shade lower right
	for y in range(cy - 16, cy + 17):
		for x in range(cx - 16, cx + 17):
			var nx := (x + 0.5 - cx) / r
			var ny := (y + 0.5 - cy) / r
			var d := nx * nx + ny * ny
			if d <= 1.0 and d > 0.78 and (nx + ny) > 0.55:
				put(L, x, y, "7a4f96" if st > 0 else "4a5d52")
	# swirl pink-teal, lower right interior
	var sc1 := "ff9ec4" if st > 0 else "b5457a"
	var sc2 := "45c7b3" if st > 0 else "1d7774"
	spiral(L, cx + 3, cy + 4, 7.0, 0.5, 1.0, 1.35, sc1, "ff5a6e" if st > 0 else "b5457a")
	spiral(L, cx + 3, cy + 4, 7.0, 0.5 + PI, 1.0, 1.35, sc2, "a8f0e0" if st > 0 else "1d7774")
	# crescent shine upper left: disc minus offset disc
	var hl := "ffffff" if st > 0 else "ffe0ee"
	for y in range(cy - 14, cy):
		for x in range(cx - 14, cx):
			var a := (x + 0.5 - (cx - 1.0)) / 11.0
			var b := (y + 0.5 - (cy - 1.0)) / 11.0
			var a2 := (x + 0.5 - (cx + 2.0)) / 11.0
			var b2 := (y + 0.5 - (cy + 2.0)) / 11.0
			if a * a + b * b <= 1.0 and a2 * a2 + b2 * b2 > 1.0:
				var nx := (x + 0.5 - cx) / r
				var ny := (y + 0.5 - cy) / r
				if nx * nx + ny * ny <= 0.80:
					put(L, x, y, hl)
	put(L, cx - 4, cy - 10, hl)
	if st == 2:
		var R := {}
		rays(R, cx, cy, r + 3, RAY_A, "ffd15c", "fff0a5")
		stamp(R, i, false)
	stamp(L, i)
	if st == 1:
		sparkle_free(i, 9, 13, 2, "ff9ec4", "ffffff")
		sparkle_free(i, 54, 14, 1, "a8f0e0", "ffffff")
		sparkle_free(i, 53, 53, 2, "ff9ec4", "ffffff")
		sparkle_free(i, 11, 51, 1, "a8f0e0", "ffffff")
	if st == 2:
		var P := {}
		for k in [[6, 10], [56, 8], [58, 54], [5, 52], [31, 3], [31, 59]]:
			dot2(P, k[0], k[1], "ffffff")
		stamp(P, i, false)

# ================================================================ HEARTBLOOMS (48x48)
const HR := ["b5457a", "ff5a6e", "ff9ec4", "ffe0ee"]
const HT := [0.34, 0.52, 0.72]
const HRB := ["ff5a6e", "ff9ec4", "ffe0ee", "ffffff"]
const HTB := [0.40, 0.62, 0.88]

func stem(L: Dictionary, x: int, y0: int, y1: int, curve: int = 0) -> void:
	for y in range(y0, y1 + 1):
		var off := 0
		if curve != 0:
			off = int(round(sin(float(y1 - y) / float(maxi(1, y1 - y0)) * PI) * curve))
		put(L, x + off, y, "3f8a40")
		put(L, x + off + 1, y, "1f4a2c")

func leaf(L: Dictionary, x: int, y: int, dirn: int, big: int = 1) -> void:
	# leaf growing out sideways and upward from (x,y)
	var lens := [4, 5, 5, 4, 2] if big == 1 else [3, 4, 3, 1]
	for k in range(lens.size()):
		for w in range(lens[k]):
			var px := x + dirn * (k + w)
			var py := y - k + (1 if w > lens[k] / 2 else 0)
			put(L, px, py, "86bb52" if w == 0 else ("52803a" if w >= lens[k] - 1 else "6fa044"))

func petal(L: Dictionary, cx: float, cy: float, rx: float, ry: float, lit: bool) -> void:
	ellipse(L, cx, cy, rx, ry, ["8a5a1e", "c98a2e", "ffd15c", "fff0a5", "fff0a5"], [0.30, 0.50, 0.72, 0.9])

# --- A: golden bud opens into a heart-shaped bloom
func heart_a(i: int, st: int) -> void:
	var L := {}
	stem(L, 24, 31, 46)
	leaf(L, 25, 42, 1)
	leaf(L, 23, 38, -1, 0)
	if st == 0:
		# closed bud: teardrop with petal seams and sepals
		for y in range(12, 36):
			var t := float(y - 12) / 23.0
			var hw := 0.0
			if t < 0.15:
				hw = 1.0 + t * 20.0
			else:
				hw = 4.0 + sin((t - 0.15) / 0.85 * PI) * 6.0 + (0.0 if t < 0.8 else -(t - 0.8) * 8.0)
			for x in range(int(24 - hw - 1), int(24 + hw + 2)):
				var nx := (x + 0.5 - 24.0) / maxf(hw, 1.0)
				var ny := (y + 0.5 - 24.0) / 12.0
				if absf(nx) <= 1.0:
					put(L, x, y, pick(light_of(nx, ny) + 0.05, ["8a5a1e", "c98a2e", "ffd15c", "fff0a5"], [0.34, 0.52, 0.74]))
		# petal seams
		for y in range(17, 33):
			put(L, 24, y, "c98a2e")
		for y in range(21, 31):
			if y % 3 != 0:
				put(L, 20, y, "c98a2e")
			if y % 3 != 0:
				put(L, 28, y, "8a5a1e")
		# sepals
		for k in range(5):
			put(L, 21 - k + (k / 2), 34 - k, "3f8a40")
			put(L, 27 + k - (k / 2), 34 - k, "2f6b3a")
		put(L, 24, 34, "3f8a40")
		put(L, 23, 34, "6fa044")
		put(L, 25, 34, "2f6b3a")
		put(L, 22, 33, "6fa044")
		put(L, 26, 33, "2f6b3a")
		# tip of pink peeking
		put(L, 24, 11, "ff9ec4")
		put(L, 24, 12, "ff5a6e")
		stamp(L, i)
		return
	# gold petals behind heart
	var yb := 29.0 if st == 1 else 28.0
	petal(L, 14.0, yb - 2.0, 6.0, 8.0, true)
	petal(L, 34.0, yb - 2.0, 6.0, 8.0, false)
	petal(L, 24.0, yb - 7.0, 6.0, 8.0, true)
	for y in range(33, 36):
		for x in range(22, 27):
			put(L, x, y, "3f8a40" if y == 33 else "2f6b3a")
	heart(L, 24.0, 21.0 if st == 1 else 20.0, 8.0 if st == 1 else 9.5, HR if st == 1 else HRB, HT if st == 1 else HTB, "ffffff")
	if st == 1:
		stamp(L, i)
		sparkle_free48(i, 7, 7, 1, "ffd15c", "fff0a5")
		sparkle_free48(i, 41, 10, 1, "ffd15c", "fff0a5")
	else:
		# collect: flash — overlay big sparkles, no outline on them
		stamp(L, i)
		sparkle_free48(i, 24, 5, 3, "fff0a5", "ffffff")
		sparkle_free48(i, 6, 14, 2, "ffd15c", "fff0a5")
		sparkle_free48(i, 42, 14, 2, "ffd15c", "fff0a5")
		sparkle_free48(i, 8, 32, 1, "ff9ec4", "ffffff")
		sparkle_free48(i, 40, 33, 1, "ff9ec4", "ffffff")
		for k in [[3, 6], [45, 5], [4, 24], [44, 25], [14, 3], [34, 2]]:
			var P := {}
			put(P, k[0], k[1], "ffffff")
			stamp(P, i, false)

func sparkle_free48(i: int, x: int, y: int, n: int, col: String, core: String) -> void:
	sparkle_free(i, x, y, n, col, core)

# --- B: heart-shaped dewdrop in a leaf cup
func cupleaf(L: Dictionary, cx: float, cy: float, rx: float, ry: float, tilt: float, side: int) -> void:
	# a leaf blade as an ellipse rotated by tilt; filled with greens, light upper-left
	for y in range(int(cy - rx - 2), int(cy + rx + 3)):
		for x in range(int(cx - rx - 2), int(cx + rx + 3)):
			var dx := x + 0.5 - cx
			var dy := y + 0.5 - cy
			var u := dx * cos(tilt) + dy * sin(tilt)
			var v := -dx * sin(tilt) + dy * cos(tilt)
			var nx := u / rx
			var ny := v / ry
			if nx * nx + ny * ny <= 1.0:
				var col := pick(0.5 - 0.35 * (dx / rx) - 0.5 * (dy / rx) - 0.0 * side, ["1f4a2c", "2f6b3a", "52803a", "6fa044", "a6dc6c"], [0.28, 0.44, 0.60, 0.80])
				if absf(ny) < 0.12 and nx > -0.7:
					col = "86bb52" if nx < 0.5 else "6fa044"
				put(L, x, y, col)

func heart_b(i: int, st: int) -> void:
	var L := {}
	if st == 0:
		# small drop low, leaves folded up around it
		heart(L, 24.0, 28.0, 6.5, ["b5457a", "ff9ec4", "ffe0ee", "ffffff"], [0.30, 0.55, 0.80], "ffffff")
		cupleaf(L, 15.0, 34.0, 10.0, 4.0, -1.0, -1)
		cupleaf(L, 33.0, 34.0, 10.0, 4.0, 1.0, 1)
		put(L, 24, 40, "2f6b3a")
		stem(L, 24, 40, 46)
		stamp(L, i)
		sparkle_free(i, 24, 11, 1, "ffe0ee", "ffffff")
		return
	var s := 9.0 if st == 1 else 10.0
	cupleaf(L, 12.0, 37.0, 11.0, 4.0, -0.35, -1)
	cupleaf(L, 36.0, 37.0, 11.0, 4.0, 0.35, 1)
	stem(L, 24, 37, 46)
	heart(L, 24.0, 22.0, s, ["b5457a", "ff5a6e", "ff9ec4", "ffe0ee"] if st == 1 else ["ff5a6e", "ff9ec4", "ffe0ee", "ffffff"], HTB, "ffffff")
	# gold glint rim
	put(L, 33, 14, "ffd15c")
	put(L, 34, 15, "ffd15c")
	stamp(L, i)
	if st == 1:
		sparkle_free(i, 8, 12, 1, "ffd15c", "fff0a5")
		sparkle_free(i, 40, 8, 2, "ffd15c", "fff0a5")
	else:
		# splash droplets and flash
		var P := {}
		for k in [[8, 24], [40, 22], [5, 14], [43, 12], [12, 6], [36, 4]]:
			put(P, k[0], k[1], "ffe0ee")
			put(P, k[0] + 1, k[1], "ff9ec4")
			put(P, k[0], k[1] + 1, "ff9ec4")
		stamp(P, i, false)
		sparkle_free(i, 24, 5, 3, "fff0a5", "ffffff")
		sparkle_free(i, 8, 36, 1, "ffd15c", "fff0a5")
		sparkle_free(i, 41, 36, 1, "ffd15c", "fff0a5")

# --- C: glowing heart-shaped seed pod with vine curls
func heart_c(i: int, st: int) -> void:
	var L := {}
	var gr := ["1f4a2c", "2f6b3a", "52803a", "6fa044", "86bb52"]
	var gt := [0.30, 0.46, 0.62, 0.80]
	# vines first (behind)
	var vc := "3f8a40"
	if st == 0:
		heart(L, 24.0, 24.0, 10.0, gr, gt)
		# gold seam down the middle
		for y in range(15, 36):
			put(L, 24, y, "c98a2e") if y % 2 == 0 else put(L, 24, y, "ffd15c")
		spiral(L, 9.0, 36.0, 5.0, 0.0, 1.0, 1.5, vc, "86bb52")
		spiral(L, 39.0, 36.0, 5.0, PI, -1.0, 1.5, vc, "86bb52")
		line(L, 14, 32, 10, 34, vc)
		line(L, 34, 32, 38, 34, vc)
		stem(L, 24, 36, 46)
		stamp(L, i)
		sparkle_free(i, 24, 6, 1, "ffd15c", "fff0a5")
		return
	spiral(L, 8.0, 32.0, 6.0, 0.0, 1.0, 1.7, vc, "a6dc6c")
	spiral(L, 40.0, 32.0, 6.0, PI, -1.0, 1.7, vc, "a6dc6c")
	line(L, 14, 30, 11, 33, vc)
	line(L, 34, 30, 37, 33, vc)
	stem(L, 24, 36, 46)
	var sr := 10.0 if st == 1 else 8.0
	if st == 1:
		heart(L, 24.0, 24.0, 10.0, gr, gt)
		# inner glowing seed heart, pod splits around it
		heart(L, 24.0, 24.5, 6.2, ["b5457a", "ff5a6e", "ff9ec4", "ffe0ee"], HT, "ffffff")
		# pod rim gold highlights
		put(L, 15, 16, "ffd15c")
		put(L, 14, 17, "c98a2e")
		put(L, 33, 16, "ffd15c")
	else:
		# pod halves fall away, seed floats bright
		for y in range(26, 38):
			for x in range(10, 38):
				if in_heart((x + 0.5 - 24.0) / 10.0, -(y + 0.5 - 28.0) / 10.0 + 0.12) and (x < 20 or x > 28) and y > 30:
					put(L, x, y, pick(light_of((x - 24.0) / 10.0, (y - 30.0) / 10.0) + 0.0, gr, gt))
		heart(L, 24.0, 20.0, 9.0, ["ff5a6e", "ff9ec4", "ffe0ee", "ffffff"], HTB, "ffffff")
	stamp(L, i)
	if st == 1:
		sparkle_free(i, 24, 5, 1, "ffd15c", "fff0a5")
		sparkle_free(i, 7, 12, 1, "ffd15c", "fff0a5")
		sparkle_free(i, 41, 12, 1, "ffd15c", "fff0a5")
	else:
		sparkle_free(i, 24, 4, 3, "fff0a5", "ffffff")
		sparkle_free(i, 6, 12, 2, "ffd15c", "fff0a5")
		sparkle_free(i, 42, 12, 2, "ffd15c", "fff0a5")
		sparkle_free(i, 8, 26, 1, "ff9ec4", "ffffff")
		sparkle_free(i, 40, 26, 1, "ff9ec4", "ffffff")

# ================================================================ preview
func make_preview(fname: String, names: Array) -> void:
	var sc := 3
	var gap := 10
	var cw: int = 0
	var chh: int = 0
	var rows: Array = []
	for sh in sheets:
		if names.has(sh["name"]):
			rows.append(sh)
	cw = rows[0]["cw"]
	chh = rows[0]["ch"]
	var W := gap + 3 * (cw * sc + gap) + 3 * (cw + gap) + gap
	var H := gap + rows.size() * (chh * sc + gap)
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color8(11, 21, 18))
	var y := gap
	for sh in rows:
		var si: Image = sh["img"]
		var x := gap
		for f in range(3):
			img.fill_rect(Rect2i(x, y, cw * sc, chh * sc), Color8(20, 35, 31))
			for py in range(chh):
				for px in range(cw):
					var pc: Color = si.get_pixel(f * cw + px, py)
					if pc.a > 0.5:
						img.fill_rect(Rect2i(x + px * sc, y + py * sc, sc, sc), pc)
			x += cw * sc + gap
		# 1x copies for small-size reading
		for f in range(3):
			img.fill_rect(Rect2i(x, y, cw, chh), Color8(20, 35, 31))
			for py in range(chh):
				for px in range(cw):
					var pc: Color = si.get_pixel(f * cw + px, py)
					if pc.a > 0.5:
						img.set_pixel(x + px, y + py, pc)
			x += cw + gap
		y += chh * sc + gap
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + fname))
	print("wrote ", fname, " ", W, "x", H)

func _init() -> void:
	var orbs := [["dream_orb_a_cloud", "a"], ["dream_orb_b_starring", "b"], ["dream_orb_c_pearl", "c"]]
	for o in orbs:
		new_sheet(64, 64)
		for st in range(3):
			match o[1]:
				"a": orb_a(st, st)
				"b": orb_b(st, st)
				"c": orb_c(st, st)
		save_sheet(o[0], ["idle", "lit", "burst"], [32, 32])
	var hearts := [["heartbloom_a_bud", "a"], ["heartbloom_b_dewdrop", "b"], ["heartbloom_c_seedpod", "c"]]
	for o in hearts:
		new_sheet(48, 48)
		for st in range(3):
			match o[1]:
				"a": heart_a(st, st)
				"b": heart_b(st, st)
				"c": heart_c(st, st)
		save_sheet(o[0], ["bud", "open", "collect"], [24, 46])
	make_preview("_preview_orbs.png", ["dream_orb_a_cloud", "dream_orb_b_starring", "dream_orb_c_pearl"])
	make_preview("_preview_hearts.png", ["heartbloom_a_bud", "heartbloom_b_dewdrop", "heartbloom_c_seedpod"])
	quit()
