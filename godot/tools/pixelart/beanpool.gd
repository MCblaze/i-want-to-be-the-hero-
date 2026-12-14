extends SceneTree
# Deterministic pixel-art generator for the "plant the beans" concept sheets (concepts2).
# Run: Godot --headless --path godot --script res://tools/pixelart/beanpool.gd
# Output: res://assets/pixelart/concepts2/{sky_bean,spring_pool,beanstalk}.png + .json and _preview_beanstalk.png
# Provenance: authored procedurally, no external source; rights UNKNOWN.
# Only palette colours, hard alpha, 1px 0a0f0d outline on props, light from the upper left.
# Helper style (c, hs, bayer, ramp, put/rect, stamp, save_sheet) follows props.gd.

const OUT_DIR := "res://assets/pixelart/concepts2/"
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const OUTLINE := "0a0f0d"
const PROVENANCE := "authored procedurally by a Claude worker, no external source; rights UNKNOWN"

# Beanstalk segment layout (cell 96x96). Stem centre is between columns 47 and 48 so a
# horizontal flip of the whole segment keeps the stem on the same columns (43..52).
const SEG := 96
const STEM_L := 43
const STEM_R := 52
const LEAF_Y := 58          # top row of the platform leaf, same in every full-grown frame
const LEAF_X0 := 43         # leaf is 48 px wide: x 43..90
const LEAF_X1 := 90
# Pool layout (cell 128x48)
const POOL_CX := 64
const POOL_CY := 25         # water centre; stalk base sits here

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

func save_sheet(sname: String, frames: Array, fps: int, pivot: Array, looped: bool = true, extra: Dictionary = {}) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var fl: Array = []
	for f in frames:
		fl.append({"name": f[0], "clip": f[1]})
	var meta := {
		"cell": [CW, CH], "columns": COLS, "rows": ROWS, "frames": fl, "fps": fps,
		"loop": looped, "pivot": pivot, "provenance": PROVENANCE,
	}
	for k in extra.keys():
		meta[k] = extra[k]
	S.save_png(ProjectSettings.globalize_path(OUT_DIR + sname + ".png"))
	var fa := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + sname + ".json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "\t") + "\n")
	fa.close()
	sheets.append({"name": sname, "img": S.duplicate(), "meta": meta})
	print("wrote ", sname, " ", S.get_width(), "x", S.get_height())

# small shapes ---------------------------------------------------------
func disc(L: Dictionary, x: int, y: int, r: float, col: Color) -> void:
	var ri := int(ceil(r))
	for yy in range(y - ri, y + ri + 1):
		for xx in range(x - ri, x + ri + 1):
			if float((xx - x) * (xx - x) + (yy - y) * (yy - y)) <= r * r + 0.3:
				L[Vector2i(xx, yy)] = col

# A leaf blade from (x0,y0) heading (dx,dy), length n, max half-width hw. Lit from upper left.
func blade(L: Dictionary, x0: float, y0: float, dx: float, dy: float, n: int, hw: float) -> void:
	var ln := sqrt(dx * dx + dy * dy)
	dx /= ln
	dy /= ln
	var px := -dy
	var py := dx
	var lit := px * -0.6 + py * -0.7   # sign of the perp that faces the light
	for s in range(n):
		var w: float = hw * sin(PI * (float(s) + 0.6) / (float(n) + 0.4))
		var ox := x0 + dx * float(s)
		var oy := y0 + dy * float(s)
		var steps := int(ceil(w))
		for o in range(-steps, steps + 1):
			if absf(float(o)) > w + 0.2:
				continue
			var x := int(round(ox + px * float(o)))
			var y := int(round(oy + py * float(o)))
			var side := float(o) * lit
			var col := "6fa044"
			if side > 0.0:
				col = "a6dc6c" if absf(float(o)) > w * 0.45 or s < 2 else "86bb52"
			else:
				col = "3f8a40"
			L[Vector2i(x, y)] = c(col)

# ================================================================ SKY BEAN
func draw_bean(i: int, phi: float, spark: Array) -> void:
	var L := {}
	var cx := 15.5
	var cy := 19.5
	var tilt := 0.32
	var H := 10.5
	var Wd := 7.4
	var wf: float = 0.66 + 0.34 * absf(cos(phi))
	var ct := cos(tilt)
	var st := sin(tilt)
	for y in range(2, 32):
		for x in range(0, 32):
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			var rx := dx * ct + dy * st
			var ry := -dx * st + dy * ct
			var v := ry / H
			if absf(v) >= 1.0:
				continue
			var half := Wd * wf * sqrt(1.0 - v * v) * (1.0 + 0.10 * v)
			var bow := 1.5 * (1.0 - v * v)
			var nx := (rx - bow) / half
			if absf(nx) > 1.0:
				continue
			var nz := sqrt(maxf(0.0, 1.0 - nx * nx))
			var sx := dx / 8.0
			var sy := dy / 11.0
			var b := 0.50 - 0.34 * (0.6 * sx + 0.7 * sy) + 0.14 * (nz - 0.5)
			var col: Color = ramp(b, x, y, ["14231f", "1d7774", "45c7b3", "a8f0e0"], [0.30, 0.55, 0.84], 0.07)
			var lon := asin(clampf(nx, -1.0, 1.0)) + phi
			var d := atan2(sin(lon), cos(lon))
			if absf(d) < 0.34 and cos(lon) > 0.0:
				var gc := "ffd15c"
				if b > 0.78:
					gc = "fff0a5"
				elif b < 0.48:
					gc = "c98a2e"
				col = c(gc)
				# dark seam line down the gold band for a pod-like split
				if absf(d) < 0.05 and int(round(ry)) % 3 == 0:
					col = c("8a5a1e")
			if ry < -H * 0.80 and absf(nx) < 0.85:
				col = c("c98a2e") if ry > -H * 0.88 or nx > 0.3 else c("ffd15c")   # gold cap under the sprout
			put(L, x, y, col)
	# glossy highlight (upper left of the visible face)
	var hx := int(round(cx - 3.2 - 1.0 * sin(phi)))
	var hy := int(round(cy - 5.2))
	if L.has(Vector2i(hx, hy)):
		put(L, hx, hy, c("ffffff"))
		put(L, hx, hy + 1, c("a8f0e0"))
		put(L, hx - 1, hy + 1, c("a8f0e0"))
	# tiny curl sprout on the top tip
	var tx := int(round(cx + H * st))
	var ty := int(round(cy - H * ct))
	var sp := [[0, -1, "6fa044"], [0, -2, "6fa044"], [1, -3, "86bb52"], [2, -3, "86bb52"], [3, -3, "a6dc6c"], [3, -2, "6fa044"],
		[-1, -3, "52803a"], [-2, -3, "6fa044"], [-2, -4, "a6dc6c"]]
	for p in sp:
		put(L, tx + p[0], ty + p[1], c(p[2]))
	stamp(L, i)
	for s in spark:
		direct(i, s[0], s[1], c("fff0a5"))
		direct(i, s[0] - 1, s[1], c("ffd15c"))
		direct(i, s[0] + 1, s[1], c("ffd15c"))
		direct(i, s[0], s[1] - 1, c("ffd15c"))
		direct(i, s[0], s[1] + 1, c("ffd15c"))

func make_sky_bean() -> void:
	new_sheet(32, 32, 4, 1)
	var sparks := [[[26, 8]], [[5, 11]], [[25, 25]], [[6, 26]]]
	for k in range(4):
		draw_bean(k, float(k) * PI * 0.5, sparks[k])
	save_sheet("sky_bean", [["spin_1", "spin"], ["spin_2", "spin"], ["spin_3", "spin"], ["spin_4", "spin"]], 8, [16, 30])

# ================================================================ SPRING POOL
# ellipse metric: <1 inside
func ell(x: int, y: int, cx: float, cy: float, rx: float, ry: float) -> float:
	var a := (float(x) + 0.5 - cx) / rx
	var b := (float(y) + 0.5 - cy) / ry
	return a * a + b * b

func pool_base(L: Dictionary) -> void:
	var cx := float(POOL_CX)
	var cy := float(POOL_CY)
	# stone: outer ellipse + front wall
	for y in range(0, 48):
		for x in range(0, 128):
			var e := ell(x, y, cx, cy, 62.0, 14.0)
			var wall := false
			if e >= 1.0 and y > POOL_CY:
				# front wall: below the lower half of the outer ellipse, 8 px tall
				var ex := (float(x) + 0.5 - cx) / 62.0
				if absf(ex) < 1.0:
					var yb := cy + 14.0 * sqrt(1.0 - ex * ex)
					if float(y) < yb + 8.0:
						wall = true
			if e < 1.0:
				# top face of the rim
				var ang := atan2((float(y) + 0.5 - cy) * 3.0, float(x) + 0.5 - cx)
				var blk := int(floor((ang + PI) / (TAU / 18.0)))
				var edge: float = fposmod((ang + PI) / (TAU / 18.0), 1.0)
				var u: float = clampf(0.5 - 0.5 * ((float(x) - cx) / 62.0) * 0.7 - 0.5 * ((float(y) - cy) / 14.0) * 0.5, 0.0, 1.0)
				var col: Color = ramp(u, x, y, ["4a5d52", "6b7d6e", "8fa08f", "b4c2ae"], [0.35, 0.58, 0.82], 0.08)
				if edge < 0.07 or edge > 0.95:
					col = c("2d4337") if u < 0.6 else c("4a5d52")
				elif hs(x, y, 4) % 19 == 0:
					col = c("4a5d52")
				elif hs(x, y, 9) % 23 == 0 and u > 0.5:
					col = c("b4c2ae")
				if blk % 5 == 2 and hs(blk, 0, 2) % 2 == 0:
					col = c("2d4337") if col == c("4a5d52") else col
				if e > 0.88:
					# thin outer lip highlight on the upper left, shade lower right
					col = c("8fa08f") if u > 0.55 else c("4a5d52")
				put(L, x, y, col)
			elif wall:
				var yb2 := cy + 14.0 * sqrt(maxf(0.0, 1.0 - pow((float(x) + 0.5 - cx) / 62.0, 2.0)))
				var dep := float(y) - yb2
				var ux := (float(x) - cx) / 62.0
				var col2: Color = c("6b7d6e") if ux < -0.35 else (c("4a5d52") if ux < 0.45 else c("2d4337"))
				if dep > 5.5:
					col2 = c("2d4337") if ux < 0.2 else c("203329")
				# vertical joints every 14 px
				if (x + 4) % 14 == 0:
					col2 = c("2d4337") if dep < 5.5 else c("14231f")
				elif hs(x, y, 12) % 21 == 0:
					col2 = c("2d4337")
				elif hs(x, y, 5) % 25 == 0 and ux < 0.2:
					col2 = c("8fa08f")
				put(L, x, y, col2)
	# moss and grass tufts on the rim and wall
	for x in range(2, 126):
		var h := hs(x, 1, 31)
		var ex2 := (float(x) + 0.5 - cx) / 62.0
		var ytop := cy - 14.0 * sqrt(maxf(0.0, 1.0 - ex2 * ex2))
		var ybot := cy + 14.0 * sqrt(maxf(0.0, 1.0 - ex2 * ex2))
		if h % 5 == 0:
			var yy := int(round(ytop)) + 1
			put(L, x, yy, c("3f8a40"))
			if h % 2 == 0:
				put(L, x, yy + 1, c("52803a"))
		if h % 6 == 1:
			var y3 := int(round(ybot)) + 1
			put(L, x, y3, c("3f8a40"))
			put(L, x, y3 + 1, c("2f6b3a"))
	for tuft in [[8, 31], [118, 30], [30, 40], [96, 41]]:
		var tx: int = tuft[0]
		var ty: int = tuft[1]
		for k in range(3):
			put(L, tx + k - 1, ty, c("52803a"))
		put(L, tx - 1, ty - 1, c("6fa044"))
		put(L, tx + 1, ty - 1, c("86bb52"))
		put(L, tx + 1, ty - 2, c("a6dc6c"))

func water_color(x: int, y: int) -> Color:
	var cx := float(POOL_CX)
	var cy := float(POOL_CY)
	var e := ell(x, y, cx, cy, 52.0, 9.4)
	var v := (float(y) - (cy - 9.4)) / 18.8                 # 0 at back, 1 at front
	var lx := 0.5 - 0.5 * (float(x) - cx) / 52.0            # lighter toward the left
	var t := 0.18 + 0.52 * v + 0.16 * lx
	var col: Color = ramp(t, x, y, ["1d7774", "1d7774", "45c7b3"], [0.30, 0.62], 0.10)
	# shadow of the back rim at the top edge
	if y < POOL_CY - 7 and e < 1.0:
		col = c("14231f") if (hs(x, y, 3) % 3 != 0 and y < POOL_CY - 8) else c("1d7774")
	return col

func ripple_ring(L: Dictionary, t: float, strong: bool) -> void:
	# one elliptical ring with radius growing with t in [0,1)
	var rx := 6.0 + 41.0 * t
	var ry := 1.2 + 7.4 * t
	for y in range(POOL_CY - 10, POOL_CY + 11):
		for x in range(POOL_CX - 52, POOL_CX + 53):
			var e := ell(x, y, float(POOL_CX), float(POOL_CY), 52.0, 9.4)
			if e >= 0.93:
				continue
			var r := ell(x, y, float(POOL_CX), float(POOL_CY), rx, ry)
			var thick := 0.16 + 0.10 * (1.0 - t)
			if absf(r - 1.0) < thick:
				var col := "a8f0e0"
				if t > 0.62 or not strong:
					col = "45c7b3"
				if t > 0.88:
					continue
				# lower-right half of a ring is shaded
				var sh := (float(x) - float(POOL_CX)) / 52.0 * 0.5 + (float(y) - float(POOL_CY)) / 9.4 * 0.5
				if sh > 0.35 and col == "a8f0e0":
					col = "45c7b3"
				L[Vector2i(x, y)] = c(col)

func draw_pool(i: int, mode: int, t: float) -> void:
	# mode 0 = ripple frame with ring phase t; 1 = splash_1; 2 = splash_2
	var base := {}
	pool_base(base)
	var W := {}
	for y in range(POOL_CY - 10, POOL_CY + 11):
		for x in range(POOL_CX - 52, POOL_CX + 53):
			if ell(x, y, float(POOL_CX), float(POOL_CY), 52.0, 9.4) < 1.0:
				W[Vector2i(x, y)] = water_color(x, y)
	if mode == 0:
		ripple_ring(W, t, true)
		ripple_ring(W, fposmod(t + 0.5, 1.0), true)
		# a few drifting glints
		var g := [[38, 22], [88, 28], [58, 31], [76, 20]]
		for k in range(g.size()):
			var gx: int = g[k][0] + int(round(2.0 * sin(t * TAU + float(k))))
			var gy: int = g[k][1]
			if W.has(Vector2i(gx, gy)) and ell(gx, gy, float(POOL_CX), float(POOL_CY), 50.0, 8.6) < 1.0:
				if (int(floor(t * 4.0)) + k) % 3 == 0:
					W[Vector2i(gx, gy)] = c("ffffff")
					W[Vector2i(gx + 1, gy)] = c("a8f0e0")
	elif mode == 1:
		ripple_ring(W, 0.06, true)
		ripple_ring(W, 0.34, true)
	else:
		ripple_ring(W, 0.22, true)
		ripple_ring(W, 0.52, true)
		ripple_ring(W, 0.80, false)
	for k in W.keys():
		base[k] = W[k]
	# darker inner rim edge line (stone meets water)
	for y in range(POOL_CY - 11, POOL_CY + 12):
		for x in range(POOL_CX - 54, POOL_CX + 55):
			var e := ell(x, y, float(POOL_CX), float(POOL_CY), 52.0, 9.4)
			if e >= 1.0 and e < 1.14 and base.has(Vector2i(x, y)):
				base[Vector2i(x, y)] = c("2d4337") if (float(y) < float(POOL_CY) + 2.0 or float(x) > float(POOL_CX)) else c("203329")
	stamp(base, i)
	if mode == 1:
		# the bean drops in: small teal-gold bean above the surface, crown droplets rising
		var bx := POOL_CX
		var by := POOL_CY - 7
		var B := {}
		var rows := [[0, 3], [-1, 4], [-2, 5], [-2, 5], [-2, 5], [-1, 4], [0, 3]]   # [x offset of left, width]
		for r in range(rows.size()):
			var left: int = bx - 3 + rows[r][0] + 1
			for k in range(rows[r][1] + 1):
				var px := left + k
				var colr := "45c7b3"
				if k == 0 or r == 0:
					colr = "a8f0e0"
				elif k >= rows[r][1] - 1 or r >= 5:
					colr = "1d7774"
				if r == 3 and k >= 2 and k <= 3:
					colr = "ffd15c"
				B[Vector2i(px, by - 3 + r)] = c(colr)
		B[Vector2i(bx - 1, by - 2)] = c("ffffff")
		B[Vector2i(bx + 1, by - 5)] = c("86bb52")
		B[Vector2i(bx + 2, by - 6)] = c("86bb52")
		stamp(B, i)
		var drops := [[-12, -3], [-8, -9], [-4, -13], [5, -12], [9, -8], [13, -3], [-15, 1], [15, 1], [0, -15]]
		for dpos in drops:
			var dx: int = POOL_CX + dpos[0]
			var dy: int = POOL_CY + dpos[1]
			direct(i, dx, dy, c("a8f0e0"))
			direct(i, dx, dy + 1, c("45c7b3"))
		for dpos in [[-6, -6], [7, -5]]:
			direct(i, POOL_CX + dpos[0], POOL_CY + dpos[1], c("ffffff"))
	elif mode == 2:
		# water column and falling crown, sprinkled with gold growth sparks
		var colw := [[1, 3], [1, 3], [2, 4], [2, 4], [3, 5], [4, 6], [5, 8], [6, 10]]   # per row from y=top: [half width...]
		var top := POOL_CY - 17
		var spl := {}
		for r in range(colw.size()):
			var hw: int = [1, 1, 2, 2, 2, 3, 4, 6][r]
			for xx in range(-hw, hw + 1):
				var col := "a8f0e0"
				if xx > 0 and xx >= hw - 1:
					col = "45c7b3"
				if xx == 0 and r > 1:
					col = "ffffff" if r < 4 else "a8f0e0"
				spl[Vector2i(POOL_CX + xx, top + r + 2)] = c(col)
		for xx in range(-7, 8):
			spl[Vector2i(POOL_CX + xx, top + 10)] = c("a8f0e0") if xx < 3 else c("45c7b3")
		stamp(spl, i, false)
		var fall := [[-18, -4], [-14, -10], [-9, -15], [-5, -19], [8, -18], [12, -12], [17, -6], [21, -1], [-22, 0], [3, -22]]
		for dpos in fall:
			var dx2: int = POOL_CX + dpos[0]
			var dy2: int = POOL_CY + dpos[1]
			direct(i, dx2, dy2, c("a8f0e0"))
			direct(i, dx2, dy2 + 1, c("45c7b3"))
		for sp2 in [[-10, -12], [11, -15], [-3, -20], [14, -4], [-16, -7]]:
			var gx2: int = POOL_CX + sp2[0]
			var gy2: int = POOL_CY + sp2[1]
			direct(i, gx2, gy2, c("fff0a5"))
			direct(i, gx2 - 1, gy2, c("ffd15c"))
			direct(i, gx2 + 1, gy2, c("ffd15c"))
			direct(i, gx2, gy2 - 1, c("ffd15c"))
			direct(i, gx2, gy2 + 1, c("ffd15c"))

func make_spring_pool() -> void:
	new_sheet(128, 48, 6, 1)
	for k in range(4):
		draw_pool(k, 0, float(k) * 0.25)
	draw_pool(4, 1, 0.0)
	draw_pool(5, 2, 0.0)
	var fr := [["ripple_1", "ripple"], ["ripple_2", "ripple"], ["ripple_3", "ripple"], ["ripple_4", "ripple"], ["splash_1", "splash"], ["splash_2", "splash"]]
	save_sheet("spring_pool", fr, 6, [POOL_CX, POOL_CY], true, {
		"clips": {"ripple": {"loop": true}, "splash": {"loop": false}},
		"stalk_anchor": [POOL_CX, POOL_CY],
	})

# ================================================================ BEANSTALK
func sway_dx(y: int, phase: float) -> int:
	var wgt: float = pow(maxf(0.0, sin(PI * (float(y) + 0.5) / float(SEG))), 1.6)
	return int(round(2.6 * sin(phase) * wgt))

func stem_color(dn: float, y: int, x: int) -> Color:
	var col := "2f6b3a"
	if dn < 0.22:
		col = "a6dc6c"
	elif dn < 0.45:
		col = "86bb52"
	elif dn < 0.70:
		col = "6fa044"
	elif dn < 0.88:
		col = "3f8a40"
	# twisting vine bands, symmetric so a flipped segment still tiles
	if (y + int(dn * 5.0)) % 16 == 0 and dn > 0.15:
		col = "2f6b3a" if dn > 0.5 else "52803a"
	elif (y + int(dn * 5.0)) % 16 == 8 and dn < 0.7 and dn > 0.15:
		col = "6fa044"
	return c(col)

# stem from ytop down to the bottom; taper over the top `taper` rows from wtop to 10
func draw_stem(L: Dictionary, ytop: int, wtop: int, taper: int, phase: float) -> void:
	for y in range(ytop, SEG):
		var w := 10
		if y - ytop < taper:
			var f := float(y - ytop) / float(taper)
			w = 2 * int(round((float(wtop) + (10.0 - float(wtop)) * f) / 2.0))
		w = maxi(w, 2)
		var dx := sway_dx(y, phase)
		var lo := 48 - w / 2 + dx
		var hi := 47 + w / 2 + dx
		for x in range(lo, hi + 1):
			var dn := absf(float(x - dx) - 47.5) / (float(w) * 0.5)
			put(L, x, y, stem_color(dn, y, x))

func leaf_platform(L: Dictionary, flutter: float) -> void:
	for x in range(LEAF_X0, LEAF_X1 + 1):
		var t: float = float(x - LEAF_X0) / float(LEAF_X1 - LEAF_X0)
		var th := 15.0 - 8.0 * pow(t, 1.5)
		if x < LEAF_X0 + 12:
			th = 9.0 + 6.0 * float(x - LEAF_X0) / 12.0
		if x >= LEAF_X1 - 2:
			th -= float(x - (LEAF_X1 - 3))
		if x % 9 >= 7 and t > 0.2:
			th -= 1.0
		th += round(0.8 * sin(float(x) * 0.33 + flutter)) * (1.0 if t > 0.35 else 0.0)
		var n := maxi(3, int(round(th)))
		for r in range(n):
			var y := LEAF_Y + r
			var u: float = float(r) / float(maxi(1, n - 1))
			var col := "86bb52"
			if r == 0:
				col = "c9ef8a"
			elif r == 1:
				col = "a6dc6c"
			else:
				col = "86bb52" if u < 0.4 else ("6fa044" if u < 0.72 else "52803a")
				if r == n - 1:
					col = "2f6b3a"
				if x < LEAF_X0 + 14 and r > 1 and u < 0.7:
					col = "a6dc6c" if x < LEAF_X0 + 6 else col
			put(L, x, y, c(col))
		# central vein and a few side veins
		var vy := LEAF_Y + int(round(th * 0.42))
		if x > LEAF_X0 + 4 and x < LEAF_X1 - 3:
			put(L, x, vy, c("c9ef8a"))
			if (x - LEAF_X0) % 6 == 3:
				put(L, x, vy - 1, c("a6dc6c"))
				put(L, x + 1, vy + 1, c("3f8a40"))
				put(L, x + 2, vy + 2, c("3f8a40"))
				put(L, x + 3, vy + 3, c("3f8a40"))
	# gold dew on the leaf lip near the tip
	put(L, LEAF_X1 - 6, LEAF_Y + 1, c("ffd15c"))
	put(L, LEAF_X1 - 5, LEAF_Y + 1, c("fff0a5"))
	put(L, LEAF_X0 + 18, LEAF_Y + 2, c("ffd15c"))

func pod(L: Dictionary, x: int, y: int) -> void:
	# a small hanging sky-bean pod (teal with a gold seam), 5x8
	var rows := [[1, 3], [0, 5], [0, 5], [0, 5], [0, 5], [1, 4], [1, 3], [2, 1]]
	put(L, x + 2, y - 2, c("52803a"))
	put(L, x + 2, y - 1, c("6fa044"))
	for r in range(rows.size()):
		for k in range(rows[r][1]):
			var px: int = x + int(rows[r][0]) + k
			var col := "45c7b3"
			if k == 0:
				col = "a8f0e0"
			elif k >= rows[r][1] - 1:
				col = "1d7774"
			if px == x + 2 and r > 0 and r < 6:
				col = "ffd15c" if r % 2 == 1 else "c98a2e"
			put(L, px, y + r, c(col))

func tendril(L: Dictionary, x: int, y: int, k: float) -> void:
	# right-hand curl: stalk out, then a small spiral; k wiggles the tip
	for xx in range(0, 4):
		put(L, x + xx, y, c("6fa044"))
		put(L, x + xx, y + 1, c("3f8a40"))
	for s in range(28):
		var f: float = float(s) / 27.0
		var a: float = PI * 1.5 - f * TAU * 1.1
		var r: float = 5.0 * (1.0 - f * 0.7)
		var px := x + 4 + int(round(r * cos(a)))
		var py := y - 5 - int(round(r * sin(a))) + (int(round(k)) if f > 0.6 else 0)
		put(L, px, py, c("86bb52") if f < 0.7 else c("a6dc6c"))

func draw_segment(i: int, stage: int, phase: float) -> void:
	var L := {}
	var dxm := sway_dx(30, phase)
	var fl := phase
	if stage == 1:
		draw_stem(L, 74, 4, 20, 0.0)
		blade(L, 47.0, 80.0, -1.0, -0.55, 11, 2.6)
		blade(L, 48.0, 78.0, 1.0, -0.6, 11, 2.6)
		blade(L, 47.5, 74.0, 0.1, -1.0, 6, 1.6)
	elif stage == 2:
		draw_stem(L, 44, 6, 26, 0.0)
		blade(L, 47.0, 66.0, -1.0, -0.25, 14, 3.0)
		blade(L, 49.0, 60.0, 1.0, -0.5, 15, 3.2)
		# spiral curl at the top
		var kx := 54.0
		var ky := 38.0
		for s in range(60):
			var f: float = float(s) / 59.0
			var a: float = PI - f * TAU * 1.15
			var r: float = 7.0 * (1.0 - f * 0.68)
			var px := int(round(kx + r * cos(a)))
			var py := int(round(ky - r * sin(a)))
			disc(L, px, py, 1.5 if f < 0.55 else 0.6, c("86bb52") if f < 0.8 else c("a6dc6c"))
		for yy in range(38, 46):
			for x in range(46, 50):
				if not L.has(Vector2i(x, yy)):
					put(L, x, yy, c("6fa044"))
	else:
		draw_stem(L, 0, 10, 1, phase if stage == 5 else 0.0)
		# small decorations
		var bob := int(round(sin(phase * 1.0 + 1.0)))
		blade(L, 43.0 + float(sway_dx(26, phase)), 26.0, -1.0, -0.5, 22, 4.4)
		if stage >= 4:
			pod(L, 36 + int(round(1.5 * sin(phase))), 78 + (1 if bob > 0 else 0))
			tendril(L, 53 + sway_dx(36, phase), 40, 1.5 * sin(phase * 1.0 + 0.5))
			blade(L, 53.0 + float(sway_dx(10, phase)), 14.0, 1.0, -0.8, 16, 3.2)
		if stage == 3:
			# folded leaf bud where the platform will open
			blade(L, 52.0, 62.0, 1.0, -0.9, 24, 3.6)
			blade(L, 52.0, 64.0, 1.0, -0.2, 12, 2.2)
			pod(L, 36, 78)
		if stage >= 4:
			leaf_platform(L, fl)
	stamp(L, i)
	# dew sparks on the full-grown stalk, drifting upward with the sway frame
	if stage >= 4:
		var sp := [[56, 30], [37, 52], [60, 80]]
		var s0: int = int(floor(phase / (PI * 0.5))) % 4 if stage == 5 else 0
		var q: Array = sp[s0 % 3]
		direct(i, q[0], q[1] - (s0 % 2), c("fff0a5"))
		direct(i, q[0] + 1, q[1] - (s0 % 2), c("ffd15c"))

func make_beanstalk() -> void:
	new_sheet(96, 96, 4, 2)
	draw_segment(0, 1, 0.0)
	draw_segment(1, 2, 0.0)
	draw_segment(2, 3, 0.0)
	draw_segment(3, 4, 0.0)
	for k in range(4):
		draw_segment(4 + k, 5, 0.6 + float(k) * PI * 0.5)
	var fr := [["stage_1", "stage"], ["stage_2", "stage"], ["stage_3", "stage"], ["stage_4", "stage"],
		["sway_1", "sway"], ["sway_2", "sway"], ["sway_3", "sway"], ["sway_4", "sway"]]
	save_sheet("beanstalk", fr, 5, [48, 95], true, {
		"clips": {"stage": {"loop": false}, "sway": {"loop": true}},
		"leaf": {"x": [LEAF_X0, LEAF_X1], "top_y": LEAF_Y, "side": "right", "note": "flip the sprite horizontally for left-hand segments; stem columns 43..52 are flip-safe"},
		"stack_height": SEG,
	})

# ================================================================ PREVIEW
func blit(dst: Image, src: Image, sr: Rect2i, dp: Vector2i, flip: bool) -> void:
	for y in range(sr.size.y):
		for x in range(sr.size.x):
			var sx := sr.position.x + (sr.size.x - 1 - x if flip else x)
			var p: Color = src.get_pixel(sx, sr.position.y + y)
			if p.a > 0.5:
				var q := dp + Vector2i(x, y)
				if q.x >= 0 and q.y >= 0 and q.x < dst.get_width() and q.y < dst.get_height():
					dst.set_pixelv(q, p)

func sheet_by(n: String) -> Dictionary:
	for s in sheets:
		if s["name"] == n:
			return s
	return {}

func make_preview() -> void:
	var bean: Dictionary = sheet_by("sky_bean")
	var pool: Dictionary = sheet_by("spring_pool")
	var stalk: Dictionary = sheet_by("beanstalk")
	var bg := Color8(11, 21, 18)
	var panel := Color8(20, 35, 31)
	# 1x composite: pool at the bottom, 4 stacked segments, alternating sides
	var CWd := 200
	var CHt := 4 * SEG + 48 + 24
	var comp := Image.create_empty(CWd, CHt, false, Image.FORMAT_RGBA8)
	comp.fill(panel)
	var pool_y := CHt - 48
	var pcx := CWd / 2
	blit(comp, pool["img"], Rect2i(0, 0, 128, 48), Vector2i(pcx - 64, pool_y), false)
	var base_y := pool_y + POOL_CY            # bottom row of segment 1 sits at the water centre
	for k in range(4):
		var oy := base_y - (k + 1) * SEG + 1
		var flip := (k % 2) == 1
		blit(comp, stalk["img"], Rect2i(3 * 96, 0, 96, 96), Vector2i(pcx - 48, oy), flip)
	# hero-sized reference box (46x52) standing on the second leaf
	var leaf_top := base_y - 2 * SEG + 1 + LEAF_Y
	var hx := pcx - 48 + (95 - LEAF_X1 - 0) + 8   # flipped segment: leaf spans x 5..52 of the cell
	for x in range(46):
		comp.set_pixel(hx + x, leaf_top - 52, Color8(255, 240, 165))
		comp.set_pixel(hx + x, leaf_top - 1, Color8(255, 240, 165))
	for y in range(52):
		comp.set_pixel(hx, leaf_top - 52 + y, Color8(255, 240, 165))
		comp.set_pixel(hx + 45, leaf_top - 52 + y, Color8(255, 240, 165))
	var sc := 3
	var W := CWd * sc + 30 + 1200
	var rows_h: Array = []
	# sheet strips at 3x, to the right of the composite
	var strips := [[bean, 4, 1], [pool, 6, 1], [stalk, 4, 2]]
	var H := maxi(CHt * sc + 20, 20 + 32 * sc + 16 + (48 * sc + 8) * 2 + 8 + 96 * sc * 2 + 20)
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	scale_blit(img, comp, Vector2i(10, 10), sc)
	var x0 := CWd * sc + 30
	var y := 10
	# sky bean (4 x 32)
	scale_sheet(img, bean, Vector2i(x0, y), sc, 4, 1, 0)
	y += 32 * sc + 16
	# pool: ripple_1..3, then ripple_4 + splash_1/2 at 3x
	scale_sheet_range(img, pool, Vector2i(x0, y), sc, 0, 3)
	y += 48 * sc + 8
	scale_sheet_range(img, pool, Vector2i(x0, y), sc, 3, 3)
	y += 48 * sc + 16
	# beanstalk 4x2 at 3x (stage row, sway row)
	scale_sheet(img, stalk, Vector2i(x0, y), sc, 4, 2, 0)
	y += 96 * sc * 2 + 10
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + "_preview_beanstalk.png"))
	print("wrote preview ", W, "x", H)

func scale_blit(dst: Image, src: Image, at: Vector2i, sc: int) -> void:
	for y in range(src.get_height()):
		for x in range(src.get_width()):
			var p: Color = src.get_pixel(x, y)
			dst.fill_rect(Rect2i(at.x + x * sc, at.y + y * sc, sc, sc), p)

func scale_sheet(dst: Image, sh: Dictionary, at: Vector2i, sc: int, cols: int, rows: int, gap: int) -> void:
	var m: Dictionary = sh["meta"]
	var cw: int = m["cell"][0]
	var chh: int = m["cell"][1]
	var si: Image = sh["img"]
	for r in range(rows):
		for k in range(cols):
			var o := at + Vector2i(k * (cw * sc + gap), r * (chh * sc + gap))
			dst.fill_rect(Rect2i(o.x, o.y, cw * sc, chh * sc), Color8(20, 35, 31))
			for yy in range(chh):
				for xx in range(cw):
					var p: Color = si.get_pixel(k * cw + xx, r * chh + yy)
					if p.a > 0.5:
						dst.fill_rect(Rect2i(o.x + xx * sc, o.y + yy * sc, sc, sc), p)

func scale_sheet_range(dst: Image, sh: Dictionary, at: Vector2i, sc: int, first: int, count: int) -> void:
	var m: Dictionary = sh["meta"]
	var cw: int = m["cell"][0]
	var chh: int = m["cell"][1]
	var cols: int = m["columns"]
	var si: Image = sh["img"]
	for n in range(count):
		var fi := first + n
		var o := at + Vector2i(n * (cw * sc + 6), 0)
		dst.fill_rect(Rect2i(o.x, o.y, cw * sc, chh * sc), Color8(20, 35, 31))
		for yy in range(chh):
			for xx in range(cw):
				var p: Color = si.get_pixel((fi % cols) * cw + xx, (fi / cols) * chh + yy)
				if p.a > 0.5:
					dst.fill_rect(Rect2i(o.x + xx * sc, o.y + yy * sc, sc, sc), p)

func _init() -> void:
	make_sky_bean()
	make_spring_pool()
	make_beanstalk()
	make_preview()
	quit()
