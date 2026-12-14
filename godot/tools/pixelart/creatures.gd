extends SceneTree
# Deterministic pixel-art generator for the Level 1 creatures (spitter, diver, pup).
# Run: Godot --headless --path godot --script res://tools/pixelart/creatures.gd
# Palette-only, hard alpha, 1px outline 0a0f0d, light from upper left. Provenance: authored procedurally, no external source; rights UNKNOWN.

const CW := 96
const CH := 96
const OL := "0a0f0d"
const OUT_DIR := "res://assets/pixelart/creatures/"

var fr: Image
var _cc := {}
var previews: Array = []  # [label, [Image frames]]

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

func star(x: int, y: int, r: int, hex: String) -> void:
	px(x, y, hex)
	for k in range(1, r + 1):
		px(x - k, y, hex)
		px(x + k, y, hex)
		px(x, y - k, hex)
		px(x, y + k, hex)

func line(x0: float, y0: float, x1: float, y1: float, hex: String, t: int = 1, ol: bool = false) -> void:
	var n: int = int(maxf(absf(x1 - x0), absf(y1 - y0)))
	if n < 1:
		n = 1
	if ol:
		for i in n + 1:
			var f: float = float(i) / n
			rect(int(round(x0 + (x1 - x0) * f)) - 1, int(round(y0 + (y1 - y0) * f)) - 1, t + 2, t + 2, OL)
	for i in n + 1:
		var f2: float = float(i) / n
		rect(int(round(x0 + (x1 - x0) * f2)), int(round(y0 + (y1 - y0) * f2)), t, t, hex)

# shaded ellipse; ramp = [shade, base, light, (highlight)]; ang rotates; ymax clips the bottom
func ell(cx: float, cy: float, rx: float, ry: float, ramp: Array, ang: float = 0.0, ol: bool = true, ymax: float = 999.0) -> void:
	var m: int = int(ceil(maxf(rx, ry))) + 3
	var ca: float = cos(ang)
	var sa: float = sin(ang)
	var x0: int = int(cx) - m
	var y0: int = int(cy) - m
	if ol:
		for y in range(y0, y0 + 2 * m + 1):
			if y + 0.5 > ymax + 1.0:
				continue
			for x in range(x0, x0 + 2 * m + 1):
				var dx: float = x + 0.5 - cx
				var dy: float = y + 0.5 - cy
				var lx: float = dx * ca + dy * sa
				var ly: float = -dx * sa + dy * ca
				var a: float = lx / (rx + 1.0)
				var b: float = ly / (ry + 1.0)
				if a * a + b * b <= 1.0:
					px(x, y, OL)
	for y in range(y0, y0 + 2 * m + 1):
		if y + 0.5 > ymax:
			continue
		for x in range(x0, x0 + 2 * m + 1):
			var dx2: float = x + 0.5 - cx
			var dy2: float = y + 0.5 - cy
			var lx2: float = dx2 * ca + dy2 * sa
			var ly2: float = -dx2 * sa + dy2 * ca
			var a2: float = lx2 / rx
			var b2: float = ly2 / ry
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

func eye(x: float, y: float, state: String, rx: float, ry: float, ramp: Array, small_pupil: bool = false, mark: String = OL, lid: String = "") -> void:
	var ix: int = int(round(x))
	var iy: int = int(round(y))
	match state:
		"open", "wide", "angry":
			ell(x, y, rx, ry, ramp, 0.0, false)
			var ph: int = 2 if small_pupil else 3
			var pxx: int = ix + 0
			rect(pxx, iy - 1, 2, ph, OL)
			px(pxx, iy - 1, "ffffff")
			if state == "angry":
				line(ix - rx - 1, iy - ry - 1, ix + rx, iy - ry + 2, OL, 1)
		"blink":
			for i in range(-int(rx), int(rx) + 1):
				px(ix + i, iy, mark)
		"shut":
			px(ix - 2, iy + 1, mark)
			px(ix - 1, iy, mark)
			px(ix, iy, mark)
			px(ix + 1, iy, mark)
			px(ix + 2, iy + 1, mark)
		"x":
			for k in range(-2, 3):
				px(ix + k, iy + k, mark)
				px(ix + k, iy - k, mark)
		"half":
			ell(x, y, rx, ry, ramp, 0.0, false)
			rect(ix - int(rx), iy - int(ry), int(rx) * 2 + 1, int(ry) - 0, lid if lid != "" else ramp[0])
			rect(ix, iy, 2, 2, OL)
			for i in range(-int(rx), int(rx) + 1):
				px(ix + i, iy - 1, OL)

# ---------------------------------------------------------------- spitter
func draw_spitter(p: Dictionary) -> void:
	var sh: float = p.get("sh", 24.0)
	var crx: float = p.get("crx", 23.0)
	var cry: float = p.get("cry", 18.0)
	var lean: float = p.get("lean", 0.0)
	var mouth: float = p.get("mouth", 0.0)
	var mcore: String = p.get("mcore", "")
	var eyes: String = p.get("eyes", "open")
	var flash: bool = p.get("flash", false)
	var spore: Vector3 = p.get("spore", Vector3(0, 0, 0))
	var puffs: Array = p.get("puffs", [])
	var pur: Array = ["4a2f63", "7a4f96", "c9a8e0", "ffffff"]
	var stem: Array = ["b08a50", "fff0a5", "ffe0ee", "ffffff"]
	var moss: Array = ["1f4a2c", "2f6b3a", "52803a", "86bb52"]
	if flash:
		pur = ["c9a8e0", "ffffff", "ffffff"]
		stem = ["ffffff", "ffffff", "ffffff"]
		moss = ["ffffff", "ffffff", "ffffff"]
	var cx: float = 48.0 + lean
	var capy: float = 88.0 - sh - cry * 0.45
	# little moss feet and flared base
	ell(37, 86, 5, 3, moss)
	ell(59, 86, 5, 3, moss)
	ell(48, 85, 12, 4, stem)
	ell(48.0 + lean * 0.5, 88.0 - sh * 0.5 + 1.0, 8.0, sh * 0.5 + 1.0, stem, 0.0, true, 87.0)
	# cap: dome with a flat underside and dark gills
	ell(cx, capy, crx, cry, pur, 0.0, true, capy + cry * 0.45)
	ell(cx, capy + cry * 0.45, crx * 0.97, cry * 0.2, ["3a2f33", "4a2f63", "4a2f63"] if not flash else ["c9a8e0", "c9a8e0", "ffffff"])
	# spots
	var spots: Array = [Vector3(-12, -9, 3), Vector3(1, -13, 2), Vector3(-4, -5, 2), Vector3(14, -8, 2)]
	for s in spots:
		var sx: float = cx + s.x * crx / 23.0
		var sy: float = capy + s.y * cry / 18.0
		disc(sx + 0.5, sy + 0.5, s.z, "ff9ec4" if not flash else "c9a8e0")
		disc(sx, sy, s.z - 0.5 if s.z > 2 else s.z - 0.2, "ffe0ee")
	px(int(cx - 14 * crx / 23.0), int(capy - 4), "ffffff")
	px(int(cx - 13 * crx / 23.0), int(capy - 5), "ffffff")
	# face
	var ex1: float = cx + crx * 0.08
	var ex2: float = cx + crx * 0.48
	var ey: float = capy - 3.0
	var ew: float = 4.0 if eyes != "wide" else 4.6
	var eh: float = 4.8 if eyes != "wide" else 5.6
	var estate: String = eyes if eyes != "wide" else "open"
	var ramp_e: Array = ["b4c2ae", "ffffff", "ffffff"]
	var mk: String = OL if flash else "ffe0ee"
	eye(ex1, ey, estate, ew, eh, ramp_e, eyes == "wide", mk)
	eye(ex2, ey, estate, ew, eh, ramp_e, eyes == "wide", mk)
	var mx: float = cx + crx - 3.5
	var my: float = capy + cry * 0.3
	var mrx: float = 2.2 + mouth * 0.7
	var mry: float = 2.2 + mouth * 0.9
	ell(mx, my, mrx, mry, ["b5457a", "ff5a6e", "ff9ec4"] if not flash else ["ffffff", "ffffff", "ffffff"])
	if mcore == "dark":
		ell(mx + 0.5, my + 0.5, mrx * 0.6, mry * 0.6, ["3a2f33", "4a2f63", "4a2f63"], 0.0, false)
	elif mcore == "glow":
		ell(mx, my, mrx * 0.6, mry * 0.6, ["ffd15c", "fff0a5", "ffffff"], 0.0, false)
	if spore.z > 0.0:
		ell(mx + spore.x, my + spore.y, spore.z, spore.z, ["b5457a", "ff9ec4", "ffe0ee"])
	finish()
	# fx without outline
	if mcore == "glow":
		var g: int = int(mouth)
		star(int(mx) + 7 + g, int(my) - 7 - g, 1, "ffe0ee")
		star(int(mx) - 2, int(my) - 9 - g, 1, "ff9ec4")
		px(int(mx) + 9 + g, int(my) + 3, "ff9ec4")
	for pf in puffs:
		var v: Vector3 = pf
		disc(cx + v.x, capy + v.y, v.z, "ff9ec4")
		px(int(cx + v.x - 1), int(capy + v.y - 1), "ffe0ee")

# ---------------------------------------------------------------- diver
func thread(bx: float, ytop: float, slack: float) -> void:
	var n: int = int(ytop)
	for y in range(0, n):
		var f: float = float(y) / maxf(ytop, 1.0)
		var x: float = 48.0 + (bx - 48.0) * f + sin(y * 0.4) * slack * (1.0 - f)
		px(int(round(x)), y, "b4c2ae")

func draw_diver(p: Dictionary) -> void:
	var bx: float = p.get("bx", 48.0)
	var by: float = p.get("by", 36.0)
	var sx: float = p.get("sx", 1.0)
	var sy: float = p.get("sy", 1.0)
	var a: float = p.get("a", 0.5)
	var st: int = p.get("st", 6)
	var eyes: String = p.get("eyes", "open")
	var red: bool = p.get("red", false)
	var flash: bool = p.get("flash", false)
	var thr: String = p.get("thr", "taut")
	var slack: float = p.get("slack", 0.0)
	var body: bool = p.get("body", true)
	var lines: int = p.get("lines", 0)
	var sparks: Array = p.get("sparks", [])
	var T: Array = ["1d7774", "45c7b3", "a8f0e0", "ffffff"]
	var W: Array = ["45c7b3", "a8f0e0", "ffffff"]
	if flash:
		T = ["a8f0e0", "ffffff", "ffffff"]
		W = ["ffffff", "ffffff", "ffffff"]
	var rx: float = 15.0 * sx
	var ry: float = 16.0 * sy
	if body:
		# stinger first so the bulb covers its root
		for i in st:
			var hw: float = (st - i) * 0.5 + 0.5
			var y: int = int(by + ry - 1) + i
			for x in range(int(round(bx - hw)), int(round(bx + hw)) + 1):
				px(x, y, "fff0a5" if not flash else "ffffff")
			px(int(round(bx + hw)), y, "c98a2e" if not flash else "c9a8e0")
		var cw: float = cos(a)
		var sw: float = sin(a)
		var wcx: float = 11.0 + 9.0 * cw
		var wcy: float = by - 5.0 - 9.0 * sw
		ell(bx - wcx, wcy, 11, 4, W, a)
		ell(bx + wcx, wcy, 11, 4, W, -a)
		# antennae with glimmer tips
		line(bx - 5, by - ry + 1, bx - 9, by - ry - 6, "45c7b3" if not flash else "ffffff", 1)
		line(bx + 5, by - ry + 1, bx + 9, by - ry - 6, "45c7b3" if not flash else "ffffff", 1)
		rect(int(bx) - 11, int(by - ry) - 9, 2, 2, "ffd15c")
		rect(int(bx) + 9, int(by - ry) - 9, 2, 2, "ffd15c")
		ell(bx, by, rx, ry, T)
		if not flash:
			disc(bx - 4, by + ry * 0.55, 1.2, "ffd15c")
			disc(bx + 6, by + ry * 0.6, 1.2, "ffd15c")
			px(int(bx), int(by + ry * 0.7), "fff0a5")
		var er: Array = ["b5457a", "ff5a6e", "ff9ec4"] if red else ["b4c2ae", "ffffff", "ffffff"]
		var estate: String = eyes
		if red and eyes == "open":
			estate = "angry"
		var mk: String = "ffffff" if not flash else OL
		eye(bx - 4, by - 3 * sy, estate, 4.0, 4.5, er, red, mk, "45c7b3")
		eye(bx + 7, by - 3 * sy, estate, 4.0, 4.5, er, red, mk, "45c7b3")
	finish()
	# thread (1px silk, no outline) and fx
	var topy: float = by - ry
	if thr == "taut":
		thread(bx, topy, 0.0)
	elif thr == "slack":
		thread(bx, topy, slack)
	elif thr == "cut":
		for y in range(0, 12):
			px(48 + (1 if y > 8 else 0), y, "b4c2ae")
		for y in range(int(topy) - 7, int(topy)):
			px(int(bx) + ((y - int(topy)) % 2), y, "b4c2ae")
	for i in lines:
		var lx: int = int(bx) - 14 + i * 9
		for k in range(0, 7 + (i % 2) * 4):
			px(lx, int(by - ry) - 4 - k * 1 - 6 + (i % 2) * 2, "ffffff" if k % 3 != 2 else "a8f0e0")
	for s in sparks:
		var v: Vector3 = s
		var c1: String = "ffd15c"
		if int(v.x + v.y) % 3 == 1:
			c1 = "ffffff"
		elif int(v.x + v.y) % 3 == 2:
			c1 = "a8f0e0"
		star(int(v.x), int(v.y), int(v.z), c1)

# ---------------------------------------------------------------- pup
func shield(sx: int, sy: int, h: int, w: int, shear: float, flat: bool) -> void:
	# vertical plank shield; flat=true draws it lying on its side (w x h swapped)
	if flat:
		for c in h:
			for r in w:
				var colr: String = "8a6a3e"
				if r == 0: colr = "b08a50"
				elif r == w - 1: colr = "5e4628"
				elif r == w / 2: colr = "3e2a1a"
				if c >= 6 and c <= 8: colr = "5e4628"
				if c >= h - 9 and c <= h - 7: colr = "5e4628"
				px(sx + c, sy + r, colr)
		for c in h:
			px(sx + c, sy - 1, OL)
			px(sx + c, sy + w, OL)
		for r in w:
			px(sx - 1, sy + r, OL)
			px(sx + h, sy + r, OL)
		px(sx + 2, sy + 2, "c98a2e")
		px(sx + h - 3, sy + 2, "c98a2e")
		return
	for r in h:
		var x0: int = sx + int(round(shear * r / h))
		for c in w:
			if r == 0 and (c == 0 or c == w - 1):
				continue
			var colr2: String = "8a6a3e"
			if c == 0 or c == 6: colr2 = "b08a50"
			elif c == 4 or c == w - 1: colr2 = "5e4628"
			elif c == 5: colr2 = "3e2a1a"
			if (r >= 6 and r <= 8) or (r >= h - 12 and r <= h - 10):
				colr2 = "5e4628" if c != 0 and c != 6 else "8a6a3e"
				if c == 2 or c == 9:
					colr2 = "c98a2e" if r == 7 or r == h - 11 else colr2
			px(x0 + c, sy + r, colr2)
		px(x0 - 1, sy + r, OL)
		px(x0 + w, sy + r, OL)
	for c in w:
		px(sx + c, sy - 1, OL)
		px(sx + int(round(shear)) + c, sy + h, OL)

func leaf(ax: float, ay: float, dir: float, ln: float, ramp: Array) -> void:
	ell(ax + cos(dir) * ln * 0.5, ay + sin(dir) * ln * 0.5, ln * 0.5 + 1.0, 3.2, ramp, dir)

func draw_pup(p: Dictionary) -> void:
	var bob: float = p.get("bob", 0.0)
	var lx: float = p.get("lx", 0.0)  # whole body x shift
	var legs: Array = p.get("legs", [0, 0, 0, 0])
	var lsh: Array = p.get("lsh", [0, 0, 0, 0])
	var ear_a: float = p.get("ea", 2.5)
	var ear_b: float = p.get("eb", 3.9)
	var tuft: float = p.get("tuft", 0.0)
	var eyes: String = p.get("eyes", "open")
	var flash: bool = p.get("flash", false)
	var shx: int = p.get("shx", 68)
	var shy: int = p.get("shy", 46)
	var shear: float = p.get("shear", 0.0)
	var shflat: bool = p.get("shflat", false)
	var noshield: bool = p.get("noshield", false)
	var hy: float = p.get("hy", 0.0)  # head drop
	var sq: float = p.get("sq", 1.0)  # body vertical squash
	var mound: bool = p.get("mound", false)
	var scatter: Array = p.get("scatter", [])
	var G: Array = ["3f8a40", "6fa044", "a6dc6c", "c9ef8a"]
	var LG: Array = ["14231f", "1f4a2c", "2f6b3a"]
	var NG: Array = ["1f4a2c", "2f6b3a", "52803a"]
	var EAR: Array = ["1f4a2c", "3f8a40", "86bb52"]
	if flash:
		G = ["c9ef8a", "ffffff", "ffffff", "ffffff"]
		LG = ["c9ef8a", "c9ef8a", "ffffff"]
		NG = ["c9ef8a", "ffffff", "ffffff"]
		EAR = ["c9ef8a", "ffffff", "ffffff"]
	var by: float = 62.0 + bob
	if mound:
		# defeat: a low mound of moss with the leaf tuft on top
		ell(44 + lx, 82, 27, 8, G, 0.0, true, 88.0)
		for k in 3:
			leaf(40 + lx + (k - 1) * 4, 76, -1.9 + k * 0.5, 9, EAR)
		for k in 3:
			var ax: float = 28 + lx + k * 14
			leaf(ax, 81, -0.2 + k * 0.9 - 0.9, 9, ["1f4a2c", "3f8a40", "86bb52"])
		finish()
		for s in scatter:
			var v: Vector3 = s
			var cc: String = "86bb52" if int(v.x) % 2 == 0 else "a6dc6c"
			rect(int(v.x), int(v.y), 2, 1, cc)
			px(int(v.x) + 1, int(v.y) - 1, cc)
		if not noshield:
			pass
		return
	# far legs (behind body)
	var lxs: Array = [26, 36, 47, 57]
	for k in [1, 3]:
		var lift: float = legs[k]
		var xx: float = lxs[k] + lx + lsh[k]
		ell(xx, 83.0 - lift, 3.6, 5.5, LG)
		ell(xx + 1.0, 87.0 - lift, 4.6, 2.2, LG)
	# body
	ell(40 + lx, by, 21, 16 * sq, G, 0.0, true, 87.0)
	# moss speckles (deterministic)
	if not flash:
		var sp: Array = [Vector2(-14, -8), Vector2(-9, -12), Vector2(-4, -13), Vector2(5, -12), Vector2(-16, -2), Vector2(1, -8)]
		for v in sp:
			var qx: int = int(40 + lx + v.x)
			var qy: int = int(by + v.y * sq)
			rect(qx, qy, 3, 2, "86bb52")
			px(qx + 1, qy - 1, "a6dc6c")
		var dk: Array = [Vector2(8, 4), Vector2(14, 0), Vector2(-6, 8), Vector2(-14, 7)]
		for v2 in dk:
			rect(int(40 + lx + v2.x), int(by + v2.y * sq), 3, 2, "3f8a40")
	# tuft on the back
	var tx: float = 31 + lx
	var ty: float = by - 13.0 * sq
	for k in 3:
		leaf(tx + (k - 1) * 2, ty + 1, -1.95 + k * 0.5 + tuft, 12, ["1f4a2c", "3f8a40", "a6dc6c"] if not flash else EAR)
	if not flash:
		px(int(tx), int(ty - 12), "ff9ec4")
		px(int(tx), int(ty - 13), "ffe0ee")
	# far ear behind the head
	leaf(58 + lx, 47.0 + bob + hy, ear_b, 11, EAR)
	# head
	var hx: float = 57 + lx
	var hyy: float = 56.0 + bob + hy
	ell(hx, hyy, 10.5, 9.5, G)
	# near ear (floppy leaf)
	leaf(53 + lx, 48.0 + bob + hy, ear_a, 12, EAR)
	# face
	var ex: float = hx + 3.0
	var ey: float = hyy - 2.0
	eye(ex, ey, eyes, 3.6, 4.2, ["b4c2ae", "ffffff", "ffffff"], false)
	rect(int(hx) + 9, int(hyy) + 1, 3, 2, "3a2f33")
	px(int(hx) + 9, int(hyy) + 1, "4a2f63")
	if not flash:
		rect(int(hx) + 1, int(hyy) + 3, 2, 1, "ff9ec4")
		px(int(hx) + 7, int(hyy) + 4, "ffffff")
	# near legs in front of the belly
	for k in [0, 2]:
		var lift2: float = legs[k]
		var xx2: float = lxs[k] + lx + lsh[k]
		ell(xx2, 83.0 - lift2, 3.8, 5.5, NG)
		ell(xx2 + 1.0, 87.0 - lift2, 4.8, 2.3, NG)
	# plank shield held in front
	if not noshield:
		shield(shx + int(lx), shy, 42, 12, shear, shflat)
		if not shflat:
			ell(shx + lx + 1.0, shy + 24.0 + bob, 3.4, 3.0, NG)
	finish()
	for s2 in scatter:
		var v3: Vector3 = s2
		var cc2: String = "86bb52" if int(v3.x) % 2 == 0 else "c9ef8a"
		rect(int(v3.x), int(v3.y), 2, 1, cc2)
		px(int(v3.x) + 1, int(v3.y) - 1, cc2)

# ---------------------------------------------------------------- frame specs
func spitter_frames() -> Array:
	var f: Array = []
	# idle: slow breathing, a blink, a gentle sway
	f.append(["idle", {"sh": 24.0, "lean": 0.0}])
	f.append(["idle", {"sh": 25.0, "lean": 0.0, "crx": 23.0}])
	f.append(["idle", {"sh": 26.0, "lean": 1.0, "eyes": "blink"}])
	f.append(["idle", {"sh": 25.0, "lean": -1.0}])
	# telegraph: crouch, inflate, glow in the mouth
	f.append(["telegraph", {"sh": 19.0, "crx": 26.0, "cry": 16.0, "lean": -1.0, "eyes": "wide", "mouth": 1.0}])
	f.append(["telegraph", {"sh": 25.0, "crx": 27.0, "cry": 20.0, "lean": -2.0, "eyes": "wide", "mouth": 2.0, "mcore": "glow"}])
	f.append(["telegraph", {"sh": 27.0, "crx": 28.0, "cry": 21.0, "lean": -3.0, "eyes": "wide", "mouth": 4.0, "mcore": "glow"}])
	# spit: lunge with a spore ball, then recoil and settle
	f.append(["spit", {"sh": 20.0, "crx": 25.0, "cry": 16.0, "lean": 4.0, "eyes": "shut", "mouth": 5.0, "mcore": "dark", "spore": Vector3(3, 0, 4)}])
	f.append(["spit", {"sh": 23.0, "crx": 24.0, "cry": 17.0, "lean": 3.0, "eyes": "shut", "mouth": 4.0, "mcore": "dark", "spore": Vector3(15, -3, 3), "puffs": [Vector3(26, 3, 2), Vector3(22, 12, 1)]}])
	f.append(["spit", {"sh": 25.0, "crx": 23.0, "cry": 18.0, "lean": 1.0, "mouth": 2.0, "puffs": [Vector3(30, -1, 2), Vector3(27, 7, 1), Vector3(33, 5, 1)]}])
	# hurt
	f.append(["hurt", {"flash": true, "sh": 18.0, "crx": 27.0, "cry": 14.0, "lean": -2.0, "eyes": "x", "mouth": 2.0}])
	f.append(["hurt", {"sh": 22.0, "crx": 22.0, "cry": 18.0, "lean": -5.0, "eyes": "shut", "mouth": 3.0, "mcore": "dark"}])
	# die
	f.append(["die", {"flash": true, "sh": 21.0, "crx": 25.0, "cry": 16.0, "lean": 0.0, "eyes": "x", "mouth": 3.0}])
	f.append(["die", {"sh": 14.0, "crx": 26.0, "cry": 13.0, "lean": -2.0, "eyes": "x", "mouth": 2.0, "puffs": [Vector3(-20, -10, 2), Vector3(22, -12, 2), Vector3(0, -22, 2), Vector3(-26, 0, 1)]}])
	f.append(["die", {"sh": 8.0, "crx": 27.0, "cry": 10.0, "lean": 0.0, "eyes": "x", "mouth": 1.0, "puffs": [Vector3(-26, -14, 3), Vector3(26, -16, 3), Vector3(-10, -26, 2), Vector3(12, -28, 2), Vector3(-32, 2, 1), Vector3(32, -2, 1)]}])
	f.append(["die", {"sh": 3.0, "crx": 28.0, "cry": 7.0, "lean": 0.0, "eyes": "shut", "mouth": 0.0, "puffs": [Vector3(-24, -26, 2), Vector3(22, -30, 2), Vector3(-6, -36, 1), Vector3(8, -22, 1), Vector3(-34, -10, 1), Vector3(34, -14, 1)]}])
	return f

func diver_frames() -> Array:
	var f: Array = []
	var ba: Array = [0.8, 0.3, -0.3, 0.45]
	var bb: Array = [36.0, 37.0, 38.0, 37.0]
	for i in 4:
		f.append(["hang", {"by": bb[i], "a": ba[i], "st": 6, "eyes": "blink" if i == 2 else "open"}])
	f.append(["tell", {"by": 33.0, "sy": 0.92, "sx": 1.05, "a": 1.0, "red": true, "st": 8, "bx": 48.0}])
	f.append(["tell", {"by": 31.0, "sy": 0.9, "sx": 1.08, "a": 0.2, "red": true, "st": 10, "bx": 45.0}])
	f.append(["tell", {"by": 31.0, "sy": 0.9, "sx": 1.08, "a": 1.0, "red": true, "st": 10, "bx": 51.0, "sparks": [Vector3(48, 54, 1)]}])
	f.append(["drop", {"by": 58.0, "sy": 1.2, "sx": 0.86, "a": 1.35, "red": true, "st": 10, "lines": 3}])
	f.append(["drop", {"by": 62.0, "sy": 1.25, "sx": 0.82, "a": 1.45, "red": true, "st": 10, "lines": 3}])
	f.append(["rest", {"by": 66.0, "sy": 0.78, "sx": 1.15, "a": -0.7, "eyes": "x", "st": 4, "thr": "slack", "slack": 3.0}])
	f.append(["rest", {"by": 64.0, "sy": 0.9, "sx": 1.05, "a": -0.35, "eyes": "half", "st": 5, "thr": "slack", "slack": 2.0, "sparks": [Vector3(38, 38, 1), Vector3(58, 36, 1), Vector3(48, 31, 1)]}])
	f.append(["rest", {"by": 60.0, "sy": 1.0, "sx": 1.0, "a": 0.2, "st": 6}])
	f.append(["die", {"flash": true, "by": 36.0, "a": 0.9, "eyes": "x", "st": 6}])
	f.append(["die", {"by": 42.0, "sy": 0.85, "sx": 1.1, "a": -0.9, "eyes": "x", "st": 5, "thr": "slack", "slack": 4.0, "bx": 51.0, "sparks": [Vector3(30, 28, 1), Vector3(68, 30, 1)]}])
	f.append(["die", {"by": 68.0, "sy": 0.8, "sx": 0.8, "a": -1.2, "eyes": "x", "st": 4, "thr": "cut", "bx": 46.0, "sparks": [Vector3(28, 48, 1), Vector3(66, 52, 2), Vector3(48, 22, 1)]}])
	f.append(["die", {"body": false, "thr": "none", "by": 80.0, "sparks": [Vector3(48, 74, 3), Vector3(34, 66, 2), Vector3(62, 68, 2), Vector3(28, 82, 1), Vector3(68, 80, 1), Vector3(42, 84, 1), Vector3(56, 60, 1), Vector3(48, 54, 1)]}])
	return f

func pup_frames() -> Array:
	var f: Array = []
	# walk 6: diagonal gait, body bob, lagging ears and tuft
	for i in 6:
		var ph: float = float(i) / 6.0 * TAU
		var legs: Array = []
		var lsh: Array = []
		var offs: Array = [0.0, PI, PI, 0.0]
		for k in 4:
			legs.append(maxf(0.0, sin(ph + offs[k])) * 5.0)
			lsh.append(round(cos(ph + offs[k]) * 2.0))
		f.append(["walk", {"bob": -absf(sin(ph + 0.4)) * 1.6, "legs": legs, "lsh": lsh, "ea": 2.5 + sin(ph - 0.8) * 0.4, "eb": 3.9 + sin(ph - 1.2) * 0.35, "tuft": sin(ph - 1.0) * 0.22, "eyes": "blink" if i == 4 else "open", "shy": 46 + int(round(sin(ph) * 1.0))}])
	# guard: crouch behind the shield
	f.append(["guard", {"bob": 3.0, "hy": 2.0, "legs": [0, 0, 0, 0], "lsh": [-2, 0, 0, 2], "eyes": "angry", "shx": 73, "shy": 42, "ea": 2.2, "eb": 3.5, "tuft": 0.15, "sq": 0.9}])
	f.append(["guard", {"bob": 3.0, "hy": 3.0, "legs": [0, 0, 0, 0], "lsh": [-2, 0, 0, 2], "eyes": "angry", "shx": 71, "shy": 43, "lx": -1.0, "ea": 2.0, "eb": 3.3, "tuft": -0.1, "sq": 0.88}])
	# hurt
	f.append(["hurt", {"flash": true, "bob": 3.0, "sq": 0.86, "legs": [0, 0, 0, 0], "lsh": [-2, 0, 0, 2], "eyes": "x", "shx": 64, "shy": 40, "ea": 1.4, "eb": 4.6, "tuft": -0.3, "lx": -2.0}])
	f.append(["hurt", {"bob": 1.0, "lx": -3.0, "legs": [0, 0, 0, 0], "lsh": [-3, -1, 1, 3], "eyes": "shut", "shx": 70, "shy": 46, "ea": 3.0, "eb": 4.4, "tuft": 0.3}])
	# die: pop up, slump, deflate, leave a moss mound
	f.append(["die", {"flash": true, "bob": -8.0, "legs": [4, 2, 3, 5], "lsh": [-3, -1, 2, 3], "eyes": "x", "shx": 62, "shy": 36, "ea": 4.4, "eb": 5.2, "tuft": 0.5, "lx": -2.0}])
	f.append(["die", {"bob": 5.0, "sq": 0.78, "legs": [0, 0, 0, 0], "lsh": [-3, -1, 1, 3], "eyes": "x", "shx": 56, "shy": 46, "shear": 14.0, "ea": 2.0, "eb": 3.6, "tuft": -0.4, "lx": -3.0, "scatter": [Vector3(20, 40, 0), Vector3(66, 34, 1)]}])
	f.append(["die", {"bob": 9.0, "sq": 0.6, "hy": 3.0, "legs": [0, 0, 0, 0], "lsh": [-6, -1, 2, 6], "eyes": "x", "noshield": true, "ea": 1.8, "eb": 3.2, "tuft": -0.6, "scatter": [Vector3(18, 50, 0), Vector3(70, 44, 1), Vector3(30, 38, 1), Vector3(62, 52, 0)]}])
	f.append(["die", {"mound": true, "noshield": true, "scatter": [Vector3(14, 70, 0), Vector3(76, 72, 1), Vector3(24, 60, 1), Vector3(68, 62, 0), Vector3(48, 56, 1)]}])
	return f

# ---------------------------------------------------------------- sheet writer
func build(name: String, frames: Array, cols: int, fps: Dictionary, loops: Dictionary, pivot: Array, which: int) -> void:
	var rows: int = int(ceil(float(frames.size()) / cols))
	var sheet: Image = Image.create(cols * CW, rows * CH, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	var meta_frames: Array = []
	var counts: Dictionary = {}
	var clip_imgs: Dictionary = {}
	var clip_order: Array = []
	for i in frames.size():
		var clip: String = frames[i][0]
		var p: Dictionary = frames[i][1]
		fr = Image.create(CW, CH, false, Image.FORMAT_RGBA8)
		fr.fill(Color(0, 0, 0, 0))
		match which:
			0: draw_spitter(p)
			1: draw_diver(p)
			2: draw_pup(p)
		var n: int = counts.get(clip, 0)
		counts[clip] = n + 1
		meta_frames.append({"name": "%s_%d" % [clip, n], "clip": clip})
		sheet.blit_rect(fr, Rect2i(0, 0, CW, CH), Vector2i((i % cols) * CW, (i / cols) * CH))
		if not clip_imgs.has(clip):
			clip_imgs[clip] = []
			clip_order.append(clip)
		clip_imgs[clip].append(fr)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	sheet.save_png(OUT_DIR + name + ".png")
	var meta: Dictionary = {"cell": [CW, CH], "columns": cols, "rows": rows, "frames": meta_frames, "fps": fps, "loop": loops, "pivot": pivot, "source": "authored procedurally by Claude workers, no external source; rights UNKNOWN"}
	var fa: FileAccess = FileAccess.open(OUT_DIR + name + ".json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "  "))
	fa.close()
	for c in clip_order:
		previews.append([name.to_upper() + " " + String(c).to_upper(), clip_imgs[c]])

# ---------------------------------------------------------------- preview
const GLYPHS := {
	"A": "010101111101101", "D": "110101101101110", "E": "111100110100111", "G": "011100101101011",
	"H": "101101111101101", "I": "111010010010111", "K": "101101110101101", "L": "100100100100111",
	"N": "110101101101101", "O": "010101101101010", "P": "110101110100100", "R": "110101110101101",
	"S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010",
	"W": "101101101111101", "C": "011100100100011", "M": "101111111101101", "Y": "101101010010010",
}

func text(img: Image, x: int, y: int, s: String, c: Color, sc: int) -> void:
	var cx: int = x
	for ch in s:
		if GLYPHS.has(ch):
			var g: String = GLYPHS[ch]
			for r in 5:
				for k in 3:
					if g[r * 3 + k] == "1":
						for yy in sc:
							for xx in sc:
								img.set_pixel(cx + k * sc + xx, y + r * sc + yy, c)
		cx += 4 * sc

func write_preview() -> void:
	var sc: int = 3
	var lw: int = 170
	var maxf_n: int = 0
	for p in previews:
		maxf_n = maxi(maxf_n, p[1].size())
	var img: Image = Image.create(lw + maxf_n * CW * sc + 8, previews.size() * (CH * sc + 6) + 6, false, Image.FORMAT_RGBA8)
	img.fill(Color.html("14231f"))
	var y: int = 6
	for p in previews:
		var label: String = p[0]
		var sp: int = label.find(" ")
		text(img, 8, y + 8, label.substr(0, sp), Color.html("ffd15c"), 3)
		text(img, 8, y + 34, label.substr(sp + 1), Color.WHITE, 3)
		var frames: Array = p[1]
		for i in frames.size():
			var ox: int = lw + i * CW * sc
			# panel, ground line (y=88) for pivot reference
			for yy in CH * sc:
				for xx in CW * sc:
					if xx % (CW * sc) == 0 or yy == 88 * sc:
						img.set_pixel(ox + xx, y + yy, Color.html("2d4337"))
			var fi: Image = frames[i]
			for yy in CH:
				for xx in CW:
					var c: Color = fi.get_pixel(xx, yy)
					if c.a > 0.5:
						for dy in sc:
							for dx in sc:
								img.set_pixel(ox + xx * sc + dx, y + yy * sc + dy, c)
		y += CH * sc + 6
	img.save_png(OUT_DIR + "_preview.png")

func _init() -> void:
	build("spitter", spitter_frames(), 4,
		{"idle": 6, "telegraph": 8, "spit": 12, "hurt": 10, "die": 10},
		{"idle": true, "telegraph": false, "spit": false, "hurt": false, "die": false}, [48, 88], 0)
	build("diver", diver_frames(), 4,
		{"hang": 10, "tell": 12, "drop": 12, "rest": 6, "die": 10},
		{"hang": true, "tell": false, "drop": true, "rest": false, "die": false}, [48, 0], 1)
	build("pup", pup_frames(), 4,
		{"walk": 10, "guard": 6, "hurt": 10, "die": 8},
		{"walk": true, "guard": true, "hurt": false, "die": false}, [48, 88], 2)
	write_preview()
	print("creatures: done")
	quit()
