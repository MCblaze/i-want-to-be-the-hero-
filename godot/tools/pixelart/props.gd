extends SceneTree
# Deterministic pixel-art generator for the Level 1 props family.
# Run: Godot --headless --path godot --script res://tools/pixelart/props.gd
# Output: res://assets/pixelart/props/<name>.png + .json and _preview.png
# Provenance: authored procedurally, no external source; rights UNKNOWN.
# Only palette colours, hard alpha, 1px 0a0f0d outline, light from the upper left.

const OUT_DIR := "res://assets/pixelart/props/"
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const OUTLINE := "0a0f0d"

var S: Image
var CW := 0
var CH := 0
var COLS := 1
var ROWS := 1
var _cc := {}
var sheets: Array = []

# ---------------------------------------------------------------- helpers
func c(h: String) -> Color:
	if not _cc.has(h):
		_cc[h] = Color8(h.substr(0, 2).hex_to_int(), h.substr(2, 2).hex_to_int(), h.substr(4, 2).hex_to_int(), 255)
	return _cc[h]

func hs(x: int, y: int, s: int) -> int:
	var v: int = x * 374761393 + y * 668265263 + s * 1274126177
	v = (v ^ (v >> 13)) * 1274126177
	return (v ^ (v >> 16)) & 0x7fffffff

func bayer(x: int, y: int) -> float:
	return (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0

# cols has thr.size()+1 entries; v rising picks later colours; ordered dither near thresholds.
func ramp(v: float, x: int, y: int, cols: Array, thr: Array, w: float) -> Color:
	var res: String = cols[0]
	for i in range(thr.size()):
		var t: float = thr[i]
		if v >= t + w:
			res = cols[i + 1]
		elif v > t - w:
			var f: float = (v - (t - w)) / (2.0 * w)
			res = cols[i + 1] if f > bayer(x, y) else cols[i]
			break
		else:
			break
	return c(res)

func new_sheet(cw: int, ch: int, cols: int, rows: int) -> void:
	CW = cw
	CH = ch
	COLS = cols
	ROWS = rows
	S = Image.create_empty(cw * cols, ch * rows, false, Image.FORMAT_RGBA8)
	S.fill(Color(0, 0, 0, 0))

func origin(i: int) -> Vector2i:
	return Vector2i((i % COLS) * CW, (i / COLS) * CH)

func put(L: Dictionary, x: int, y: int, col: Color) -> void:
	L[Vector2i(x, y)] = col

func rect(L: Dictionary, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			L[Vector2i(x, y)] = col

func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < CW and p.y < CH

func direct(i: int, x: int, y: int, col: Color) -> void:
	var p := Vector2i(x, y)
	if inside(p):
		S.set_pixelv(origin(i) + p, col)

# Paint a layer into frame i: 1px outline around it first, then its pixels.
func stamp(L: Dictionary, i: int, outline: bool = true) -> void:
	var o := origin(i)
	if outline:
		for k in L.keys():
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = k + d
				if not L.has(n) and inside(n):
					S.set_pixelv(o + n, c(OUTLINE))
	for k in L.keys():
		if inside(k):
			S.set_pixelv(o + k, L[k])

func save_sheet(sname: String, frames: Array, fps: int, pivot: Array, looped: bool = true) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var fl: Array = []
	for f in frames:
		fl.append({"name": f[0], "clip": f[1]})
	var meta := {
		"cell": [CW, CH], "columns": COLS, "rows": ROWS, "frames": fl, "fps": fps,
		"loop": looped, "pivot": pivot,
		"provenance": "authored procedurally by a Claude worker, no external source; rights UNKNOWN",
	}
	S.save_png(ProjectSettings.globalize_path(OUT_DIR + sname + ".png"))
	var fa := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + sname + ".json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "\t") + "\n")
	fa.close()
	sheets.append({"name": sname, "img": S.duplicate(), "meta": meta})
	print("wrote ", sname, " ", S.get_width(), "x", S.get_height())

# ---------------------------------------------------------------- stone
func stone_color(x: int, y: int, x0: int, x1: int, y0: int, y1: int) -> Color:
	var u: float = float(x - x0) / float(maxi(1, x1 - x0))
	var col: Color = ramp(u, x, y, ["6b7d6e", "4a5d52", "2d4337"], [0.26, 0.74], 0.09)
	var r: int = (y - y0) / 10
	var joint: bool = (y - y0) % 10 == 9 and y != y1
	if (x - x0 + (r % 2) * 6) % 12 == 5 and (y - y0) % 10 != 9:
		joint = true
	if joint and y != y0:
		col = c("2d4337") if u > 0.3 else c("4a5d52")
	var h: int = hs(x, y, 3)
	if not joint:
		if h % 17 == 0:
			col = c("2d4337") if u > 0.3 else c("4a5d52")
		elif h % 23 == 0 and u < 0.55:
			col = c("8fa08f")
	if y == y0:
		col = c("8fa08f") if u < 0.75 else c("6b7d6e")
	if y == y1:
		col = c("2d4337")
	return col

# ---------------------------------------------------------------- lantern
func flame_rows(fi: int) -> Array:
	# [width, x offset] from the bottom row upward
	var fr := [
		[[5, 0], [7, 0], [7, 0], [6, 0], [6, 0], [5, 0], [5, -1], [4, -1], [3, -1], [2, -1], [1, -1]],
		[[5, 0], [7, 0], [7, 0], [7, 0], [6, 0], [6, 0], [5, 0], [5, 1], [4, 1], [3, 1], [2, 1], [1, 2]],
		[[5, 0], [7, 0], [7, 0], [6, 0], [6, 0], [5, 0], [4, 0], [3, 0], [2, 1], [1, 1]],
		[[5, 0], [7, 0], [7, 0], [7, 0], [6, -1], [5, -1], [5, -1], [4, -2], [3, -2], [2, -2], [1, -3]],
	]
	return fr[fi]

func draw_lantern(i: int, lit: bool, fi: int) -> void:
	var L := {}
	# stone post, cap and base block
	for y in range(40, 84):
		for x in range(18, 30):
			put(L, x, y, stone_color(x, y, 18, 29, 40, 83))
	for y in range(34, 40):
		for x in range(16, 32):
			put(L, x, y, stone_color(x, y, 16, 31, 34, 39))
	for y in range(84, 95):
		for x in range(13, 35):
			put(L, x, y, stone_color(x, y, 13, 34, 84, 94))
	L.erase(Vector2i(13, 84)); L.erase(Vector2i(34, 84)); L.erase(Vector2i(16, 34)); L.erase(Vector2i(31, 34))
	# moss and tufts
	for x in range(14, 34):
		var h: int = hs(x, 0, 11)
		if h % 3 == 0 and L.has(Vector2i(x, 84)):
			put(L, x, 84, c("3f8a40"))
			if h % 2 == 0:
				put(L, x, 85, c("52803a"))
	for y in range(56, 84):
		var h2: int = hs(18, y, 5)
		if h2 % 6 == 0:
			put(L, 18, y, c("3f8a40"))
			if h2 % 2 == 0:
				put(L, 19, y, c("52803a"))
	for p in [[14, 93], [14, 92], [15, 93], [33, 93], [33, 92], [32, 93], [20, 94]]:
		put(L, p[0], p[1], c("3f8a40") if (p[0] + p[1]) % 2 == 0 else c("6fa044"))
	# wooden arm and brace
	for x in range(30, 52):
		put(L, x, 33, c("8a6a3e") if x % 4 != 3 else c("5e4628"))
		put(L, x, 34, c("5e4628"))
		put(L, x, 35, c("5e4628") if x % 5 != 1 else c("3e2a1a"))
		put(L, x, 36, c("3e2a1a"))
	for k in range(0, 11):
		put(L, 30 + k, 47 - k, c("5e4628"))
		put(L, 30 + k, 48 - k, c("3e2a1a"))
	stamp(L, i)
	# hanging lantern
	var G := {}
	var roof := [[47, 49, 41], [45, 51, 42], [43, 53, 43], [41, 55, 44]]
	for r in roof:
		for x in range(r[0], r[1] + 1):
			var u: float = float(x - r[0]) / float(r[1] - r[0])
			var col: Color = c("8a6a3e") if u < 0.25 else (c("5e4628") if u < 0.7 else c("3e2a1a"))
			if r[2] == 44:
				col = c("5e4628") if u < 0.5 else c("3e2a1a")
			put(G, x, r[2], col)
	rect(G, 41, 45, 55, 45, c("3e2a1a"))
	for y in range(46, 63):
		put(G, 42, y, c("8a6a3e") if y % 5 != 4 else c("5e4628"))
		put(G, 54, y, c("3e2a1a"))
		for x in range(43, 54):
			var col2: Color
			if lit:
				var d: float = sqrt(pow((x + 0.5 - 48.5) / 5.5, 2.0) + pow((y - 55.0) / 9.0, 2.0))
				col2 = ramp(1.0 - d, x, y, ["8a5a1e", "c98a2e"], [0.22 + 0.04 * float(fi % 2)], 0.2)
			else:
				col2 = ramp(float(x - 43) / 10.0 + float(hs(x, y, 2) % 5) * 0.03, x, y, ["203329", "2d4337"], [0.42], 0.3)
			put(G, x, y, col2)
	rect(G, 41, 63, 55, 64, c("5e4628"))
	rect(G, 43, 65, 53, 65, c("3e2a1a"))
	rect(G, 41, 63, 55, 63, c("8a6a3e"))
	rect(G, 46, 66, 50, 66, c("3e2a1a"))
	rect(G, 47, 67, 49, 67, c("3e2a1a"))
	rect(G, 41, 64, 55, 64, c("3e2a1a"))
	put(G, 42, 63, c("b08a50"))
	# glass streak and wick
	for y in range(47, 51):
		put(G, 44, y, c("ffd15c") if lit else c("4a5d52"))
	put(G, 45, 47, c("fff0a5") if lit else c("6b7d6e"))
	put(G, 48, 62, c("3e2a1a")); put(G, 49, 62, c("3e2a1a"))
	if lit:
		var rows: Array = flame_rows(fi)
		for r in range(rows.size()):
			var w: int = rows[r][0]
			var y: int = 61 - r
			var left: int = 48 - (w - 1) / 2 + rows[r][1]
			for k in range(w):
				var edge: int = mini(k, w - 1 - k)
				var col3: Color
				if edge == 0 and w >= 3 and r < rows.size() - 1:
					col3 = c("c98a2e")
				elif edge >= 2 and r < 8:
					col3 = c("fff0a5")
				else:
					col3 = c("ffd15c")
				if r == 0 and edge >= 1 and w >= 5:
					col3 = c("fff0a5") if edge >= 2 else c("ffd15c")
				put(G, left + k, y, col3)
		var spark := [null, [49, 47, "ffd15c"], [50, 49, "c98a2e"], [47, 48, "ffd15c"]]
		if spark[fi] != null:
			put(G, spark[fi][0], spark[fi][1], c(spark[fi][2]))
		if fi == 1:
			put(G, 46, 49, c("ffd15c"))
	stamp(G, i)
	for y in range(37, 41):
		direct(i, 48, y, c("8fa08f") if y % 2 == 1 else c("4a5d52"))

func make_lantern() -> void:
	new_sheet(64, 96, 5, 1)
	draw_lantern(0, false, 0)
	for f in range(4):
		draw_lantern(f + 1, true, f)
	save_sheet("lantern", [["unlit", "unlit"], ["lit_1", "lit"], ["lit_2", "lit"], ["lit_3", "lit"], ["lit_4", "lit"]], 8, [24, 95])

# ---------------------------------------------------------------- marshmallow
func draw_marshmallow(i: int, a: float, H: int, shear: float, kind: int, zdy: int) -> void:
	var L := {}
	var cx := 64.0
	var base := 62
	var top: int = base - H + 1
	var n := 2.3
	for y in range(top, base + 1):
		var u: float = (float(y - top) + 0.5) / float(H)
		var hw: float = a * pow(1.0 - pow(1.0 - u, n), 1.0 / n)
		if y == base:
			hw -= 3.0
		elif y == base - 1:
			hw -= 1.5
		var sx: float = shear * pow(1.0 - u, 1.5)
		var x0: int = int(round(cx + sx - hw))
		var x1: int = int(round(cx + sx + hw)) - 1
		for x in range(x0, x1 + 1):
			var p: float = (float(x) + 0.5 - (cx + sx)) / a
			var q: float = float(y - base) / float(H)
			var nz: float = sqrt(maxf(0.0, 1.0 - p * p - q * q))
			var v: float = -0.5 * p - 0.6 * q + 0.62 * nz
			v += 0.12 if q < -0.7 else 0.0
			if y >= base - 1:
				v -= 0.3
			var col: Color = ramp(v, x, y, ["b5457a", "ff9ec4", "ffe0ee", "ffffff"], [0.3, 0.68, 0.97], 0.08)
			if v > 1.05:
				col = c("ffffff")
			var h: int = hs(x, y, 9)
			if h % 41 == 0 and col == c("ff9ec4"):
				col = c("ffe0ee")
			put(L, x, y, col)
	# face
	var uf := 0.4
	var fx: int = int(round(cx + shear * pow(1.0 - uf, 1.5)))
	var fy: int = top + int(round(float(H) * 0.42))
	var ex: int = int(round(a * 0.36))
	var dark := c("3a2f33")
	var blush := c("ff5a6e")
	var eye: Array
	match kind:
		0: eye = [0, 1, 1, 1, 1, 1, 0]
		1: eye = [0, 0, 0, 0, 0]
		_: eye = [1, 0, 0, 0, 1]
	var ew: int = eye.size()
	for sgn in [-1, 1]:
		var ecx: int = fx + sgn * ex
		for k in range(ew):
			put(L, ecx - ew / 2 + k, fy + eye[k], dark)
		if kind == 0:
			put(L, ecx + sgn * 4, fy + 1, dark) # lash tick
		# blush
		var bx: int = fx + sgn * (ex + 5)
		for k in range(5):
			if k % 2 == 0:
				put(L, bx - 2 + k, fy + 4, blush)
			else:
				put(L, bx - 2 + k, fy + 5, blush)
		# cheek highlight
	match kind:
		0:
			put(L, fx, fy + 4, dark); put(L, fx + 1, fy + 4, dark)
			put(L, fx, fy + 5, c("b5457a")); put(L, fx + 1, fy + 5, c("b5457a"))
		1:
			put(L, fx - 1, fy + 4, dark); put(L, fx, fy + 4, dark); put(L, fx + 1, fy + 4, dark)
		_:
			rect(L, fx - 1, fy + 4, fx + 1, fy + 6, dark)
			put(L, fx, fy + 5, c("ff5a6e"))
	stamp(L, i)
	if zdy > -100:
		draw_z(i, int(cx) + 28, 16 + zdy)

func draw_z(i: int, x: int, y: int) -> void:
	var Z := {}
	var rows := ["11111", "00010", "00100", "01000", "11111"]
	for r in range(5):
		for k in range(5):
			if rows[r][k] == "1":
				put(Z, x + k, y + r, c("c9a8e0") if r < 3 else c("7a4f96"))
	var rows2 := ["111", "010", "111"]
	for r in range(3):
		for k in range(3):
			if rows2[r][k] == "1":
				put(Z, x + 8 + k, y - 7 + r, c("c9a8e0"))
	stamp(Z, i)

func make_marshmallow() -> void:
	new_sheet(128, 64, 4, 2)
	draw_marshmallow(0, 46.0, 38, 0.0, 0, 0)       # idle
	draw_marshmallow(1, 54.0, 26, 0.0, 1, -1000)   # squash
	draw_marshmallow(2, 39.0, 52, 0.0, 2, -1000)   # stretch
	draw_marshmallow(3, 49.0, 34, -2.0, 0, 3)      # wobble 1 (overshoot squash, lean)
	draw_marshmallow(4, 43.0, 43, 2.5, 0, -2)      # wobble 2
	draw_marshmallow(5, 47.0, 36, -1.5, 0, 1)      # wobble 3
	draw_marshmallow(6, 45.0, 40, 1.0, 0, -1)      # wobble 4
	save_sheet("marshmallow", [["idle", "idle"], ["squash", "squash"], ["stretch", "stretch"],
		["wobble_1", "wobble"], ["wobble_2", "wobble"], ["wobble_3", "wobble"], ["wobble_4", "wobble"]], 12, [64, 63])

# ---------------------------------------------------------------- hero seed
func draw_seed(i: int, wk: float, ridge: float, spark: Array) -> void:
	var L := {}
	var cx := 16.0
	var top := 3
	var girdle := 13
	var bot := 28
	for y in range(top, bot + 1):
		var hw: float
		if y <= girdle:
			hw = wk * float(y - top + 1) / float(girdle - top + 1)
		else:
			hw = wk * float(bot - y + 1) / float(bot - girdle + 1)
		var xl: int = int(round(cx - hw))
		var xr: int = int(round(cx + hw)) - 1
		if xr < xl:
			xr = xl
			xl = xl
		var rx: float = cx + ridge * hw
		for x in range(xl, xr + 1):
			var left: bool = float(x) + 0.5 < rx
			var upper: bool = y <= girdle
			var col: Color
			if upper:
				col = c("fff0a5") if left else c("ffd15c")
				if left and x == xl and y >= top + 2 and y < girdle - 1:
					col = c("ffffff") if y < top + 6 else c("fff0a5")
			else:
				col = c("ffd15c") if left else c("c98a2e")
				if y >= bot - 2:
					col = c("c98a2e") if left else c("8a5a1e")
				if (not left) and x == xr and y > girdle + 1:
					col = c("8a5a1e")
			if y == girdle and xr - xl >= 3:
				col = c("fff0a5") if left else c("ffd15c")
				if (x + y) % 2 == 0:
					col = c("ffd15c") if left else c("c98a2e")
			if y == top:
				col = c("ffffff")
			put(L, x, y, col)
		# ridge highlight
		var rxi: int = int(floor(rx))
		if xr - xl >= 4 and L.has(Vector2i(rxi, y)) and y > top and y < bot - 1:
			put(L, rxi, y, c("fff0a5") if y <= girdle else c("ffd15c"))
	stamp(L, i)
	for s in spark:
		var sx: int = s[0]
		var sy: int = s[1]
		direct(i, sx, sy, c("ffffff"))
		direct(i, sx - 1, sy, c("fff0a5")); direct(i, sx + 1, sy, c("fff0a5"))
		direct(i, sx, sy - 1, c("fff0a5")); direct(i, sx, sy + 1, c("fff0a5"))

func make_hero_seed() -> void:
	new_sheet(32, 32, 4, 1)
	draw_seed(0, 8.0, 0.0, [[5, 9]])
	draw_seed(1, 5.6, 0.35, [[27, 8], [6, 25]])
	draw_seed(2, 2.4, -0.2, [[26, 22]])
	draw_seed(3, 5.6, -0.35, [[5, 21], [26, 6]])
	save_sheet("hero_seed", [["spin_1", "spin"], ["spin_2", "spin"], ["spin_3", "spin"], ["spin_4", "spin"]], 8, [16, 30])

# ---------------------------------------------------------------- thorn crystals
const CRYSTALS := [
	# x0, x1, base y, tip x, tip y, ridge fraction, pulse phase
	[6, 17, 43, 3, 17, 0.45, 0.05],
	[47, 58, 43, 61, 20, 0.5, -0.04],
	[17, 29, 43, 21, 3, 0.42, 0.0],
	[33, 46, 43, 40, 7, 0.5, 0.07],
	[25, 38, 45, 31, 19, 0.45, 0.03],
	[12, 22, 45, 15, 29, 0.45, -0.06],
	[40, 51, 45, 46, 28, 0.5, 0.05],
]

func draw_crystal(L: Dictionary, cr: Array, s: float, strength: float, vein_idle: bool) -> void:
	var x0: int = cr[0]
	var x1: int = cr[1]
	var by: int = cr[2]
	var tx: int = cr[3]
	var ty: int = cr[4]
	var rf: float = cr[5]
	var ridge_base: float = float(x0) + float(x1 - x0) * rf
	# bodies run on past the nominal base down to the cell bottom (y 47) so they merge with the bed
	for y in range(ty, 48):
		var t: float = float(y - ty) / float(by - ty)
		var lx: float = float(tx) + (float(x0) - float(tx)) * t
		var rx: float = float(tx) + (float(x1) - float(tx)) * t
		var xr: float = float(tx) + (ridge_base - float(tx)) * t
		var xl: int = int(floor(lx))
		var xe: int = int(ceil(rx)) - 1
		if y == ty:
			xe = xl
		for x in range(xl, xe + 1):
			var col: Color
			var left: bool = float(x) + 0.5 < xr
			if left:
				col = c("7a4f96")
				if x <= xl + 1 and t < 0.7:
					col = c("c9a8e0") if (x == xl or (y + x) % 2 == 0) else c("7a4f96")
				if t < 0.12:
					col = c("c9a8e0")
			else:
				col = c("4a2f63")
				if x >= xe - 1 and t > 0.1:
					col = c("3a2f33") if (x == xe or (x + y) % 2 == 0) else c("4a2f63")
				if t < 0.1:
					col = c("7a4f96")
			if absf(float(x) + 0.5 - xr) < 0.8 and t > 0.12 and t < 0.8 and y % 2 == 0:
				col = c("c9a8e0") if left else c("7a4f96")
			# pink pulse in the core
			var f: float = 1.0 - t
			var halfw: float = (rx - lx) * 0.5
			if strength > 0.0:
				var d: float = absf(f - s)
				var dx: float = absf(float(x) + 0.5 - xr)
				var cw2: float = maxf(0.6, halfw * 0.42)
				if d < 0.16 and dx <= cw2 and t < 0.9:
					if d < 0.045 and dx <= cw2 * 0.6:
						col = c("ffe0ee")
					elif d < 0.09:
						col = c("ff9ec4")
					elif (x + y) % 2 == 0:
						col = c("ff5a6e")
					else:
						col = c("b5457a")
				elif d < 0.2 and dx <= cw2 and (x + y) % 2 == 0:
					col = c("b5457a")
				# tip glow when the pulse arrives
				if s > 0.8 and t < 0.1:
					col = c("ffe0ee") if s > 0.9 else c("ff9ec4")
			elif vein_idle and t > 0.5 and t < 0.85 and dx_ok(x, xr) and y % 2 == 1:
				col = c("b5457a")
			put(L, x, y, col)

func dx_ok(x: int, xr: float) -> bool:
	return absf(float(x) + 0.5 - xr) < 0.8

func thorn_top(x: int) -> int:
	# bed top edge; flat at both cell edges so neighbouring cells meet without a step
	if x <= 3 or x >= 60:
		return 41
	return 40 + ((x * 5 + x / 3) % 4) / 2

func draw_thorns(i: int, s: float, strength: float) -> void:
	var L := {}
	# crystal bed: faceted shards spanning the full cell width, same palette as the crystals
	for x in range(0, 64):
		var top: int = thorn_top(x)
		for y in range(top, 48):
			var col: Color = c("7a4f96") if ((x + y * 2) % 10) < 5 else c("4a2f63")
			if y == top:
				col = c("c9a8e0") if x % 3 != 0 else c("7a4f96")
			elif y == top + 1 and ((x + y * 2) % 10) < 5 and x % 2 == 0:
				col = c("c9a8e0")
			put(L, x, y, col)
	for cr in CRYSTALS:
		var ss: float = s + float(cr[6])
		draw_crystal(L, cr, ss, strength, strength == 0.0)
	# grounding: the lower rows of bed and crystals deepen together, no separate line
	for y in range(44, 48):
		var dk: float = float(y - 43) / 5.0
		for x in range(0, 64):
			var p := Vector2i(x, y)
			if not L.has(p) or dk <= bayer(x, y):
				continue
			var cur: Color = L[p]
			if cur == c("7a4f96") or cur == c("c9a8e0"):
				L[p] = c("4a2f63")
			elif cur == c("4a2f63"):
				L[p] = c("3a2f33")
	stamp(L, i)

func make_thorns() -> void:
	new_sheet(64, 48, 5, 1)
	draw_thorns(0, 0.0, 0.0)
	var ps := [0.12, 0.38, 0.66, 0.96]
	for k in range(4):
		draw_thorns(k + 1, ps[k], 1.0)
	save_sheet("thorn_crystals", [["idle", "idle"], ["pulse_1", "pulse"], ["pulse_2", "pulse"], ["pulse_3", "pulse"], ["pulse_4", "pulse"]], 8, [32, 47])

# ---------------------------------------------------------------- flowers
func petal_flower(L: Dictionary, cx: float, cy: float, n: int, rot: float, dist: float, rx: float, ry: float, cols: Array, cr: float) -> void:
	for y in range(int(cy) - 9, int(cy) + 10):
		for x in range(int(cx) - 9, int(cx) + 10):
			var px: float = float(x) + 0.5 - cx
			var py: float = float(y) + 0.5 - cy
			var hit := false
			for k in range(n):
				var ang: float = rot + float(k) * TAU / float(n)
				var dx: float = px - cos(ang) * dist
				var dy: float = py - sin(ang) * dist
				var along: float = dx * cos(ang) + dy * sin(ang)
				var perp: float = -dx * sin(ang) + dy * cos(ang)
				if (along / rx) * (along / rx) + (perp / ry) * (perp / ry) <= 1.0:
					hit = true
					break
			if hit:
				var lv: float = (-px * 0.707 - py * 0.707) / (dist + rx)
				var v: float = 0.5 + 0.5 * lv
				put(L, x, y, ramp(v, x, y, cols, [0.34, 0.66], 0.07))
			if px * px + py * py <= cr * cr:
				var lc: float = (-px * 0.707 - py * 0.707) / cr
				put(L, x, y, c("fff0a5") if lc > 0.5 else (c("ffd15c") if lc > -0.4 else c("c98a2e")))

func leaf(L: Dictionary, x: int, y: int, dirx: int) -> void:
	# small 4-pixel leaf growing up and out
	put(L, x, y, c("3f8a40"))
	put(L, x + dirx, y, c("3f8a40"))
	put(L, x + dirx * 2, y - 1, c("6fa044"))
	put(L, x + dirx, y - 1, c("6fa044"))
	put(L, x + dirx * 3, y - 2, c("86bb52"))

func make_flowers() -> void:
	new_sheet(16, 32, 4, 1)
	# 0 pink daisy, 1 purple foxglove bells, 2 teal star flower, 3 gold tulip
	for k in range(4):
		var L := {}
		var ytop: int = 11 if k != 1 else 4
		if k == 3:
			ytop = 12
		for y in range(ytop, 32):
			put(L, 7, y, c("3f8a40"))
			put(L, 8, y, c("2f6b3a"))
		leaf(L, 6, 25, -1)
		leaf(L, 9, 20, 1)
		if k == 2:
			leaf(L, 6, 17, -1)
		# grass blades at the foot
		put(L, 5, 31, c("2f6b3a")); put(L, 5, 30, c("3f8a40")); put(L, 10, 31, c("2f6b3a")); put(L, 11, 30, c("52803a"))
		put(L, 6, 31, c("2f6b3a")); put(L, 9, 31, c("2f6b3a"))
		match k:
			0:
				petal_flower(L, 8.0, 9.5, 8, 0.2, 3.1, 2.7, 1.6, ["b5457a", "ff9ec4", "ffe0ee"], 1.9)
			1:
				bells(L)
			2:
				petal_flower(L, 8.0, 9.0, 5, -1.5708, 3.4, 3.2, 2.1, ["1d7774", "45c7b3", "a8f0e0"], 1.7)
			3:
				tulip(L)
		stamp(L, k)
	save_sheet("flowers", [["daisy", "daisy"], ["foxglove", "foxglove"], ["star_flower", "star_flower"], ["tulip", "tulip"]], 1, [8, 31], false)

func bells(L: Dictionary) -> void:
	for b in [[4, 14, 1], [11, 9, 1], [5, 5, 0]]:
		var cx: int = b[0]
		var ty: int = b[1]
		var rows := [[1, 3], [2, 5], [2, 5], [3, 7]]
		if b[2] == 0:
			rows = [[1, 3], [1, 3], [2, 5]]
		for r in range(rows.size()):
			var hw: int = rows[r][0]
			for dx in range(-hw, hw + 1):
				var col: Color = c("7a4f96")
				if dx == -hw:
					col = c("c9a8e0")
				elif dx >= hw - (1 if hw >= 3 else 0) and hw > 1:
					col = c("4a2f63")
				if r == rows.size() - 1 and dx > -hw and dx < hw:
					col = c("a8f0e0") if false else (c("c9a8e0") if dx < 0 else c("7a4f96"))
				put(L, cx + dx, ty + r, col)
		put(L, cx, ty + rows.size(), c("ffd15c"))
		# connector to the stem
		var sx: int = 7 if cx < 7 else 9
		var step: int = 1 if cx < 7 else -1
		var xx: int = cx + step
		while xx != sx + step and xx != sx:
			put(L, xx, ty - 1, c("3f8a40"))
			xx += step
		put(L, sx, ty - 1, c("3f8a40"))

func tulip(L: Dictionary) -> void:
	var rows := {
		5: [4, 5, 7, 8, 10, 11],
		6: [4, 5, 6, 7, 8, 9, 10, 11],
		7: [4, 5, 6, 7, 8, 9, 10, 11],
		8: [4, 5, 6, 7, 8, 9, 10, 11],
		9: [5, 6, 7, 8, 9, 10],
		10: [6, 7, 8, 9],
		11: [7, 8],
	}
	for y in rows.keys():
		for x in rows[y]:
			var col: Color = c("ffd15c")
			if x <= 5:
				col = c("fff0a5") if (x == 4 or y < 8) else c("ffd15c")
			elif x >= 10:
				col = c("c98a2e")
			elif x >= 9 and y >= 8:
				col = c("c98a2e")
			if y >= 10 and x >= 8:
				col = c("c98a2e")
			put(L, x, y, col)
	for y in [7, 8, 9]:
		put(L, 6, y, c("c98a2e"))
	put(L, 9, 6, c("c98a2e"))

# ---------------------------------------------------------------- preview
const FONT := {
	"a": ["010", "101", "111", "101", "101"], "b": ["110", "101", "110", "101", "110"], "c": ["011", "100", "100", "100", "011"],
	"d": ["110", "101", "101", "101", "110"], "e": ["111", "100", "110", "100", "111"], "f": ["111", "100", "110", "100", "100"],
	"g": ["011", "100", "101", "101", "011"], "h": ["101", "101", "111", "101", "101"], "i": ["111", "010", "010", "010", "111"],
	"j": ["001", "001", "001", "101", "010"], "k": ["101", "101", "110", "101", "101"], "l": ["100", "100", "100", "100", "111"],
	"m": ["101", "111", "111", "101", "101"], "n": ["110", "101", "101", "101", "101"], "o": ["010", "101", "101", "101", "010"],
	"p": ["110", "101", "110", "100", "100"], "q": ["010", "101", "101", "110", "011"], "r": ["110", "101", "110", "101", "101"],
	"s": ["011", "100", "010", "001", "110"], "t": ["111", "010", "010", "010", "010"], "u": ["101", "101", "101", "101", "111"],
	"v": ["101", "101", "101", "101", "010"], "w": ["101", "101", "111", "111", "101"], "x": ["101", "101", "010", "101", "101"],
	"y": ["101", "101", "010", "010", "010"], "z": ["111", "001", "010", "100", "111"],
	"0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"], "2": ["110", "001", "010", "100", "111"],
	"3": ["110", "001", "010", "001", "110"], "4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "110", "001", "110"],
	"6": ["011", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"], "8": ["111", "101", "111", "101", "111"],
	"9": ["111", "101", "111", "001", "110"], "_": ["000", "000", "000", "000", "111"],
}

func text(img: Image, x: int, y: int, s: String, sc: int, col: Color) -> void:
	var cx := x
	for ch in s:
		if FONT.has(ch):
			var g: Array = FONT[ch]
			for r in range(5):
				for k in range(3):
					if g[r][k] == "1":
						img.fill_rect(Rect2i(cx + k * sc, y + r * sc, sc, sc), col)
		cx += 4 * sc

func make_preview() -> void:
	var W := 1800
	var img := Image.create_empty(W, 2600, false, Image.FORMAT_RGBA8)
	img.fill(Color8(11, 21, 18))
	var sc := 4
	var y := 10
	for sh in sheets:
		var m: Dictionary = sh["meta"]
		var si: Image = sh["img"]
		var cw: int = m["cell"][0]
		var chh: int = m["cell"][1]
		var cols: int = m["columns"]
		text(img, 10, y, str(sh["name"]), 3, Color8(255, 240, 165))
		y += 24
		var x := 10
		var rowh := chh * sc + 34
		for fi in range(m["frames"].size()):
			var w: int = maxi(cw * sc, 110) + 12
			if x + w > W:
				x = 10
				y += rowh
			var ox: int = (fi % cols) * cw
			var oy: int = (fi / cols) * chh
			img.fill_rect(Rect2i(x, y, cw * sc, chh * sc), Color8(20, 35, 31))
			for py in range(chh):
				for pxx in range(cw):
					var pc: Color = si.get_pixel(ox + pxx, oy + py)
					if pc.a > 0.5:
						img.fill_rect(Rect2i(x + pxx * sc, y + py * sc, sc, sc), pc)
			var pv: Array = m["pivot"]
			img.fill_rect(Rect2i(x + int(pv[0]) * sc, y + int(pv[1]) * sc, sc, sc), Color8(255, 0, 255))
			text(img, x + 2, y + chh * sc + 6, str(fi) + " " + str(m["frames"][fi]["name"]), 2, Color8(201, 239, 138))
			x += w
		y += rowh + 18
	img.get_region(Rect2i(0, 0, W, y)).save_png(ProjectSettings.globalize_path(OUT_DIR + "_preview.png"))
	print("wrote preview ", W, "x", y)

func _init() -> void:
	make_lantern()
	make_marshmallow()
	make_hero_seed()
	make_thorns()
	make_flowers()
	make_preview()
	quit()
