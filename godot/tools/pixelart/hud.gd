extends SceneTree
# Deterministic procedural HUD sheet generator (palette only, hard alpha).
# Run: Godot --headless --path godot --script res://tools/pixelart/hud.gd

const OUT := "res://assets/pixelart/hud/"
const OL := 0x0a0f0d
const T0 := 0x0b1512
const T1 := 0x14231f
const T2 := 0x203329
const T3 := 0x2d4337
const GOLD_HI := 0xffd15c
const GOLD := 0xc98a2e
const GOLD_DK := 0x8a5a1e
const GOLD_SP := 0xfff0a5
const G_HI := 0x3f8a40
const G_MID := 0x2f6b3a
const G_DK := 0x1f4a2c
const LEAF := 0x6fa044
const LEAF_HI := 0xa6dc6c

func col(h: int) -> Color:
	return Color8((h >> 16) & 255, (h >> 8) & 255, h & 255)

func newimg(w: int, h: int) -> Image:
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	return im

func put(im: Image, x: int, y: int, h: int) -> void:
	if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
		im.set_pixel(x, y, col(h))

func clear(im: Image, x: int, y: int) -> void:
	if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
		im.set_pixel(x, y, Color(0, 0, 0, 0))

func opaque(im: Image, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= im.get_width() or y >= im.get_height():
		return false
	return im.get_pixel(x, y).a > 0.5

# ---- panel (nine-patch body) -------------------------------------------------
func panel(im: Image, ox: int, oy: int, w: int, h: int, ornaments: bool) -> void:
	for y in range(h):
		for x in range(w):
			var dl := x
			var dr := w - 1 - x
			var dt := y
			var db := h - 1 - y
			var dx: int = mini(dl, dr)
			var dy: int = mini(dt, db)
			if dx + dy < 2:
				continue
			var d: int = mini(dx, dy)
			var lit: bool
			if dx < dy:
				lit = dl < dr
			elif dy < dx:
				lit = dt < db
			else:
				lit = (dl < dr) or (dt < db)
			var c: int
			if dx + dy == 2 and d >= 1 and mini(dx, dy) <= 1:
				c = OL
			elif d == 0:
				c = OL
			elif d == 1:
				c = GOLD_HI if lit else GOLD
			elif d == 2:
				c = GOLD if lit else GOLD_DK
			elif d == 3:
				c = G_HI if lit else G_MID
			elif d == 4:
				c = G_DK
			elif d == 5:
				c = OL
			else:
				c = T0
			put(im, ox + x, oy + y, c)
	if ornaments:
		corner_ornament(im, ox, oy, w, h, 1, 1)
		corner_ornament(im, ox, oy, w, h, -1, 1)
		corner_ornament(im, ox, oy, w, h, 1, -1)
		corner_ornament(im, ox, oy, w, h, -1, -1)

func corner_ornament(im: Image, ox: int, oy: int, w: int, h: int, sx: int, sy: int) -> void:
	# local coords (u,v) measured from the corner, mapped to the sheet
	var fill := {}
	var cell := {}
	for v in range(12):
		for u in range(12):
			var dx := u - 4
			var dy := v - 4
			var m: int = absi(dx) + absi(dy)
			if m <= 2:
				var s: int = dx * sx + dy * sy
				var c: int = GOLD
				if s < -1:
					c = GOLD_SP
				elif s < 1:
					c = GOLD_HI
				elif s > 1:
					c = GOLD_DK
				if dx == 0 and dy == 0:
					c = GOLD_HI
				cell[Vector2i(u, v)] = c
			elif m == 3:
				cell[Vector2i(u, v)] = OL
	# leaf running diagonally into the corner of the panel
	var leaf_px := [Vector2i(6, 6), Vector2i(7, 7), Vector2i(8, 8), Vector2i(9, 9), Vector2i(7, 6), Vector2i(6, 7), Vector2i(8, 7), Vector2i(7, 8), Vector2i(9, 8), Vector2i(8, 9)]
	for p in leaf_px:
		var c2: int = LEAF
		if p.x + p.y <= 14:
			c2 = LEAF_HI if (sx + sy) >= 0 or true else LEAF
		fill[p] = LEAF if (p.x + p.y) > 15 else LEAF_HI
	# vein on the diagonal
	for i in range(6, 10):
		fill[Vector2i(i, i)] = G_HI
	for p in fill.keys():
		cell[p] = fill[p]
	# outline around the leaf
	for p in fill.keys():
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + n
			if not cell.has(q):
				cell[q] = OL
	for p in cell.keys():
		var px: int = p.x if sx > 0 else w - 1 - p.x
		var py: int = p.y if sy > 0 else h - 1 - p.y
		put(im, ox + px, oy + py, cell[p])

# ---- heart ------------------------------------------------------------------
func heart_mask(px: int, py: int) -> bool:
	var x := (px + 0.5 - 12.0) / 7.0
	var y := (12.0 - (py + 0.5)) / 7.0 + 0.15
	var a := x * x + y * y - 1.0
	return a * a * a - x * x * y * y * y <= 0.0

func heart_grid(full: bool) -> Array:
	var m := {}
	for y in range(24):
		for x in range(24):
			if heart_mask(x, y):
				m[Vector2i(x, y)] = true
	var g := {}
	for p in m.keys():
		var edge := false
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not m.has(p + n):
				edge = true
		var c: int
		if edge:
			c = OL
		else:
			var rim_dr: bool = (not m.has(p + Vector2i(1, 0))) or (not m.has(p + Vector2i(0, 1)))
			var rim_dr2: bool = (not m.has(p + Vector2i(1, 1)))
			var rim_ul: bool = (not m.has(p + Vector2i(-1, 0))) or (not m.has(p + Vector2i(0, -1))) or (not m.has(p + Vector2i(-1, -1)))
			# next to edge pixels (edge pixels are those lacking a neighbour)
			var near_dr := false
			var near_ul := false
			for n in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var q: Vector2i = p + n
				if m.has(q):
					for k in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if not m.has(q + k):
							near_dr = true
			for n in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
				var q2: Vector2i = p + n
				if m.has(q2):
					for k in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if not m.has(q2 + k):
							near_ul = true
			if full:
				c = 0xff5a6e
				if near_dr:
					c = 0xb5457a
				elif near_ul:
					c = 0xff9ec4
			else:
				c = T2
				if near_dr:
					c = T1
				elif near_ul:
					c = T3
		g[p] = c
	if full:
		for p in [Vector2i(7, 8), Vector2i(8, 8), Vector2i(7, 9)]:
			if g.has(p):
				g[p] = 0xffe0ee
	return [g]

func draw_grid(im: Image, g: Dictionary, ox: int, oy: int) -> void:
	for p in g.keys():
		put(im, p.x + ox, p.y + oy, g[p])

func crack_x(y: int) -> int:
	var zz := [0, 1, 1, 0, -1, -1, 0, 1]
	return 12 + zz[(y + 8) % 8]

func heart_break(step: int) -> Image:
	var im := newimg(24, 24)
	var g: Dictionary = heart_grid(true)[0]
	if step == 1:
		draw_grid(im, g, 0, 0)
		for y in range(4, 14):
			var cx := crack_x(y)
			if g.has(Vector2i(cx, y)):
				put(im, cx, y, OL)
			if y % 3 == 0 and g.has(Vector2i(cx + 1, y)) and y > 6:
				put(im, cx + 1, y, OL)
		return im
	var sh: int = 2 if step == 2 else 4
	var dn: int = 1 if step == 2 else 3
	for p in g.keys():
		var c: int = g[p]
		if step == 3:
			if c == 0xff5a6e: c = 0xb5457a
			elif c == 0xff9ec4: c = 0xff5a6e
			elif c == 0xffe0ee: c = 0xff9ec4
		var cx2 := crack_x(p.y)
		if p.x < cx2:
			if p.x == cx2 - 1:
				c = OL
			put(im, p.x - sh, p.y + dn, c)
		else:
			if p.x == cx2:
				c = OL
			put(im, p.x + sh, p.y + dn, c)
	return im

# ---- dash ring ---------------------------------------------------------------
func dash_ring(k: int) -> Image:
	var im := newimg(48, 48)
	var frac := float(k) / 11.0
	for y in range(48):
		for x in range(48):
			var dx := x + 0.5 - 24.0
			var dy := y + 0.5 - 24.0
			var d := sqrt(dx * dx + dy * dy)
			if d < 16.5 or d > 22.5:
				continue
			var c: int
			if d < 17.5 or d > 21.5:
				c = OL
			else:
				var a := atan2(dx, -dy)
				if a < 0:
					a += TAU
				var filled: bool = (a / TAU) < frac - 0.0001 or k == 11
				var t := (dx + dy) / (d * 1.4142)
				if filled:
					c = 0x45c7b3
					if t < -0.3: c = 0xa8f0e0
					elif t > 0.35: c = 0x1d7774
				else:
					c = T2
					if t < -0.3: c = T3
					elif t > 0.35: c = T1
			put(im, x, y, c)
	if k == 11:
		for p in [Vector2i(24, 2), Vector2i(24, 45), Vector2i(2, 24), Vector2i(45, 24)]:
			for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				put(im, p.x + q.x - 0, p.y + q.y - 0, GOLD_HI)
			put(im, p.x, p.y, GOLD_SP)
	return im

# ---- seed icon ---------------------------------------------------------------
func seed_frame(i: int) -> Image:
	var im := newimg(24, 24)
	var halfw: float = [6.0, 4.0, 1.6, 4.0][i]
	var flip := (i == 3)
	var m := {}
	for y in range(24):
		for x in range(24):
			var nx: float = (x + 0.5 - 12.0) / halfw
			var ny := (y + 0.5 - 14.0) / 8.0
			if nx * nx + ny * ny <= 1.0:
				m[Vector2i(x, y)] = nx
	for p in m.keys():
		var edge := false
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not m.has(p + n):
				edge = true
		var c: int = OL
		if not edge:
			var nx2: float = m[p]
			var ny2: float = (p.y + 0.5 - 14.0) / 8.0
			var s: float = (-nx2 if not flip else nx2) * 0.8 + ny2 * 0.5
			c = GOLD_SP if s < -0.55 else (GOLD_HI if s < 0.05 else (GOLD if s < 0.55 else GOLD_DK))
			if flip:
				c = GOLD if s < 0.0 else GOLD_DK
				if s < -0.6: c = GOLD_HI
		put(im, p.x, p.y, c)
	var lx: int = 12 + int(round(halfw * 0.25))
	var leaf := {Vector2i(lx, 5): LEAF, Vector2i(lx, 4): LEAF, Vector2i(lx + 1, 4): LEAF_HI, Vector2i(lx + 1, 3): LEAF_HI, Vector2i(lx + 2, 3): LEAF_HI}
	for p in leaf.keys():
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not leaf.has(p + n) and not opaque(im, p.x + n.x, p.y + n.y):
				put(im, p.x + n.x, p.y + n.y, OL)
	for p in leaf.keys():
		put(im, p.x, p.y, leaf[p])
	return im

# ---- boss plate --------------------------------------------------------------
func leaf_small(im: Image, x0: int, y0: int, dir: int) -> void:
	var fill := {}
	for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, -1), Vector2i(2, -1), Vector2i(3, -1), Vector2i(3, -2), Vector2i(4, -2)]:
		fill[Vector2i(x0 + o.x * dir, y0 + o.y)] = LEAF_HI if o.y < 0 else LEAF
	for p in fill.keys():
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not fill.has(p + n):
				put(im, p.x + n.x, p.y + n.y, OL)
	for p in fill.keys():
		put(im, p.x, p.y, fill[p])

func boss_plate() -> Image:
	var im := newimg(160, 32)
	panel(im, 0, 5, 160, 27, true)
	leaf_small(im, 66, 4, -1)
	leaf_small(im, 93, 4, 1)
	var cx := 79
	for y in range(0, 11):
		for x in range(cx - 6, cx + 8):
			var dx := x - 79.5
			var dy := y - 5.0
			var m: float = absf(dx) + absf(dy)
			if m <= 5.0:
				var c: int = OL if m > 4.0 else GOLD
				if m <= 4.0:
					var s := dx + dy
					c = GOLD_SP if s < -3.0 else (GOLD_HI if s < 0.0 else (GOLD if s < 3.0 else GOLD_DK))
					if m <= 1.0: c = 0xff5a6e
				put(im, x, y, c)
	# plain dark teal bar well for text / boss bar
	return im

# ---- button ------------------------------------------------------------------
func button(pressed: bool) -> Image:
	var im := newimg(96, 96)
	var cx := 47.5
	var cy := 51.0 if pressed else 47.0
	if not pressed:
		for y in range(96):
			for x in range(96):
				var dx := x + 0.5 - (cx + 3.0)
				var dy := y + 0.5 - (cy + 4.0)
				if dx * dx + dy * dy <= 43.0 * 43.0:
					put(im, x, y, 0x3a2f33)
	for y in range(96):
		for x in range(96):
			var dx := x + 0.5 - cx
			var dy := y + 0.5 - cy
			var d := sqrt(dx * dx + dy * dy)
			if d > 43.0:
				continue
			var t := (dx + dy) / (maxf(d, 0.01) * 1.4142)
			if pressed:
				t = t * 0.0 + 0.6  # no highlight when pressed: rim stays dark
			var c: int
			if d > 42.0:
				c = OL
			elif d > 39.5:
				c = (GOLD if pressed else GOLD_HI) if t < -0.3 else (GOLD_DK if t > 0.3 else GOLD)
				if pressed: c = GOLD_DK
			elif d > 38.5:
				c = GOLD_DK if not pressed else OL
			elif d > 33.5:
				c = G_HI if t < -0.3 else (G_DK if t > 0.3 else G_MID)
				if pressed: c = G_DK
			elif d > 32.5:
				c = OL
			else:
				c = T0 if pressed else T1
			put(im, x, y, c)
	return im

# ---- sheets / io -------------------------------------------------------------
func make_sheet(name: String, cell: Vector2i, cols: int, rows: int, frames: Array, fps: float, loop: bool, pivot: Vector2i, imgs: Array, extra: Dictionary = {}) -> void:
	var sheet := newimg(cols * cell.x, rows * cell.y)
	for i in range(imgs.size()):
		var im: Image = imgs[i]
		sheet.blit_rect(im, Rect2i(0, 0, cell.x, cell.y), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
	var dir := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	sheet.save_png(dir + name + ".png")
	var meta := {"cell": [cell.x, cell.y], "columns": cols, "rows": rows, "frames": frames, "fps": fps, "loop": loop, "pivot": [pivot.x, pivot.y]}
	for k in extra.keys():
		meta[k] = extra[k]
	var f := FileAccess.open(dir + name + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  ") + "\n")
	f.close()

func pad32(im: Image) -> Image:
	# validator needs cells that are multiples of 16: centre the 24x24 art in a 32x32 cell
	var o := newimg(32, 32)
	o.blit_rect(im, Rect2i(0, 0, 24, 24), Vector2i(4, 4))
	return o

func fr(n: String, c: String) -> Dictionary:
	return {"name": n, "clip": c}

func nine_stretch(src: Image, w: int, h: int, m: int) -> Image:
	var out := newimg(w, h)
	var sw := src.get_width()
	var sh := src.get_height()
	var xs := [[0, m, 0, m], [m, sw - 2 * m, m, w - 2 * m], [sw - m, m, w - m, m]]
	var ys := [[0, m, 0, m], [m, sh - 2 * m, m, h - 2 * m], [sh - m, m, h - m, m]]
	for a in xs:
		for b in ys:
			var piece := src.get_region(Rect2i(a[0], b[0], a[1], b[1]))
			if a[3] != a[1] or b[3] != b[1]:
				piece.resize(a[3], b[3], Image.INTERPOLATE_NEAREST)
			out.blit_rect(piece, Rect2i(0, 0, a[3], b[3]), Vector2i(a[2], b[2]))
	return out

func _init() -> void:
	# frame
	var fi := newimg(48, 48)
	panel(fi, 0, 0, 48, 48, true)
	make_sheet("frame", Vector2i(48, 48), 1, 1, [fr("frame", "frame")], 0.0, false, Vector2i(0, 0), [fi], {"nine_patch": {"left": 12, "top": 12, "right": 12, "bottom": 12}, "text_safe": ["0b1512"]})
	# heart
	var full: Image = newimg(24, 24)
	draw_grid(full, heart_grid(true)[0], 0, 0)
	var empty: Image = newimg(24, 24)
	draw_grid(empty, heart_grid(false)[0], 0, 0)
	var b1 := heart_break(1)
	var b2 := heart_break(2)
	var b3 := heart_break(3)
	make_sheet("heart", Vector2i(32, 32), 5, 1, [fr("full", "full"), fr("empty", "empty"), fr("break_1", "break"), fr("break_2", "break"), fr("break_3", "break")], 8.0, false, Vector2i(16, 16), [pad32(full), pad32(empty), pad32(b1), pad32(b2), pad32(b3)])
	# dash ring
	var rings: Array = []
	var rf: Array = []
	for k in range(12):
		rings.append(dash_ring(k))
		rf.append(fr("step_%d" % k, "fill"))
	make_sheet("dash_ring", Vector2i(48, 48), 12, 1, rf, 0.0, false, Vector2i(24, 24), rings)
	# seed icon
	var seeds: Array = []
	for i in range(4):
		seeds.append(seed_frame(i))
	make_sheet("seed_icon", Vector2i(32, 32), 4, 1, [fr("spin_1", "spin"), fr("spin_2", "spin"), fr("spin_3", "spin"), fr("spin_4", "spin")], 8.0, true, Vector2i(16, 16), seeds.map(pad32))
	# boss plate
	var bp := boss_plate()
	make_sheet("boss_plate", Vector2i(160, 32), 1, 1, [fr("plate", "plate")], 0.0, false, Vector2i(80, 16), [bp], {"nine_patch": {"left": 12, "top": 12, "right": 12, "bottom": 12}})
	# button
	var b_idle := button(false)
	var b_press := button(true)
	make_sheet("button", Vector2i(96, 96), 2, 1, [fr("idle", "idle"), fr("pressed", "pressed")], 0.0, false, Vector2i(48, 48), [b_idle, b_press])
	preview([fi, full, empty, b1, b2, b3, seeds, rings, bp, b_idle, b_press])
	quit()

func up(im: Image, k: int) -> Image:
	var c := im.duplicate()
	c.resize(im.get_width() * k, im.get_height() * k, Image.INTERPOLATE_NEAREST)
	return c

func preview(p: Array) -> void:
	var cv := newimg(1280, 1040)
	cv.fill(col(0x52803a))
	var x := 8
	var y := 8
	var fi: Image = p[0]
	cv.blit_rect_mask(up(fi, 4), up(fi, 4), Rect2i(0, 0, 192, 192), Vector2i(x, y))
	x += 200
	for i in range(1, 6):
		var h: Image = up(p[i], 4)
		cv.blit_rect_mask(h, h, Rect2i(0, 0, 96, 96), Vector2i(x, y))
		x += 100
	for s in p[6]:
		var si: Image = up(s, 4)
		cv.blit_rect_mask(si, si, Rect2i(0, 0, 96, 96), Vector2i(x - 0, y + 100))
		x += 100
		if x > 1200:
			x = 208
	y = 216
	x = 8
	var n := 0
	for r in p[7]:
		var ri: Image = up(r, 4)
		cv.blit_rect_mask(ri, ri, Rect2i(0, 0, 192, 192), Vector2i(8 + (n % 6) * 196, y + int(n / 6) * 196))
		n += 1
	y = 216 + 2 * 196
	var bp: Image = up(p[8], 4)
	cv.blit_rect_mask(bp, bp, Rect2i(0, 0, 640, 128), Vector2i(8, y))
	var b1: Image = up(p[9], 3)
	var b2: Image = up(p[10], 3)
	cv.blit_rect_mask(b1, b1, Rect2i(0, 0, 288, 288), Vector2i(660, y - 10))
	cv.blit_rect_mask(b2, b2, Rect2i(0, 0, 288, 288), Vector2i(960, y - 10))
	var n1 := nine_stretch(fi, 320, 96, 12)
	var n2 := nine_stretch(fi, 160, 64, 12)
	cv.blit_rect_mask(n1, n1, Rect2i(0, 0, 320, 96), Vector2i(8, y + 140))
	cv.blit_rect_mask(n2, n2, Rect2i(0, 0, 160, 64), Vector2i(348, y + 140))
	cv.save_png(ProjectSettings.globalize_path(OUT) + "_preview.png")
