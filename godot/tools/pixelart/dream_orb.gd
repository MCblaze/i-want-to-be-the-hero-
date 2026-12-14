extends SceneTree
# Deterministic generator: dream orb (glass orb with a drifting dream-cloud), 64x64 cells, 6 columns x 3 rows.
#   row 0 idle x6 (dormant, dim, loop)  row 1 lit x6 (awake, motes orbit, loop)  row 2 burst x6 (touch, plays once)
# Run: Godot --headless --path godot --script res://tools/pixelart/dream_orb.gd
# Output: res://assets/pixelart/props/dream_orb.png + .json
# Provenance: authored procedurally, no external source; rights UNKNOWN. Palette only, hard alpha, 1 px 0a0f0d outline,
# light from the upper left, no glow in the sheet (the game draws glow).

const Kit := preload("res://tools/pixelart/pxkit.gd")
const OUT := "res://assets/pixelart/props/dream_orb"
const CX := 32
const CY := 32
const R := 16.0
const R_IN := 13.6

var K = Kit.new()

# ordered-dither ramp: smooth-ish bands, still hard pixels
func ramp(v: float, x: int, y: int, cols: Array, thr: Array, w: float) -> String:
	var res: String = cols[0]
	for i in range(thr.size()):
		var t: float = thr[i]
		if v >= t + w:
			res = cols[i + 1]
		elif v > t - w:
			var f: float = (v - (t - w)) / (2.0 * w)
			res = cols[i + 1] if f > K.bayer(x, y) else cols[i]
			break
		else:
			break
	return res

# scheme: dark->light sky ramp, rim colours, cloud colours
func scheme(kind: String) -> Dictionary:
	if kind == "idle":
		return {"sky": ["4a2f63", "1d7774", "1d7774", "45c7b3"], "sthr": [0.22, 0.5, 0.92],
			"rim": ["2d4337", "1d7774", "45c7b3"], "spec": "a8f0e0", "bounce": "45c7b3",
			"cl_hi": "c9a8e0", "cl_base": "7a4f96", "cl_sh": "4a2f63", "star": "a8f0e0", "swirl": "7a4f96"}
	if kind == "flash":
		return {"sky": ["ffe0ee", "ffffff", "ffffff", "ffffff"], "sthr": [0.3, 0.5, 0.8],
			"rim": ["ffd15c", "fff0a5", "ffffff"], "spec": "ffffff", "bounce": "fff0a5",
			"cl_hi": "ffffff", "cl_base": "ffe0ee", "cl_sh": "ff9ec4", "star": "ffd15c", "swirl": "ffe0ee"}
	return {"sky": ["4a2f63", "1d7774", "45c7b3", "a8f0e0"], "sthr": [0.26, 0.5, 0.8],
		"rim": ["1d7774", "45c7b3", "a8f0e0"], "spec": "ffffff", "bounce": "a8f0e0",
		"cl_hi": "ffffff", "cl_base": "ffe0ee", "cl_sh": "c9a8e0", "star": "fff0a5", "swirl": "ffe0ee"}

var K_cy := 32.0

# Dream cloud: a union of shaded puffs (back to front), flat underside, trailing wisp, clipped to the inner glass.
func paint_cloud(L: Dictionary, cx: float, cy: float, ph: float, amp: float, rclip: float, sc: Dictionary) -> void:
	# [dx, dy, radius] drawn in this order; the big centre puffs are in front
	var puffs := [[-3.2, 3.0, 3.4], [3.6, 3.0, 3.4], [-6.4, 0.6, 3.2], [6.6, 0.6, 3.6], [0.4, -2.2, 4.6]]
	var base := int(cy + 5.0)
	var cov := {}
	var tmp := {}
	for i in range(puffs.size()):
		var p: Array = puffs[i]
		var px: float = cx + p[0] + amp * sin(ph + float(i) * 1.9)
		var py: float = cy + p[1] + amp * 0.6 * cos(ph + float(i) * 2.3)
		var pr: float = p[2] + 0.45 * amp * sin(ph + float(i) * 2.9)
		for y in range(int(py - pr) - 1, int(py + pr) + 2):
			for x in range(int(px - pr) - 1, int(px + pr) + 2):
				if y > base:
					continue
				var nx := (x + 0.5 - px) / pr
				var ny := (y + 0.5 - py) / pr
				var d := nx * nx + ny * ny
				if d <= 1.0:
					var v := 0.60 - 0.26 * nx - 0.50 * ny - 0.10 * d
					var col: String = sc["cl_base"]
					if v >= 0.56:
						col = sc["cl_hi"]
					elif v < 0.30 or (d > 0.70 and nx + ny > 0.5):
						col = sc["cl_sh"]
					tmp[Vector2i(x, y)] = K.c(col)
	# solid underside: fill each column from its top to the flat base so no sky gaps show between puffs
	var tops := {}
	for k in tmp.keys():
		var kv: Vector2i = k
		if not tops.has(kv.x) or kv.y < tops[kv.x]:
			tops[kv.x] = kv.y
	for x in tops.keys():
		for y in range(int(tops[x]), base + 1):
			if not tmp.has(Vector2i(x, y)):
				tmp[Vector2i(x, y)] = K.c(sc["cl_sh"] if y >= base - 1 else sc["cl_base"])
	for k in tmp.keys():
		var kv: Vector2i = k
		var col: Color = tmp[kv]
		if kv.y == base:
			col = K.c(sc["cl_sh"])
		cov[kv] = col
	# small companion wisp, drifting the other way, upper right
	var wcx := cx + 8.5 - 2.5 * sin(ph)
	var wcy := cy - 8.5
	for y in range(int(wcy) - 3, int(wcy) + 4):
		for x in range(int(wcx) - 6, int(wcx) + 7):
			var nx := (x + 0.5 - wcx) / 4.2
			var ny := (y + 0.5 - wcy) / 1.7
			if nx * nx + ny * ny <= 1.0:
				cov[Vector2i(x, y)] = K.c(sc["cl_hi"] if ny < 0.0 and nx < 0.4 else sc["cl_base"])
	for k in cov.keys():
		var dx: float = k.x + 0.5 - CX
		var dy: float = k.y + 0.5 - K_cy
		if dx * dx + dy * dy <= rclip * rclip:
			L[k] = cov[k]

# build the orb body into layer L; kind = idle|lit|flash. ph = cloud phase (radians), cy = orb centre y
func orb_body(L: Dictionary, cy: int, r: float, kind: String, ph: float, amp: float, star_state: int, swirl: bool) -> void:
	var sc := scheme(kind)
	K_cy = float(cy)
	var rin := r - 2.4
	# sky
	for y in range(cy - int(r) - 1, cy + int(r) + 2):
		for x in range(CX - int(r) - 1, CX + int(r) + 2):
			var nx := (x + 0.5 - CX) / r
			var ny := (y + 0.5 - cy) / r
			var d := nx * nx + ny * ny
			if d > 1.0:
				continue
			var v := 0.62 - 0.14 * nx - 0.52 * ny - 0.10 * d
			K.put(L, x, y, ramp(v, x, y, sc["sky"], sc["sthr"], 0.045))
	# stars
	var stars := [[-8, -7], [7, -9], [10, 4], [-10, 6], [1, -11], [4, 10]]
	for k in range(stars.size()):
		var sx: int = CX + stars[k][0]
		var sy: int = cy + stars[k][1]
		if kind == "idle":
			if k < 3 and not (k == 1 and star_state == 3):
				K.put(L, sx, sy, sc["star"])
		else:
			var st := (star_state + k * 2) % 6
			if st == 0:
				K.sparkle(L, sx, sy, 1, "ffd15c", "ffffff")
			elif st == 5 or st == 1:
				K.put(L, sx, sy, "fff0a5")
			else:
				K.put(L, sx, sy, sc["star"])
	# swirl wisps (lit): three dashes rotating around the cloud
	if swirl:
		for j in range(3):
			var a := ph + float(j) * TAU / 3.0
			var rad := 10.0 - float(j) * 1.5
			for t in range(7):
				var aa := a + float(t) * 0.13
				var sx := CX + roundi(cos(aa) * rad * 1.05)
				var sy := cy + 1 + roundi(sin(aa) * rad * 0.8)
				K.put(L, sx, sy, "ffffff" if t > 4 else sc["swirl"])
	# cloud
	var cdx := 3.0 * sin(ph) if not swirl else 2.5 * sin(ph)
	paint_cloud(L, CX + cdx, float(cy) - 0.5, ph, amp, rin, sc)
	# glass rim
	for y in range(cy - int(r) - 1, cy + int(r) + 2):
		for x in range(CX - int(r) - 1, CX + int(r) + 2):
			var nx := (x + 0.5 - CX) / r
			var ny := (y + 0.5 - cy) / r
			var d := nx * nx + ny * ny
			if d <= 1.0 and d >= (rin / r) * (rin / r):
				var a := (nx + ny) * 0.7071
				var rc: Array = sc["rim"]
				var col: String = rc[1]
				if a < -0.35:
					col = rc[2]
				elif a > 0.25:
					col = rc[0]
				K.put(L, x, y, col)
	# bounce light on the lower right inside the rim
	for t in range(7):
		var aa := 0.15 + float(t) * 0.14
		var bx := CX + roundi(cos(aa) * (rin - 1.2))
		var by := cy + roundi(sin(aa) * (rin - 1.2))
		K.put(L, bx, by, sc["bounce"])
	# specular streak, upper left (curved), plus a dot
	for t in range(7):
		var aa := PI + 0.42 + float(t) * 0.12
		var hx := CX + roundi(cos(aa) * (r - 3.4))
		var hy := cy + roundi(sin(aa) * (r - 3.4))
		K.put(L, hx, hy, sc["spec"])
	K.put(L, CX - int(r * 0.45) - 3, cy - int(r * 0.45) - 5, sc["spec"])

func ray_layer(L: Dictionary, cy: int, r0: float, lens: Array, n: int, off: float) -> void:
	for i in range(n):
		var a := TAU * float(i) / float(n) + off
		var l: float = lens[i % lens.size()]
		var x0 := CX + roundi(cos(a) * r0)
		var y0 := cy + roundi(sin(a) * r0)
		var x1 := CX + roundi(cos(a) * (r0 + l))
		var y1 := cy + roundi(sin(a) * (r0 + l))
		var horiz := absf(cos(a)) >= absf(sin(a))
		K.line(L, x0, y0, x1, y1, "fff0a5")
		K.line(L, x0 + (0 if horiz else 1), y0 + (1 if horiz else 0), x1 + (0 if horiz else 1), y1 + (1 if horiz else 0), "ffd15c")
		K.put(L, x1, y1, "ffffff")

func ring_layer(L: Dictionary, cy: int, rad: float, gap_mod: int) -> void:
	for y in range(cy - int(rad) - 3, cy + int(rad) + 4):
		for x in range(CX - int(rad) - 3, CX + int(rad) + 4):
			var dx := x + 0.5 - CX
			var dy := y + 0.5 - cy
			var d := sqrt(dx * dx + dy * dy)
			if absf(d - rad) < 1.0:
				var ang := atan2(dy, dx)
				var seg := int(floor((ang + PI) / TAU * 16.0))
				if gap_mod > 0 and seg % gap_mod == 0:
					continue
				var col := "ffd15c"
				if dx + dy < -4.0:
					col = "fff0a5"
				elif dx + dy > 6.0:
					col = "c98a2e"
				K.put(L, x, y, col)

func spark2(L: Dictionary, cy: int, rad: float, ang: float, col: String) -> void:
	K.dot2(L, CX + roundi(cos(ang) * rad) - 1, cy + roundi(sin(ang) * rad) - 1, col)

func mote(L: Dictionary, x: int, y: int, a: String, b: String) -> void:
	# plus-shaped mote, centre at (x+1, y+1)
	K.put(L, x + 1, y, a)
	K.put(L, x, y + 1, a)
	K.put(L, x + 2, y + 1, a)
	K.put(L, x + 1, y + 2, a)
	K.put(L, x + 1, y + 1, b)

func mote_pos(a: float) -> Vector2i:
	var t := -0.35
	var ex := cos(a) * 23.0
	var ey := sin(a) * 9.0
	return Vector2i(CX + roundi(ex * cos(t) - ey * sin(t)) - 1, CY + roundi(ex * sin(t) + ey * cos(t)) - 1)

func _init() -> void:
	K.setup(64, 64, 6, 3)
	var bob_i := [0, 1, 1, 0, -1, -1]
	# ---- row 0: idle (6)
	for k in range(6):
		var L := {}
		var ph := TAU * float(k) / 6.0
		orb_body(L, CY + int(bob_i[k]), R, "idle", ph, 0.5, k, false)
		K.stamp(L, k)
	# ---- row 1: lit (6)
	for k in range(6):
		var ph := TAU * float(k) / 6.0
		var cyv: int = CY + int(bob_i[(k + 2) % 6])
		var a0 := TAU * float(k) / 6.0 + 0.5
		var a1 := a0 + PI
		var motes := [[a0, "ffd15c", "fff0a5"], [a1, "ff9ec4", "ffe0ee"]]
		# behind-the-orb motes first
		for m in motes:
			if sin(float(m[0])) < 0.0:
				var Lm := {}
				var p := mote_pos(float(m[0]))
				mote(Lm, p.x, p.y, m[1], m[2])
				K.stamp(Lm, 6 + k)
		var L := {}
		orb_body(L, cyv, R, "lit", ph, 1.8, k, true)
		K.stamp(L, 6 + k)
		for m in motes:
			if sin(float(m[0])) >= 0.0:
				var Lm := {}
				var p := mote_pos(float(m[0]))
				mote(Lm, p.x, p.y, m[1], m[2])
				K.stamp(Lm, 6 + k)
	# ---- row 2: burst (6)
	for k in range(6):
		var i := 12 + k
		var cyv := CY
		var kind := "lit"
		var rr := R
		if k == 0:
			kind = "flash"
			rr = 17.0
		elif k == 1:
			rr = 17.0
		var Rl := {}
		if k == 0:
			# flash star: four fat points, outlined
			for a in range(4):
				var ca: int = [1, 0, -1, 0][a]
				var sa: int = [0, 1, 0, -1][a]
				for t in range(int(rr) + 1, int(rr) + 10):
					var w := 2 if t < int(rr) + 3 else (1 if t < int(rr) + 7 else 0)
					for q in range(-w, w + 1):
						K.put(Rl, CX + ca * t + sa * q, cyv + sa * t + ca * q, "ffffff" if t < int(rr) + 6 else "fff0a5")
		elif k == 1:
			ring_layer(Rl, cyv, 21.0, 0)
		elif k == 2:
			ring_layer(Rl, cyv, 27.5, 4)
			ray_layer(Rl, cyv, rr + 1.0, [8.0, 5.0], 8, 0.2)
		elif k == 3:
			ray_layer(Rl, cyv, rr + 3.0, [11.0, 8.0], 12, 0.2)
		elif k == 4:
			ray_layer(Rl, cyv, rr + 9.0, [4.0, 3.0], 12, 0.2)
		K.stamp(Rl, i)
		# sparks
		var Sp := {}
		if k == 2:
			for q in range(3):
				spark2(Sp, cyv, 29.0, 0.7 + float(q) * 2.1, "ffffff")
		elif k == 3:
			for q in range(6):
				spark2(Sp, cyv, 28.0 + float(q % 2) * 1.0, 0.5 + float(q) * 1.05, "fff0a5" if q % 2 == 0 else "ffffff")
		elif k == 4:
			for q in range(6):
				spark2(Sp, cyv, 27.0 + float(q % 2) * 2.0, 0.1 + float(q) * 1.05, "ffd15c" if q % 2 == 0 else "ffffff")
			for q in range(4):
				var aa := 0.7 + float(q) * 1.57
				K.put(Sp, CX + roundi(cos(aa) * 22.0), cyv + roundi(sin(aa) * 22.0), "ffffff")
		elif k == 5:
			for q in range(3):
				spark2(Sp, cyv, 28.0, 1.3 + float(q) * 2.1, "ffd15c")
			K.put(Sp, CX + 20, cyv - 15, "ffffff")
			K.put(Sp, CX - 21, cyv + 12, "fff0a5")
			K.put(Sp, CX + 4, cyv + 26, "ffffff")
			K.put(Sp, CX - 12, cyv - 24, "ffffff")
		K.stamp(Sp, i, k < 5 or true)
		var L := {}
		var ph := TAU * float(k) / 6.0 + 0.4
		orb_body(L, cyv, rr, kind, ph, 1.8, k, true)
		K.stamp(L, i)
	K.save_sheet(OUT, [["idle", 6, 6, true], ["lit", 6, 8, true], ["burst", 6, 14, false]], [32, 32])
	quit()
