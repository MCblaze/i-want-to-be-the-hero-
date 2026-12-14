extends SceneTree
# Deterministic generator: heartbloom (golden bud that opens into a pink heart), 48x48 cells, 5 columns x 2 rows.
#   idle x4 (closed bud, pink heart glimmer, slow sway, one sparkle; loop)  collect x6 (opens, flash, sparkles rise, fades; once)
# Run: Godot --headless --path godot --script res://tools/pixelart/heartbloom.gd
# Output: res://assets/pixelart/props/heartbloom.png + .json
# Provenance: authored procedurally, no external source; rights UNKNOWN. Palette only, hard alpha, 1 px 0a0f0d outline,
# light from the upper left, no glow in the sheet.

const Kit := preload("res://tools/pixelart/pxkit.gd")
const OUT := "res://assets/pixelart/props/heartbloom"
const GOLD := ["8a5a1e", "c98a2e", "ffd15c", "fff0a5"]
const GOLD_T := [0.30, 0.48, 0.70]
const GOLD_BACK := ["8a5a1e", "8a5a1e", "c98a2e", "ffd15c"]
const GREEN := ["1f4a2c", "2f6b3a", "3f8a40", "6fa044"]
const GREEN_T := [0.30, 0.50, 0.72]
const PINK := ["b5457a", "ff5a6e", "ff9ec4", "ffe0ee"]
const PINK_T := [0.28, 0.46, 0.70]
const PINK_FLASH := ["ff9ec4", "ffe0ee", "ffffff", "ffffff"]
const BASE := Vector2(24.0, 34.0)

var K = Kit.new()

# Teardrop petal from `base` in direction `ang` (degrees, 0 = up, + = right), length len, half-width hw.
func petal(L: Dictionary, base: Vector2, ang: float, len: float, hw: float, cols: Array, thr: Array, bias: float = 0.0, taper: float = 0.8, layer_mask: Dictionary = {}) -> Dictionary:
	var a := deg_to_rad(ang)
	var dir := Vector2(sin(a), -cos(a))
	var perp := Vector2(cos(a), sin(a))
	var mid := base + dir * len * 0.5
	var covered := {}
	var R := int(len) + int(hw) + 2
	for y in range(int(base.y) - R, int(base.y) + R):
		for x in range(int(base.x) - R, int(base.x) + R):
			var p := Vector2(x + 0.5, y + 0.5) - base
			var u := p.dot(dir) / len
			if u <= 0.0 or u >= 1.0:
				continue
			var w := hw * pow(sin(PI * pow(u, taper)), 0.75)
			var lx := p.dot(perp)
			if absf(lx) > w:
				continue
			var sx := (x + 0.5 - mid.x) / maxf(hw, 1.0)
			var sy := (y + 0.5 - mid.y) / (len * 0.5)
			var v := 0.62 - 0.30 * sx - 0.22 * sy - 0.16 * (absf(lx) / maxf(w, 0.5)) + bias
			var col: String = K.pick(v, cols, thr)
			var pos := Vector2i(x, y)
			covered[pos] = true
			L[pos] = K.c(col)
	# inner contour: edge pixels that border an earlier layer pixel get the darkest tone of this petal
	if layer_mask.size() > 0:
		for pos in covered.keys():
			var edge := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = pos + d
				if not covered.has(n) and layer_mask.has(n):
					edge = true
			if edge:
				L[pos] = K.c(cols[0])
	return covered

func stem(L: Dictionary, sway: float, top_y: int) -> void:
	for y in range(top_y, 46):
		var t := float(46 - y) / 12.0
		var ox := roundi(sway * t * t * 0.9)
		K.put(L, 23 + ox, y, "3f8a40")
		K.put(L, 24 + ox, y, "2f6b3a")
	K.put(L, 23, 45, "2f6b3a")

func calyx(L: Dictionary, sway: float, spread: float) -> void:
	var b := Vector2(24.0 + sway * 0.4, 38.0)
	petal(L, b, -62.0 - spread, 8.0, 2.2, GREEN, GREEN_T)
	petal(L, b, 62.0 + spread, 8.0, 2.2, GREEN, GREEN_T, -0.08)

func sparks(i: int, list: Array) -> void:
	# list of [x, y, size]; size 0 = single pixel, n>0 = plus with arms n
	var L := {}
	for s in list:
		var x: int = s[0]
		var y: int = s[1]
		var n: int = s[2]
		if n == 0:
			K.put(L, x, y, "fff0a5")
		else:
			K.sparkle(L, x, y, n, "ffd15c", "ffffff")
	K.stamp(L, i, false)

func pink_spark(i: int, list: Array) -> void:
	var L := {}
	for s in list:
		K.put(L, s[0], s[1], "ff9ec4")
		if s[2] > 0:
			K.put(L, s[0] + 1, s[1], "ffe0ee")
	K.stamp(L, i, false)

# ---- idle
func idle_frame(i: int, k: int) -> void:
	var sway: float = [0.0, 1.0, 0.0, -1.0][k]
	var L := {}
	stem(L, sway, 36)
	calyx(L, sway, 0.0)
	var b := Vector2(24.0 + sway * 0.6, 37.0)
	var o := 0.55
	var sw: float = sway * 4.5
	# back petal (inner, darker)
	var back := petal(L, b, sw, 24.0, 4.9, GOLD_BACK, GOLD_T, 0.0)
	# heart glimmer behind the front petals, at the slit
	var hx: float = 24.0 + sway * 0.9 + sw * 0.1
	var hs: float = [3.6, 3.9, 3.6, 3.3][k]
	var hcols := PINK
	K.heart_bevel(L, hx, 17.5, hs, ["b5457a", "ff5a6e", "ff9ec4", "ffe0ee"], "ffffff" if k == 1 else ("ffe0ee" if k != 3 else ""))
	# front petals leaning open a little
	var snapshot := L.duplicate()
	petal(L, b, sw - 5.0 - 16.0 * o, 23.0, 5.4, GOLD, GOLD_T, 0.0, 0.8, snapshot)
	var snapshot2 := L.duplicate()
	petal(L, b, sw + 5.0 + 16.0 * o, 23.0, 5.4, GOLD, GOLD_T, -0.06, 0.8, snapshot2)
	K.stamp(L, i)
	# one occasional sparkle (frames 1-3 grow and fade), at upper right
	if k == 1:
		sparks(i, [[37, 10, 0]])
	elif k == 2:
		sparks(i, [[37, 10, 2]])
	elif k == 3:
		sparks(i, [[37, 10, 0], [11, 16, 0]])

# ---- collect
func collect_frame(i: int, k: int) -> void:
	var o: float = [0.45, 0.85, 1.0, 1.0, 1.0, 1.0][k]
	var L := {}
	if k >= 4:
		collect_tail(i, k)
		return
	stem(L, 0.0, 36)
	calyx(L, 0.0, 14.0 * o)
	var b := Vector2(24.0, 36.0)
	var lift: float = [0.0, -1.0, 0.0, 1.0, 1.0, 1.0][k]
	var flash := k == 1
	# back petals (lower side petals first), then upper
	petal(L, b, -96.0 * o - 4.0, 15.0, 4.6, GOLD, GOLD_T, -0.04)
	petal(L, b, 96.0 * o + 4.0, 15.0, 4.6, GOLD, GOLD_T, -0.12)
	petal(L, b, 0.0, 22.0, 4.8, GOLD_BACK, GOLD_T)
	var s1 := L.duplicate()
	petal(L, b, -52.0 * o, 20.0, 5.0, GOLD, GOLD_T, 0.0, 0.8, s1)
	var s2 := L.duplicate()
	petal(L, b, 52.0 * o, 20.0, 5.0, GOLD, GOLD_T, -0.08, 0.8, s2)
	# heart in front of the petals
	var hs: float = [5.2, 7.2, 8.4, 8.4, 8.4, 8.4][k]
	var hy: float = 25.0 - lift * 0.0 - [0.0, 2.0, 3.0, 4.0, 4.0, 4.0][k]
	var snap := L.duplicate()
	var HL := {}
	K.heart_bevel(HL, 24.0, hy, hs, ["ff9ec4", "ffe0ee", "ffffff", "ffffff"] if flash else ["b5457a", "ff5a6e", "ff9ec4", "ffe0ee"], "ffffff")
	# heart gets its own dark outline so it separates from the petals
	for kk in HL.keys():
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = kk + d
			if not HL.has(n) and snap.has(n):
				L[n] = K.c("b5457a" if not flash else "ff5a6e")
	for kk in HL.keys():
		L[kk] = HL[kk]
	if flash:
		# short fat flash rays behind everything would clutter; use a big four-point star over the heart centre
		pass
	K.stamp(L, i)
	# sparkles and rising glitter
	if k == 0:
		sparks(i, [[10, 22, 0], [39, 20, 0]])
	elif k == 1:
		var F := {}
		K.sparkle(F, 24, 6, 4, "fff0a5", "ffffff")
		K.sparkle(F, 7, 17, 2, "ffd15c", "fff0a5")
		K.sparkle(F, 41, 17, 2, "ffd15c", "fff0a5")
		K.stamp(F, i, false)
		pink_spark(i, [[13, 9, 1], [35, 8, 1]])
	elif k == 2:
		sparks(i, [[8, 14, 2], [40, 12, 1], [24, 4, 1], [14, 6, 0], [34, 5, 0], [44, 24, 0]])
		pink_spark(i, [[5, 25, 1], [43, 30, 1]])
	elif k == 3:
		sparks(i, [[7, 9, 1], [41, 7, 2], [24, 2, 1], [12, 3, 0], [37, 3, 0], [4, 20, 0], [44, 17, 0]])
		pink_spark(i, [[9, 22, 1], [40, 24, 1]])

# last two frames: the heart lifts away and dissolves, then only a few sparkles remain
func collect_tail(i: int, k: int) -> void:
	if k == 4:
		var L := {}
		K.heart_bevel(L, 24.0, 20.0, 6.0, ["b5457a", "ff5a6e", "ff9ec4", "ffe0ee"], "ffffff")
		K.stamp(L, i)
		K.dissolve(i, 0.3)
		sparks(i, [[6, 5, 1], [42, 4, 1], [20, 1, 0], [30, 2, 0], [3, 14, 0], [45, 12, 0], [14, 30, 0], [36, 34, 0]])
		pink_spark(i, [[34, 12, 1], [13, 24, 0]])
	else:
		sparks(i, [[5, 3, 0], [43, 2, 0], [24, 12, 0], [10, 10, 0], [37, 22, 0]])
		pink_spark(i, [[36, 6, 0]])

func _init() -> void:
	K.setup(48, 48, 5, 2)
	for k in range(4):
		idle_frame(k, k)
	for k in range(6):
		collect_frame(4 + k, k)
	K.save_sheet(OUT, [["idle", 4, 6, true], ["collect", 6, 12, false]], [24, 46])
	quit()
