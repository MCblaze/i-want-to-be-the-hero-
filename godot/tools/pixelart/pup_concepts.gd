extends SceneTree
# Deterministic pixel-art concept generator: four "fruit-shell critter" options for the Pup enemy.
# Run: Godot --headless --path godot --script res://tools/pixelart/pup_concepts.gd
# Palette-only, hard alpha, 1px outline 0a0f0d, light from upper left. Provenance: authored procedurally, no external source; rights UNKNOWN.
# Each sheet: 96x96 cells, frames: walk, guard. Feet end on row 91 (outline), 4 transparent rows below.

const CW := 96
const CH := 96
const GY := 91.0
const OL := "0a0f0d"
const OUT_DIR := "res://assets/pixelart/concepts2/"
const SRC := "authored procedurally by a Claude worker, no external source; rights UNKNOWN"

var fr: Image
var _cc := {}

# ramps: [shade, base, light, (highlight)]
const TAN := ["8a6a3e", "b08a50", "fff0a5"]
const TAN_D := ["5e4628", "8a6a3e", "b08a50"]
const GRN := ["1f4a2c", "3f8a40", "86bb52", "c9ef8a"]
const GRN_L := ["2f6b3a", "6fa044", "a6dc6c", "c9ef8a"]
const SKIN_W := ["b4c2ae", "ffe0ee", "ffffff"]
const PUR := ["4a2f63", "7a4f96", "c9a8e0", "ffffff"]
const ORG := ["8a5a1e", "c98a2e", "ffd15c", "fff0a5"]
const BRN := ["3e2a1a", "5e4628", "8a6a3e", "b08a50"]
const RED := ["b5457a", "ff5a6e", "ff9ec4"]
const DARK := ["14231f", "3a2f33", "4a5d52"]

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

# recolour opaque non-outline pixels inside a box where test(x,y) is true, via a hex->hex map
func recolor(x0: int, y0: int, x1: int, y1: int, map: Dictionary, ycut: Callable) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if x < 0 or y < 0 or x >= CW or y >= CH:
				continue
			var c: Color = fr.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var h: String = c.to_html(false)
			if map.has(h) and ycut.call(x, y):
				px(x, y, map[h])

func leaf(ax: float, ay: float, dir: float, ln: float, ramp: Array, wd: float = 3.2) -> void:
	ell(ax + cos(dir) * ln * 0.5, ay + sin(dir) * ln * 0.5, ln * 0.5 + 1.0, wd, ramp, dir)

# googly deadpan eye: white ball, heavy upper lid, tiny pupil looking slightly down-forward
func gg(x: float, y: float, r: float, lidc: String, lt: int = 2, pdx: int = 1, pdy: int = 0) -> void:
	ell(x, y, r, r, ["b4c2ae", "ffffff", "ffffff"], 0.0, true)
	var ix: int = int(round(x))
	var iy: int = int(round(y))
	rect(ix + pdx - 1, iy + pdy, 2, 2, OL)
	if lt > 0:
		var top: int = iy - int(r)
		for yy in range(top, iy + int(r) + 1):
			for xx in range(ix - int(r) - 1, ix + int(r) + 2):
				var dx: float = xx + 0.5 - x
				var dy: float = yy + 0.5 - y
				if dx * dx + dy * dy > r * r:
					continue
				if yy < top + lt:
					px(xx, yy, lidc)
				elif yy == top + lt:
					px(xx, yy, OL)

func leg(x: float, lift: float, dx: float, ramp: Array, paw: Array, rx: float = 3.8, h: float = 6.0) -> void:
	ell(x + dx, GY - 6.0 - lift, rx, h - 0.5, ramp, 0.0, true, GY - lift)
	ell(x + dx + 1.5, GY - 2.0 - lift, rx + 1.0, 2.6, paw, 0.0, true, GY - lift)

# ---------------------------------------------------------------- A: Turnip-Terrier
func turnip_cap(cx: float, cy: float, rx: float, ry: float, cutoff: float) -> void:
	var m := {"b4c2ae": "4a2f63", "ffe0ee": "7a4f96", "ffffff": "c9a8e0"}
	var f := func(x: int, y: int) -> bool:
		return y < cutoff + int(round(sin(x * 0.55) * 1.5))
	recolor(int(cx - rx - 1), int(cy - ry - 1), int(cx + rx + 1), int(cy + ry + 1), m, f)

func draw_a(guard: bool) -> void:
	if not guard:
		# far legs, tail, body, head, near legs
		leg(33, 3.0, -2, TAN_D, TAN_D)
		leg(51, 0.0, 1, TAN_D, TAN_D)
		# leafy tail, wagging up-left
		leaf(22, 62, -2.7, 12, GRN, 2.6)
		leaf(22, 62, -3.3, 11, GRN_L, 2.4)
		ell(38, 65, 21, 17, SKIN_W, 0.0, true, 82)
		turnip_cap(38, 65, 21, 17, 59)
		# crown leaves
		leaf(36, 50, -2.0, 15, GRN, 3.0)
		leaf(39, 49, -1.45, 17, GRN_L, 3.2)
		leaf(42, 50, -0.95, 13, GRN, 3.0)
		# turnip root whisker + blush
		px(38, 83, OL); px(38, 84, OL); px(39, 85, OL)
		rect(24, 70, 3, 2, "ff9ec4")
		# head
		ell(64, 62, 11, 10, TAN)
		ell(59, 53, 4.5, 6.5, TAN_D, -0.35)
		ell(74, 66, 6, 4.5, ["b08a50", "fff0a5", "ffffff"])
		rect(77, 63, 3, 2, "3a2f33"); px(77, 63, "4a5d52")
		px(75, 69, "3a2f33"); px(76, 69, "3a2f33"); px(77, 68, "3a2f33")
		gg(62, 58, 4.2, "b08a50", 2, 1, 1)
		gg(71, 58, 3.8, "b08a50", 2, 1, 1)
		leg(25, 0.0, 0, TAN, TAN)
		leg(44, 3.0, 2, TAN, TAN)
	else:
		# shell closed: big turnip, leaves bunched, only slit eyes + nose nub
		leg(20, 0.0, 0, TAN_D, TAN_D, 3.2, 3.0)
		leg(70, 0.0, 0, TAN_D, TAN_D, 3.2, 3.0)
		leaf(26, 60, -2.5, 13, GRN, 3.0)
		ell(48, 67, 29, 23, SKIN_W, 0.0, true, 90)
		turnip_cap(48, 67, 29, 23, 58)
		leaf(40, 46, -2.2, 17, GRN, 3.4)
		leaf(45, 45, -1.8, 20, GRN_L, 3.6)
		leaf(50, 45, -1.35, 19, GRN, 3.4)
		leaf(55, 46, -0.95, 15, GRN_L, 3.0)
		# face slit
		ell(66, 73, 10, 5.5, ["14231f", "3a2f33", "3a2f33"], 0.0, true)
		gg(62, 72, 3.2, "3a2f33", 2, 1, 0)
		gg(70, 72, 3.2, "3a2f33", 2, 1, 0)
		ell(76, 79, 3, 2, TAN)
		px(77, 78, "3a2f33")
		# shell shine and root
		px(30, 54, "ffffff"); px(31, 54, "ffffff"); px(29, 55, "ffffff")
		px(48, 91, OL)

# ---------------------------------------------------------------- B: Pumpkin-Pug
func pumpkin(cx: float, cy: float, rx: float, ry: float, ymax: float = 999.0) -> void:
	ell(cx, cy, rx, ry, ORG, 0.0, true, ymax)
	# ribs: curved darker grooves with a light edge
	for k in [-0.62, -0.22, 0.2, 0.6]:
		for y in range(int(cy - ry) + 2, int(cy + ry) - 1):
			if y + 0.5 > ymax:
				continue
			var t: float = (y + 0.5 - cy) / ry
			var wdt: float = sqrt(maxf(0.0, 1.0 - t * t))
			var x: int = int(round(cx + k * rx * wdt))
			px(x, y, "8a5a1e")
			px(x - 1, y, "ffd15c" if y < cy + 4 else "c98a2e")

func draw_b(guard: bool) -> void:
	if not guard:
		leg(31, 3.0, -2, TAN_D, DARK, 3.6, 5.5)
		leg(52, 0.0, 1, TAN_D, DARK, 3.6, 5.5)
		pumpkin(38, 65, 23, 17, 83)
		# stem + curl
		rect(36, 43, 5, 6, "5e4628"); rect(36, 43, 2, 6, "8a6a3e")
		rect(35, 42, 7, 1, OL)
		leaf(41, 44, -0.5, 8, GRN_L, 2.0)
		# curly pug tail on the back
		ell(17, 60, 4, 4, TAN)
		px(17, 60, OL); px(18, 60, OL)
		# head: squashed, wide
		ell(65, 62, 13, 10.5, TAN)
		ell(55, 54, 4, 5, ["14231f", "3a2f33", "4a5d52"], -0.5)
		ell(73, 67, 7.5, 5.5, ["14231f", "3a2f33", "4a5d52"])
		ell(79, 64, 2.6, 2.0, ["0a0f0d", "14231f", "6b7d6e"], 0.0, false)
		# forehead wrinkles
		px(64, 52, "8a6a3e"); px(65, 52, "8a6a3e"); px(66, 52, "8a6a3e")
		px(63, 50, "8a6a3e"); px(64, 50, "8a6a3e")
		gg(63, 58, 4.8, "b08a50", 2, 1, 1)
		gg(73, 58, 4.4, "b08a50", 2, 1, 1)
		leg(26, 0.0, 0, TAN, DARK, 3.8, 5.5)
		leg(45, 3.0, 2, TAN, DARK, 3.8, 5.5)
	else:
		leg(18, 0.0, 0, TAN_D, DARK, 3.0, 3.0)
		leg(74, 0.0, 0, TAN_D, DARK, 3.0, 3.0)
		pumpkin(46, 66, 31, 22, 91)
		rect(44, 40, 6, 7, "5e4628"); rect(44, 40, 2, 7, "8a6a3e")
		rect(43, 39, 8, 1, OL)
		leaf(50, 41, -0.4, 9, GRN_L, 2.2)
		# shut seam: a clamped slit with a pug nose and squeezed eyes
		line(54, 69, 80, 69, OL, 2)
		ell(70, 70, 8, 3.2, ["14231f", "3a2f33", "3a2f33"], 0.0, false)
		gg(63, 66, 3.6, "b08a50", 4, 1, 1)
		gg(74, 66, 3.6, "b08a50", 4, 1, 1)
		ell(80, 72, 3.2, 2.4, ["0a0f0d", "14231f", "6b7d6e"])
		ell(14, 62, 3, 3, TAN)
		px(14, 62, OL)

# ---------------------------------------------------------------- C: Corn-Corgi
func cob(x0: int, y0: int, w: int, h: int) -> void:
	# kernel grid: 3x3 kernels separated by 1px gaps
	rect(x0 - 1, y0 - 1, w + 2, h + 2, OL)
	rect(x0, y0, w, h, "c98a2e")
	var j: int = 0
	var yy: int = y0
	while yy + 2 <= y0 + h:
		var xx: int = x0 + (2 if j % 2 == 1 else 0)
		while xx + 3 <= x0 + w:
			rect(xx, yy, 3, 3, "ffd15c")
			px(xx, yy, "fff0a5")
			px(xx + 2, yy + 2, "c98a2e")
			xx += 4
		yy += 4
		j += 1

func draw_c(guard: bool) -> void:
	if not guard:
		leg(25, 3.0, -2, ["8a5a1e", "c98a2e", "ffd15c"], ORG, 3.4, 5.0)
		leg(55, 0.0, 1, ["8a5a1e", "c98a2e", "ffd15c"], ORG, 3.4, 5.0)
		# fluffy tail nub
		ell(14, 66, 4, 3.5, ["ffd15c", "fff0a5", "ffffff"])
		# long corgi body
		ell(38, 68, 25, 12.5, ["8a5a1e", "c98a2e", "ffd15c", "fff0a5"], 0.0, true, 82)
		recolor(12, 68, 64, 82, {"8a5a1e": "b4c2ae", "c98a2e": "ffe0ee", "ffd15c": "ffffff", "fff0a5": "ffffff"}, func(x: int, y: int) -> bool: return y > 74)
		# kernel cob saddle on the back
		cob(25, 54, 28, 8)
		# husk coat: flaps draped at both ends of the cob
		leaf(24, 58, 2.6, 14, GRN_L, 3.2)
		leaf(55, 58, 0.55, 14, GRN, 3.2)
		leaf(24, 56, -2.7, 10, GRN, 2.4)
		leaf(53, 54, -0.5, 10, GRN_L, 2.4)
		# head
		ell(65, 60, 10.5, 9.0, ["8a5a1e", "c98a2e", "ffd15c", "fff0a5"])
		ell(73, 65, 6.5, 4.5, ["b4c2ae", "ffe0ee", "ffffff"])
		rect(77, 62, 3, 2, "3a2f33"); px(77, 62, "4a5d52")
		# big upright ears
		ell(57, 47, 4, 8, ["8a5a1e", "c98a2e", "ffd15c"], -0.15)
		ell(66, 46, 3.6, 7.5, ["8a5a1e", "c98a2e", "ffd15c"], 0.2)
		px(57, 47, "ff9ec4"); px(57, 48, "ff9ec4"); px(66, 46, "ff9ec4"); px(66, 47, "ff9ec4")
		gg(63, 57, 4.0, "c98a2e", 2, 1, 1)
		gg(71, 57, 3.6, "c98a2e", 2, 1, 1)
		leg(34, 0.0, 0, ["ffe0ee", "ffffff", "ffffff"], ["b4c2ae", "ffe0ee", "ffffff"], 3.4, 5.0)
		leg(46, 3.0, 2, ["ffe0ee", "ffffff", "ffffff"], ["b4c2ae", "ffe0ee", "ffffff"], 3.4, 5.0)
	else:
		leg(26, 0.0, 0, ["8a5a1e", "c98a2e", "ffd15c"], ORG, 3.0, 3.0)
		leg(64, 0.0, 0, ["8a5a1e", "c98a2e", "ffd15c"], ORG, 3.0, 3.0)
		# husk flaps lifted into a fan, cob dome in the middle, corgi face peeks out low in front
		var OR: Array = ["8a5a1e", "c98a2e", "ffd15c"]
		leaf(24, 84, -2.45, 30, GRN, 5.0)
		leaf(32, 84, -2.0, 34, GRN_L, 5.2)
		ell(44, 74, 18, 13, OR, 0.0, true, 86)
		cob(32, 62, 24, 13)
		leaf(44, 85, -1.55, 32, GRN, 5.0)
		leaf(54, 85, -1.15, 30, GRN_L, 5.0)
		leaf(64, 86, -0.8, 24, GRN, 4.6)
		# face in front of the flaps
		ell(66, 74, 5, 4, OR, 0.0, true)
		ell(70, 77, 10, 8, OR)
		ell(76, 81, 5.5, 4, ["b4c2ae", "ffe0ee", "ffffff"])
		rect(79, 78, 3, 2, "3a2f33")
		ell(64, 66, 3.4, 6.5, OR, -0.1)
		ell(74, 66, 3.2, 6.0, OR, 0.15)
		px(64, 66, "ff9ec4"); px(64, 67, "ff9ec4"); px(74, 66, "ff9ec4")
		gg(66, 76, 3.6, "c98a2e", 3, 1, 1)
		gg(73, 76, 3.2, "c98a2e", 3, 1, 1)

# ---------------------------------------------------------------- D: Coconut-Crab-Pup
func fibres(cx: float, cy: float, rx: float, ry: float, n: int) -> void:
	for i in n:
		var a: float = float(i) * 2.399
		var r: float = sqrt(float(i + 1) / n) * 0.9
		var x: int = int(cx + cos(a) * rx * r)
		var y: int = int(cy + sin(a) * ry * r * 0.9)
		if fr.get_pixel(x, y).a > 0.5 and fr.get_pixel(x, y).to_html(false) != OL:
			px(x, y, "3e2a1a")
			px(x + 1, y + 1, "3e2a1a")

func draw_d(guard: bool) -> void:
	var crab: Array = ["b5457a", "ff5a6e", "ff9ec4"]
	if not guard:
		# crab-dog legs: short bent stubs, mid-stride
		line(26, 80, 20, 91, "ff5a6e", 3, true)
		line(54, 80, 60, 91, "ff5a6e", 3, true)
		ell(19, 89, 4.5, 2.4, crab, 0.0, true, 91)
		ell(61, 89, 4.5, 2.4, crab, 0.0, true, 91)
		line(34, 80, 36, 91, "b5457a", 3, true)
		line(46, 80, 42, 91, "b5457a", 3, true)
		ell(37, 89, 4.5, 2.4, ["4a2f63", "b5457a", "ff5a6e"], 0.0, true, 91)
		ell(41, 89, 4.5, 2.4, ["4a2f63", "b5457a", "ff5a6e"], 0.0, true, 91)
		# coconut shell
		ell(38, 60, 25, 21, BRN, 0.0, true, 82)
		fibres(38, 60, 25, 21, 34)
		# sprout on top
		leaf(36, 40, -2.3, 12, GRN_L, 2.6)
		leaf(38, 40, -1.4, 15, GRN, 2.8)
		leaf(40, 40, -0.6, 12, GRN_L, 2.6)
		# chip showing white flesh
		ell(24, 50, 3.5, 2.6, ["b4c2ae", "ffe0ee", "ffffff"], 0.3)
		# dog head peeking from under the shell, eye stalks
		line(63, 70, 63, 58, "b08a50", 2, true)
		line(71, 70, 72, 60, "b08a50", 2, true)
		ell(68, 73, 10, 8, TAN)
		ell(59, 77, 3.5, 6, TAN_D, 0.4)
		ell(77, 76, 5, 3.6, ["b08a50", "fff0a5", "ffffff"])
		rect(80, 73, 3, 2, "3a2f33")
		gg(63, 56, 4.0, "b08a50", 2, 1, 1)
		gg(72, 58, 3.6, "b08a50", 2, 1, 1)
		# stubby claw
		line(78, 82, 84, 80, "ff5a6e", 2, true)
		ell(86, 79, 3.4, 2.6, crab)
		px(87, 78, OL)
	else:
		# legs pulled in: just toes at the rim; shell down on the ground
		ell(48, 68, 31, 23, BRN, 0.0, true, 91)
		fibres(48, 68, 31, 23, 44)
		leaf(46, 47, -2.3, 12, GRN_L, 2.6)
		leaf(48, 47, -1.5, 15, GRN, 2.8)
		leaf(50, 47, -0.7, 12, GRN_L, 2.6)
		ell(30, 52, 3.5, 2.6, ["b4c2ae", "ffe0ee", "ffffff"], 0.3)
		# toes and claw tips poking from under the rim
		for tx in [22, 34, 58, 70]:
			ell(tx, 88, 3.2, 2.2, crab, 0.0, true, 91)
		# eyes peeking out of a dark gap in the front
		ell(70, 83, 9, 3.2, ["14231f", "3a2f33", "3a2f33"], 0.0, false)
		gg(66, 78, 3.2, "3e2a1a", 3, 1, 1)
		gg(74, 79, 3.0, "3e2a1a", 3, 1, 1)
		px(46, 91, OL)

# ---------------------------------------------------------------- sheet writer
func build(name: String, fn: Callable) -> Array:
	var sheet: Image = Image.create(CW * 2, CH, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	var imgs: Array = []
	for i in 2:
		fr = Image.create(CW, CH, false, Image.FORMAT_RGBA8)
		fr.fill(Color(0, 0, 0, 0))
		fn.call(i == 1)
		finish()
		sheet.blit_rect(fr, Rect2i(0, 0, CW, CH), Vector2i(i * CW, 0))
		imgs.append(fr)
	sheet.save_png(OUT_DIR + name + ".png")
	var meta: Dictionary = {"cell": [CW, CH], "columns": 2, "rows": 1, "frames": [{"clip": "walk", "name": "walk"}, {"clip": "guard", "name": "guard"}], "fps": {"walk": 0, "guard": 0}, "loop": {"walk": false, "guard": false}, "pivot": [48, 91], "source": SRC}
	var fa: FileAccess = FileAccess.open(OUT_DIR + name + ".json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "  "))
	fa.close()
	return imgs

func write_preview(all: Array) -> void:
	var sc: int = 3
	var img: Image = Image.create(2 * CW * sc * 2 + 24, 2 * (CH * sc) + 18, false, Image.FORMAT_RGBA8)
	img.fill(Color.html("14231f"))
	for n in all.size():
		var gx: int = (n % 2) * (2 * CW * sc + 12) + 6
		var gy: int = (n / 2) * (CH * sc + 6) + 6
		for f in 2:
			var ox: int = gx + f * CW * sc
			for yy in CH * sc:
				for xx in CW * sc:
					if xx == 0 or yy == 91 * sc:
						img.set_pixel(ox + xx, gy + yy, Color.html("2d4337"))
			var fi: Image = all[n][f]
			for yy in CH:
				for xx in CW:
					var c: Color = fi.get_pixel(xx, yy)
					if c.a > 0.5:
						for dy in sc:
							for dx in sc:
								img.set_pixel(ox + xx * sc + dx, gy + yy * sc + dy, c)
	img.save_png(OUT_DIR + "_preview.png")

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var all: Array = []
	all.append(build("pup_a_turnip_terrier", draw_a))
	all.append(build("pup_b_pumpkin_pug", draw_b))
	all.append(build("pup_c_corn_corgi", draw_c))
	all.append(build("pup_d_coconut_crab", draw_d))
	write_preview(all)
	print("pup_concepts: done")
	quit()
