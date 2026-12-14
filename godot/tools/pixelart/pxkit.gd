extends RefCounted
# Shared helpers for the round-2 pixel generators (dream_orb, heartbloom, keeper).
# Frames are painted into Dictionary layers (Vector2i -> Color), then stamped into the sheet.
# Only palette colours are used by callers; alpha is always 0 or 255. Deterministic: no randomness.

const OUTLINE := "0a0f0d"
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const PROVENANCE := "authored procedurally by a Claude worker, no external source; rights UNKNOWN"

var S: Image
var CW := 0
var CH := 0
var COLS := 1
var ROWS := 1
var _cc := {}

func setup(cw: int, ch: int, cols: int, rows: int) -> void:
	CW = cw
	CH = ch
	COLS = cols
	ROWS = rows
	S = Image.create_empty(cw * cols, ch * rows, false, Image.FORMAT_RGBA8)
	S.fill(Color(0, 0, 0, 0))

func c(h: String) -> Color:
	if not _cc.has(h):
		_cc[h] = Color8(h.substr(0, 2).hex_to_int(), h.substr(2, 2).hex_to_int(), h.substr(4, 2).hex_to_int(), 255)
	return _cc[h]

func bayer(x: int, y: int) -> float:
	return (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0

func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < CW and p.y < CH

func put(L: Dictionary, x: int, y: int, h: String) -> void:
	L[Vector2i(x, y)] = c(h)

func erase(L: Dictionary, x: int, y: int) -> void:
	L.erase(Vector2i(x, y))

func rect(L: Dictionary, x: int, y: int, w: int, h: int, col: String) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			put(L, xx, yy, col)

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

# line 2 px wide (spreads along the minor axis)
func line2(L: Dictionary, x0: int, y0: int, x1: int, y1: int, h: String) -> void:
	var horiz := absi(x1 - x0) >= absi(y1 - y0)
	line(L, x0, y0, x1, y1, h)
	if horiz:
		line(L, x0, y0 + 1, x1, y1 + 1, h)
	else:
		line(L, x0 + 1, y0, x1 + 1, y1, h)

func pick(v: float, cols: Array, thr: Array) -> String:
	var r: String = cols[0]
	for i in range(thr.size()):
		if v >= thr[i]:
			r = cols[i + 1]
	return r

# Shaded ellipse: light from upper left. `bias` shifts brightness. Returns the covered set.
func ell(L: Dictionary, cx: float, cy: float, rx: float, ry: float, cols: Array, thr: Array, bias: float = 0.0) -> void:
	for y in range(int(floor(cy - ry)) - 1, int(ceil(cy + ry)) + 2):
		for x in range(int(floor(cx - rx)) - 1, int(ceil(cx + rx)) + 2):
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			var d := nx * nx + ny * ny
			if d <= 1.0:
				var v := 0.58 - 0.34 * nx - 0.34 * ny - 0.20 * d + bias
				put(L, x, y, pick(v, cols, thr))

# ellipse mask only (no shading), returns pixel list
func ell_pixels(cx: float, cy: float, rx: float, ry: float) -> Array:
	var out: Array = []
	for y in range(int(floor(cy - ry)) - 1, int(ceil(cy + ry)) + 2):
		for x in range(int(floor(cx - rx)) - 1, int(ceil(cx + rx)) + 2):
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			if nx * nx + ny * ny <= 1.0:
				out.append(Vector2i(x, y))
	return out

func in_heart(nx: float, v: float) -> bool:
	var a := nx * nx + v * v - 1.0
	return a * a * a - nx * nx * v * v * v <= 0.0

# heart centred at cx,cy, s px per unit (width ~2.3 s). Shaded from upper left; highlight dot optional.
func heart(L: Dictionary, cx: float, cy: float, s: float, cols: Array, thr: Array, hl: String = "") -> void:
	var R := int(s * 1.5) + 2
	for y in range(int(cy) - R, int(cy) + R):
		for x in range(int(cx) - R, int(cx) + R):
			var nx := (x + 0.5 - cx) / s
			var v := -(y + 0.5 - cy) / s + 0.12
			if in_heart(nx, v):
				var l := 0.46 - 0.26 * nx + 0.30 * v
				# lobe roundness: darken toward the lower-right
				l -= 0.10 * maxf(0.0, nx * 0.7 - v * 0.7)
				var col := pick(l, cols, thr)
				if hl != "":
					var hx := nx + 0.55
					var hy := v - 0.46
					if hx * hx + hy * hy < 0.045:
						col = hl
				put(L, x, y, col)

# Bevel-shaded heart: light rim on the upper left, shade on the lower right, round body, no diagonal bands.
# cols = [shade, body_dark, body, light]; hl = optional highlight colour for a 2x2 gleam on the left lobe.
func heart_bevel(L: Dictionary, cx: float, cy: float, s: float, cols: Array, hl: String = "") -> Dictionary:
	var m := {}
	var R := int(s * 1.5) + 2
	for y in range(int(cy) - R, int(cy) + R):
		for x in range(int(cx) - R, int(cx) + R):
			if in_heart((x + 0.5 - cx) / s, -(y + 0.5 - cy) / s + 0.12):
				m[Vector2i(x, y)] = true
	var depth := maxi(2, int(s * 0.38))
	for p in m.keys():
		var kv: Vector2i = p
		var col: String = cols[2]
		var dl := 0
		var ds := 0
		for k in range(1, depth + 1):
			if dl == 0 and not m.has(kv + Vector2i(-k, -k)):
				dl = k
			if ds == 0 and not m.has(kv + Vector2i(k, k)):
				ds = k
		if ds == 1 or (ds == 0 and false):
			col = cols[0]
		elif ds > 1:
			col = cols[1]
		if dl > 0 and dl <= 1 and ds == 0:
			col = cols[3]
		L[kv] = c(col)
	if hl != "":
		var gx := int(cx - s * 0.62)
		var gy := int(cy - s * 0.52)
		for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			if m.has(Vector2i(gx, gy) + q):
				L[Vector2i(gx, gy) + q] = c(hl)
	return m

# Teardrop leaf/petal from `base` in direction `ang` (degrees, 0 = up, + = right), length len, half-width hw.
func leaf(L: Dictionary, base: Vector2, ang: float, len: float, hw: float, cols: Array, thr: Array, bias: float = 0.0, taper: float = 0.8) -> Dictionary:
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
			var pos := Vector2i(x, y)
			covered[pos] = true
			L[pos] = c(pick(v, cols, thr))
	return covered

# Googly eye, top-left (x, y), size 4 or 5 (corners cut). look = pupil offset (-1..1, -1..1). lid = rows covered from the top
# (deadpan half-lid); lid >= size is a blink (a flat dark line).
func eye(L: Dictionary, x: int, y: int, size: int, lookx: int, looky: int, lid: int, lidcol: String) -> void:
	for yy in range(size):
		for xx in range(size):
			var corner := (xx == 0 or xx == size - 1) and (yy == 0 or yy == size - 1)
			if not corner:
				put(L, x + xx, y + yy, "ffffff")
	var px := x + (size - 2) / 2 + lookx
	var py := y + (size - 2) / 2 + looky
	rect(L, px, py, 2, 2, OUTLINE)
	if lid >= size:
		for yy in range(size):
			for xx in range(size):
				put(L, x + xx, y + yy, lidcol)
		for xx in range(size):
			put(L, x + xx, y + size - 2, OUTLINE)
	else:
		for yy in range(lid):
			for xx in range(size):
				if L.has(Vector2i(x + xx, y + yy)) and not (L[Vector2i(x + xx, y + yy)] == c(lidcol)):
					put(L, x + xx, y + yy, lidcol)
		if lid > 0:
			for xx in range(1, size - 1):
				put(L, x + xx, y + lid, OUTLINE)

func sparkle(L: Dictionary, x: int, y: int, n: int, col: String, core: String) -> void:
	for k in range(1, n + 1):
		put(L, x + k, y, col)
		put(L, x - k, y, col)
		put(L, x, y + k, col)
		put(L, x, y - k, col)
	put(L, x, y, core)

func dot2(L: Dictionary, x: int, y: int, col: String) -> void:
	rect(L, x, y, 2, 2, col)

# Stamp a layer into frame i (row-major). With outline: 4-neighbour 1 px outline on empty pixels.
func stamp(L: Dictionary, i: int, outline: bool = true, ocol: String = OUTLINE) -> void:
	var o := Vector2i((i % COLS) * CW, (i / COLS) * CH)
	if outline:
		for k in L.keys():
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = k + d
				if not L.has(n) and inside(n):
					S.set_pixelv(o + n, c(ocol))
	for k in L.keys():
		if inside(k):
			S.set_pixelv(o + k, L[k])

# Remove blocks of frame i by an ordered dissolve (amount 0..1 removed).
func dissolve(i: int, amount: float, chunk: int = 1) -> void:
	var ox := (i % COLS) * CW
	var oy := (i / COLS) * CH
	for y in range(CH):
		for x in range(CW):
			if bayer(x / chunk, y / chunk) < amount:
				S.set_pixel(ox + x, oy + y, Color(0, 0, 0, 0))

# clips: Array of [name, count, fps, loop]; frame names are name_0.. in order.
func save_sheet(path_noext: String, clips: Array, pivot: Array) -> void:
	var dir := path_noext.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var fl: Array = []
	var cm := {}
	var idx := 0
	for cl in clips:
		var nm: String = cl[0]
		var cnt: int = cl[1]
		cm[nm] = {"fps": cl[2], "loop": cl[3], "first": idx, "count": cnt}
		for k in range(cnt):
			fl.append({"clip": nm, "name": "%s_%d" % [nm, k]})
		idx += cnt
	var meta := {
		"cell": [CW, CH], "columns": COLS, "rows": ROWS, "frames": fl,
		"fps": clips[0][2], "loop": true, "clips": cm, "pivot": pivot,
		"provenance": PROVENANCE,
	}
	S.save_png(ProjectSettings.globalize_path(path_noext + ".png"))
	var fa := FileAccess.open(ProjectSettings.globalize_path(path_noext + ".json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "\t") + "\n")
	fa.close()
	print("wrote ", path_noext, " ", S.get_width(), "x", S.get_height(), " frames ", fl.size())

# Preview: sheets placed in rows, each cell scaled 3x nearest, on a dark background with a 2 px gap.
func preview(path: String, imgs: Array, cws: Array, chs: Array, colss: Array, counts: Array, scale: int = 3, bg: String = "203329") -> void:
	var gap := 4
	var rows_h: Array = []
	var total_w := 0
	var total_h := gap
	for k in range(imgs.size()):
		var nrows: int = int(ceil(float(counts[k]) / float(colss[k])))
		var w: int = (colss[k] * (cws[k] * scale + gap)) + gap
		total_w = maxi(total_w, w)
		total_h += nrows * (chs[k] * scale + gap) + gap
	var P := Image.create_empty(total_w, total_h, false, Image.FORMAT_RGBA8)
	P.fill(c(bg))
	var y0 := gap
	for k in range(imgs.size()):
		var src: Image = imgs[k]
		var cw: int = cws[k]
		var chh: int = chs[k]
		for f in range(counts[k]):
			var col: int = f % colss[k]
			var row: int = f / colss[k]
			var cell := Image.create_empty(cw, chh, false, Image.FORMAT_RGBA8)
			cell.blit_rect(src, Rect2i(col * cw, row * chh, cw, chh), Vector2i.ZERO)
			cell.resize(cw * scale, chh * scale, Image.INTERPOLATE_NEAREST)
			var dx := gap + col * (cw * scale + gap)
			var dy := y0 + row * (chh * scale + gap)
			# slightly lighter backing so cells read as tiles
			P.fill_rect(Rect2i(dx, dy, cw * scale, chh * scale), c("2d4337"))
			P.blend_rect(cell, Rect2i(0, 0, cw * scale, chh * scale), Vector2i(dx, dy))
		y0 += int(ceil(float(counts[k]) / float(colss[k]))) * (chh * scale + gap) + gap
	P.save_png(ProjectSettings.globalize_path(path))
	print("preview ", path, " ", P.get_width(), "x", P.get_height())
