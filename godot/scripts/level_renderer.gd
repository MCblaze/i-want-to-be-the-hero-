class_name LevelRenderer
extends RefCounted
## Draws the revamped level (LevelSim): five depth layers, light shafts, zone colour grading, mist, per-kind terrain,
## springs, Hero Seeds, the new enemies and their shots, many checkpoints, foreground foliage and the zone banner.
## Everything is drawn with primitives and the existing background image (no new art files, so no new rights questions).
## Characters are drawn by main.gd (their approved sprites are unchanged).

const W := 1280.0
const H := 720.0
const PALETTES := {
	"dawn": Color(1.0, 0.80, 0.45, 0.10), "dust": Color(0.95, 0.68, 0.38, 0.13), "mist": Color(0.50, 0.85, 0.72, 0.14),
	"shade": Color(0.20, 0.42, 0.55, 0.20), "shrine": Color(1.0, 0.88, 0.45, 0.13), "storm": Color(0.34, 0.22, 0.42, 0.24)}

var bg: Texture2D
var glow: Texture2D
var font: Font = ThemeDB.fallback_font
var trees: Array = []
var ruins: Array = []
var peaks: Array = []
var leaves: Array = []
var banner_zone := ""
var banner_t := 99.0
var toast := ""
var toast_t := 99.0
var _cam := 0.0   # whole-pixel camera x: add to a screen x to get the stable world x used for every hash
var _wt := 0.0    # sim time for wind, never wall-clock
var zone_sting := false  # set when a new zone starts; main plays the sting and clears it
var _last_zone := ""
var _last_cp := -1
var _last_beans := 0
var _last_hearts := 0
var pix := false          # draft pixel-art sheets on (`-- --pixel`, F9); off keeps the original vector art
var S := {}               # sheet id -> TileSheet


func _init(background: Texture2D, glow_texture: Texture2D) -> void:
	bg = background
	glow = glow_texture
	var r := RandomNumberGenerator.new()
	r.seed = 424242
	for i in 90:
		trees.append({"x": i * 330.0 + r.randf() * 150.0, "h": 380.0 + r.randf() * 260.0, "w": 34.0 + r.randf() * 36.0, "c": r.randf() * 6.0})
	for i in 70:
		ruins.append({"x": i * 470.0 + r.randf() * 220.0, "w": 90.0 + r.randf() * 120.0, "h": 120.0 + r.randf() * 170.0, "arch": r.randf() < 0.5})
	for i in 60:
		peaks.append({"x": i * 520.0, "h": 90.0 + r.randf() * 150.0, "w": 520.0})
	for i in 160:
		leaves.append({"x": r.randf() * 5200.0, "y": r.randf() * H, "p": r.randf() * TAU, "s": 2.0 + r.randf() * 3.0})


## Load the draft sheets. Any sheet that fails to load stays out of S, and its element keeps the vector art.
func enable_pixel_art(on: bool) -> void:
	pix = on
	if not on or not S.is_empty():
		return
	for e in [["terrain", "ground_lip"], ["terrain", "grass_sway"], ["terrain", "earth"], ["terrain", "ledge"], ["terrain", "crumble"],
			["terrain", "bridge"], ["terrain", "rune_platform"], ["terrain", "oneway"], ["props", "lantern"], ["props", "marshmallow"],
			["props", "hero_seed"], ["props", "thorn_crystals"], ["hud", "heart"], ["hud", "seed_icon"], ["hud", "frame"],
			# optional round-2 sheets: absent files simply keep the vector art
			["props", "dream_orb"], ["props", "heartbloom"], ["props", "sky_bean"], ["props", "spring_pool"], ["props", "beanstalk"], ["props", "keeper"]]:
		var sh := TileSheet.load_sheet(e[0], e[1])
		if sh.ok:
			S[e[1]] = sh


func _has(id: String) -> bool:
	return pix and S.has(id)


func update(sim: LevelSim, dt: float) -> void:
	banner_t += dt
	toast_t += dt
	var z := sim.zone_at(sim.player.x)
	if not z.is_empty() and z["name"] != _last_zone:
		_last_zone = z["name"]
		banner_zone = z["name"]
		banner_t = 0.0
		zone_sting = true
	if sim.cp_index != _last_cp:
		if sim.cp_index >= 0 and _last_cp >= 0:
			toast = "Checkpoint"
			toast_t = 0.0
		_last_cp = sim.cp_index
	if sim.beans_collected != _last_beans:
		if sim.beans_collected > _last_beans:
			toast = "Sky bean %d / %d" % [sim.beans_collected, LevelSim.BEANS_NEEDED]
			toast_t = 0.0
		_last_beans = sim.beans_collected
	if sim.hearts_collected != _last_hearts:
		if sim.hearts_collected > _last_hearts:
			toast = "Heartbloom: +1 heart"
			toast_t = 0.0
		_last_hearts = sim.hearts_collected


## Colour overlay for the camera centre, blended between neighbouring zones.
func grade(sim: LevelSim) -> Color:
	var cx := sim.camera_x + W * 0.5
	var zs: Array = sim.zones
	for i in zs.size():
		var z: Dictionary = zs[i]
		if cx >= float(z["x0"]) and cx < float(z["x1"]):
			var c: Color = PALETTES.get(z["palette"], Color(0, 0, 0, 0))
			var edge := 700.0
			if i + 1 < zs.size() and cx > float(z["x1"]) - edge:
				var n: Color = PALETTES.get(zs[i + 1]["palette"], c)
				return c.lerp(n, (cx - (float(z["x1"]) - edge)) / edge * 0.5)
			if i > 0 and cx < float(z["x0"]) + edge:
				var pcol: Color = PALETTES.get(zs[i - 1]["palette"], c)
				return pcol.lerp(c, 0.5 + (cx - float(z["x0"])) / edge * 0.5)
			return c
	return Color(0, 0, 0, 0)


func draw_background(c: CanvasItem, sim: LevelSim) -> void:
	var cam := sim.camera_x
	var t := sim.level_time
	# sky: the existing background image, very slow
	var src_w := bg.get_width() * 0.78
	var sx := clampf(cam / maxf(1.0, sim.world_width - W), 0.0, 1.0) * (bg.get_width() - src_w)
	c.draw_texture_rect_region(bg, Rect2(0, 0, W, H), Rect2(sx, 0, src_w, bg.get_height()))
	var g := grade(sim)
	# light shafts
	for i in 7:
		var lx := fposmod(i * 410.0 - cam * 0.30 + sin(t * 0.2 + i) * 20.0, W + 400.0) - 200.0
		var a := 0.045 + 0.02 * sin(t * 0.5 + i * 1.7)
		c.draw_colored_polygon(PackedVector2Array([Vector2(lx, 0), Vector2(lx + 90, 0), Vector2(lx + 330, 680), Vector2(lx + 170, 680)]), Color(1.0, 0.93, 0.60, a))
	# mist band
	for i in 5:
		var my := 470.0 + i * 38.0
		var mx := fposmod(i * 300.0 - cam * 0.6 + t * (8.0 + i * 3.0), W + 600.0) - 300.0
		c.draw_texture_rect(glow, Rect2(mx, my, 700.0, 150.0), false, Color(0.82, 0.95, 0.88, 0.10))
	var shade := PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)])
	var top_c := Color(15 / 255.0, 49 / 255.0, 49 / 255.0, 0.05 + g.a * 0.5)
	var bot_c := Color(4 / 255.0, 22 / 255.0, 20 / 255.0, 0.45)
	c.draw_polygon(shade, PackedColorArray([top_c, top_c, bot_c, bot_c]))
	c.draw_rect(Rect2(0, 0, W, H), Color(g.r, g.g, g.b, g.a * 0.55))


func draw_motes(c: CanvasItem, sim: LevelSim) -> void:
	for l in leaves:
		var x: float = fposmod(l["x"] - sim.camera_x * 0.9 + sim.level_time * 18.0, 5200.0)
		if x > W:
			continue
		var y: float = fposmod(l["y"] + sim.level_time * 22.0 + sin(sim.level_time + l["p"]) * 14.0, H + 20.0)
		var a := 0.30 + 0.25 * sin(sim.level_time * 1.3 + l["p"])
		c.draw_rect(Rect2(roundf(x), roundf(y), l["s"], l["s"] * 0.6), Color(0.95, 0.85, 0.40, a))


func _x(sim: LevelSim, wx: float) -> float:
	return roundf(wx - sim.camera_x)


func draw_terrain(c: CanvasItem, sim: LevelSim) -> void:
	_cam = roundf(sim.camera_x)
	var t := sim.level_time
	_wt = t
	_stalk_stem(c, sim)
	for p in sim.lplats:
		var kind: String = p.kind
		if not p.in_world and kind != "crumble" and kind != "bridge":
			continue
		var x := _x(sim, p.x)
		if x > W + 40.0 or x + p.w < -40.0:
			continue
		match kind:
			"ground": _stone(c, x, p.y, p.w, p.h, true)
			"floor": _floor(c, x, p.y, p.w, p.h, t)
			"ledge": _stone(c, x, p.y, p.w, p.h, true)
			"oneway": _plank(c, x, p.y, p.w)
			"moving": _slab(c, x, p.y, p.w, p.h, t)
			"crumble": _crumble(c, x, p, t)
			"bridge": _bridge(c, x, p, t)
			"cloud": _cloud(c, x, p, t)
			"leaf": _leaf_plat(c, x, p, sim)
	if sim.gate != null:
		_vines(c, _x(sim, sim.gate.x), sim.gate.w, t)


func _stone(c: CanvasItem, x: float, y: float, w: float, h: float, moss: bool) -> void:
	if h > 30.0 and _has("ground_lip") and _has("earth"):
		_pix_ground(c, x, y, w, h)
		return
	if h <= 30.0 and _has("ledge"):
		_pix_ledge(c, x, y, w, h)
		return
	var t := _wt
	var wx := x + _cam  # world x of the left edge: all variation below derives from this, so scrolling never changes it
	# body: warm grey-green stone, darker toward the bottom, irregular blocks
	c.draw_rect(Rect2(x, y, w, h), Color("2d4337"))
	c.draw_rect(Rect2(x, y + h * 0.55, w, h * 0.45), Color("203329"))
	if h > 30.0:
		var by := y + 18.0
		var row := 0
		while by < y + h:
			c.draw_rect(Rect2(x, by, w, 2.0), Color(0.02, 0.08, 0.07, 0.40))
			var bx := x + float((row * 37 + int(wx)) % 53)
			while bx < x + w:
				c.draw_rect(Rect2(bx, by, 2.0, 30.0), Color(0.02, 0.08, 0.07, 0.34))
				c.draw_rect(Rect2(bx + 4.0, by + 4.0, 10.0, 2.0), Color(0.62, 0.78, 0.62, 0.10))  # soft top highlight on each block
				bx += 58.0 + float(((int(bx + _cam)) * 13) % 24)
			by += 30.0
			row += 1
	else:
		c.draw_rect(Rect2(x, y + h - 4.0, w, 4.0), Color(0.02, 0.08, 0.07, 0.45))
		var sx := x + 20.0
		while sx < x + w:
			c.draw_rect(Rect2(sx, y + 6.0, 2.0, h - 10.0), Color(0.02, 0.08, 0.07, 0.30))
			sx += 52.0
	if not moss:
		return
	# continuous grass lip: dark rim, deep moss, wavy lower edge, bright highlight
	c.draw_rect(Rect2(x, y - 1.0, w, 4.0), Color("1c2f17"))
	var top := PackedVector2Array()
	var step := 12.0
	var px := 0.0
	top.append(Vector2(x, y))
	while px <= w:
		top.append(Vector2(x + px, roundf(y + 8.0 + sin((wx + px) * 0.07) * 3.0 + 2.0)))
		px += step
	top.append(Vector2(x + w, y + 8.0))
	top.append(Vector2(x + w, y))
	c.draw_colored_polygon(top, Color("52803a"))
	c.draw_rect(Rect2(x, y, w, 4.0), Color("7fae4b"))
	c.draw_rect(Rect2(x, y, w, 1.5), Color("b9dc6c"))
	# swaying blades (soft triangles, wind-driven) and the odd flower
	var gx := x + 4.0
	while gx < x + w - 4.0:
		var seed_v := int((gx + _cam) * 7.0) % 11
		var bh := 9.0 + float(seed_v)
		var sway := roundf(sin(t * 1.8 + (gx + _cam) * 0.05) * 3.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(gx, y + 1.0), Vector2(gx + 6.0, y + 1.0), Vector2(gx + 3.0 + sway, roundf(y - bh))]),
			Color("6fa044") if seed_v % 2 == 0 else Color("86bb52"))
		if seed_v == 3:
			c.draw_circle(Vector2(gx + 3.0 + sway, y - bh - 2.0), 3.0, Color("ffe27a"))
			c.draw_circle(Vector2(gx + 3.0 + sway, y - bh - 2.0), 1.2, Color("ffffff"))
		elif seed_v == 8:
			c.draw_circle(Vector2(gx + 3.0 + sway, y - bh - 2.0), 3.0, Color("f2a6cf"))
		gx += 13.0
	# a soft shadow under the platform instead of hanging grass
	if h <= 30.0:
		c.draw_texture_rect(glow, Rect2(x - 10.0, y + h - 6.0, w + 20.0, 34.0), false, Color(0, 0.05, 0.03, 0.30))


func _floor(c: CanvasItem, x: float, y: float, w: float, h: float, t: float) -> void:
	# layered soil: lit top, darker body, roots and pebbles, then a swaying grass lip with flowers
	var top := Color("2d4a34")
	var low := Color("0c1815")
	c.draw_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]),
		PackedColorArray([top, top, low, low]))
	var seed_x := int(x + _cam)
	var px := x + 10.0
	while px < x + w - 6.0:
		var k := int((px + _cam) * 7.0) % 11
		var py := y + 16.0 + float(k) * 4.0
		if py < y + h - 8.0:
			c.draw_circle(Vector2(px, py), 3.0 + float(k % 3), Color(0.30, 0.38, 0.33, 0.55))
			c.draw_circle(Vector2(px - 1.0, py - 1.0), 1.6, Color(0.55, 0.64, 0.55, 0.35))
		if k % 4 == 0:  # a root running down
			c.draw_line(Vector2(px + 6.0, y + 6.0), Vector2(px + 2.0 + sin(px) * 6.0, y + 34.0 + k * 3.0), Color(0.33, 0.24, 0.15, 0.7), 2.0)
		px += 34.0 + float(k % 4) * 6.0
	# lip: dark rim, moss body, bright edge, all following one gentle wave so it reads as a continuous strip
	var n := int(w / 12.0) + 2
	var rim := PackedVector2Array([Vector2(x, y + 12.0)])
	var moss := PackedVector2Array()
	for i in n:
		var lx := minf(x + i * 12.0, x + w)
		var wave := roundf(sin((minf(i * 12.0, w) + seed_x) * 0.045) * 2.2)
		rim.append(Vector2(lx, y - 3.0 + wave))
		moss.append(Vector2(lx, y - 5.0 + wave))
	rim.append(Vector2(x + w, y + 12.0))
	c.draw_colored_polygon(rim, Color("173a26"))
	var strip := PackedVector2Array()
	strip.append_array(moss)
	for i in range(moss.size() - 1, -1, -1):
		strip.append(Vector2(moss[i].x, moss[i].y + 11.0))
	c.draw_colored_polygon(strip, Color("4f9a4a"))
	c.draw_polyline(moss, Color("a6dc6c"), 2.0)
	# swaying blades in three greens and the odd flower
	var bx := x + 4.0
	while bx < x + w - 4.0:
		var k2 := int((bx + _cam) * 3.0) % 9
		var bh := 9.0 + float(k2) * 1.8
		var sway := roundf(sin(t * 2.0 + (bx + _cam) * 0.05) * 3.0)
		var col: Color = [Color("4f8f45"), Color("3b7a3b"), Color("6aa555")][k2 % 3]
		var by := y - 4.0 + roundf(sin((bx - x + seed_x) * 0.045) * 2.2)
		c.draw_colored_polygon(PackedVector2Array([Vector2(bx, by + 3.0), Vector2(bx + 3.5 + sway, by - bh), Vector2(bx + 7.0, by + 3.0)]), col)
		if k2 == 5:
			var fy := by - bh - 2.0
			c.draw_line(Vector2(bx + 3.0, by), Vector2(bx + 3.0 + sway * 0.6, fy), Color("3f8a40"), 1.5)
			c.draw_circle(Vector2(bx + 3.0 + sway * 0.6, fy), 3.0, [Color("ffd15c"), Color("ff9ec4"), Color("fff0c2")][(k2 + int(bx + _cam)) % 3])
		bx += 16.0
	c.draw_texture_rect(glow, Rect2(x, y - 50.0, w, 70.0), false, Color(0.5, 0.9, 0.7, 0.10 + 0.04 * sin(t * 2.0)))


## Pixel path: tiles are laid out from the platform's left edge (a world position), body variants hashed from the world column.
func _pix_ground(c: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	var lip: TileSheet = S["ground_lip"]
	var earth: TileSheet = S["earth"]
	var wx := int(roundf(x)) + int(_cam)
	var ry := 0.0
	var row := 0
	while ry < h - 26.0:
		var rh := minf(64.0, h - 26.0 - ry)
		var rx := 0.0
		var col := 0
		while rx < w:
			var cw := minf(64.0, w - rx)
			var v := _hash((wx / 64) + col + row * 31) % 3
			var r := earth.src(v)
			c.draw_texture_rect_region(earth.tex, Rect2(roundf(x + rx), roundf(y + 26.0 + ry), cw, rh), Rect2(r.position, Vector2(cw, rh)))
			rx += 64.0
			col += 1
		ry += 64.0
		row += 1
	_pix_lip(c, lip, x, y - 6.0, w, wx)
	_pix_blades(c, x, y, w, wx)


func _hash(i: int) -> int:
	return absi((i * 73856093) ^ (i >> 3) * 19349663) >> 4


func _pix_lip(c: CanvasItem, lip: TileSheet, x: float, ty: float, w: float, wx: int) -> void:
	var n := int(ceil(w / 64.0))
	for i in range(1, n):
		var wc := (wx / 64) + i
		var v := 1 + _hash(wc) % 3
		lip.draw_tl(c, v, x + i * 64.0, ty)
	lip.draw_tl(c, 0, x, ty)
	if w > 64.0:
		lip.draw_tl(c, 4, x + w - 64.0, ty)


func _pix_blades(c: CanvasItem, x: float, y: float, w: float, wx: int) -> void:
	if not S.has("grass_sway"):
		return
	var g: TileSheet = S["grass_sway"]
	var n := int(ceil(w / 64.0))
	for i in n:
		var ph := (((wx / 64) + i) * 5) % 4
		var f := (int(floor(_wt * g.fps)) + ph) % 4
		g.draw_at(c, f, x + i * 64.0 + 32.0, y)


func _pix_ledge(c: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	var led: TileSheet = S["ledge"]
	var n := int(ceil(w / 64.0))
	for i in range(1, n):
		led.draw_at(c, 1, x + i * 64.0 + 32.0, y)
	led.draw_at(c, 0, x + 32.0, y)
	if w > 64.0:
		led.draw_at(c, 2, x + w - 32.0, y)


func _plank(c: CanvasItem, x: float, y: float, w: float) -> void:
	if _has("oneway"):
		var o: TileSheet = S["oneway"]
		var k := int(ceil(w / 64.0))
		for i in k:
			o.draw_at(c, 0, x + minf(i * 64.0, maxf(0.0, w - 64.0)) + 32.0, y)
		return
	c.draw_rect(Rect2(x, y, w, 9.0), Color("8a6a3e"))
	c.draw_rect(Rect2(x, y, w, 3.0), Color("b08a50"))
	c.draw_rect(Rect2(x, y + 9.0, w, 2.0), Color(0, 0, 0, 0.3))
	for px in [x + 8.0, x + w - 14.0]:
		c.draw_rect(Rect2(px, y + 9.0, 6.0, 10.0), Color("5e4628"))


func _slab(c: CanvasItem, x: float, y: float, w: float, h: float, t: float) -> void:
	if _has("rune_platform"):
		var rs: TileSheet = S["rune_platform"]
		var k := int(ceil(w / 128.0))
		for i in k:
			rs.draw_at(c, rs.anim_index(t), x + minf(i * 128.0, maxf(0.0, w - 128.0)) + 64.0, y)
		return
	c.draw_rect(Rect2(x, y, w, h), Color("34503f"))
	c.draw_rect(Rect2(x, y, w, 6.0), Color("7fb86a"))
	c.draw_rect(Rect2(x, y + h - 5.0, w, 5.0), Color("1f3328"))
	var rune := 0.55 + 0.35 * sin(t * 3.0)
	c.draw_texture_rect(glow, Rect2(x + w * 0.5 - 22.0, y - 4.0, 44.0, 36.0), false, Color(0.45, 1.0, 0.85, rune))
	c.draw_rect(Rect2(x + w * 0.5 - 6.0, y + 9.0, 12.0, 4.0), Color(0.75, 1.0, 0.95, rune))
	c.draw_rect(Rect2(x + w * 0.5 - 2.0, y + 7.0, 4.0, 10.0), Color(0.75, 1.0, 0.95, rune))


func _crumble(c: CanvasItem, x: float, p: LevelSim.LPlat, t: float) -> void:
	if p.state == "fallen":
		var back := clampf(p.timer / LevelSim.CRUMBLE_RETURN, 0.0, 1.0)
		if back < 0.35:  # a faint outline shows where it will return
			c.draw_rect(Rect2(x, p.y, p.w, p.h), Color(0.6, 0.8, 0.6, 0.15), false, 2.0)
		return
	var sh := sin(t * 70.0) * 2.0 if p.state == "shaking" else 0.0
	if _has("crumble"):
		var cs: TileSheet = S["crumble"]
		var f := 1 if p.state == "shaking" else 0
		var k := int(ceil(p.w / 128.0))
		for i in k:
			cs.draw_at(c, f, x + roundf(sh) + minf(i * 128.0, maxf(0.0, p.w - 128.0)) + 64.0, p.y)
		return
	c.draw_rect(Rect2(x + sh, p.y, p.w, p.h), Color("4d5a46"))
	c.draw_rect(Rect2(x + sh, p.y, p.w, 6.0), Color("93a064"))
	c.draw_line(Vector2(x + sh + p.w * 0.3, p.y), Vector2(x + sh + p.w * 0.45, p.y + p.h), Color(0.05, 0.1, 0.08, 0.7), 2.0)
	c.draw_line(Vector2(x + sh + p.w * 0.45, p.y + p.h * 0.5), Vector2(x + sh + p.w * 0.7, p.y + p.h), Color(0.05, 0.1, 0.08, 0.7), 2.0)


func _bridge(c: CanvasItem, x: float, p: LevelSim.LPlat, t: float) -> void:
	if p.state == "fallen":
		return
	var sh := sin(t * 60.0) * 2.0 if p.state == "shaking" else 0.0
	if _has("bridge"):
		var bs: TileSheet = S["bridge"]
		var k := int(ceil(p.w / 64.0))
		for i in k:
			bs.draw_at(c, 0, x + roundf(sh) + minf(i * 64.0, maxf(0.0, p.w - 64.0)) + 32.0, p.y)
		return
	c.draw_rect(Rect2(x + sh, p.y, p.w - 2.0, p.h), Color("7a5a34"))
	c.draw_rect(Rect2(x + sh, p.y, p.w - 2.0, 4.0), Color("a98350"))
	c.draw_rect(Rect2(x + sh, p.y + p.h - 3.0, p.w - 2.0, 3.0), Color(0, 0, 0, 0.3))
	c.draw_line(Vector2(x + sh, p.y - 14.0), Vector2(x + sh + p.w, p.y - 14.0), Color("c9b27a"), 2.0)
	c.draw_line(Vector2(x + sh, p.y - 14.0), Vector2(x + sh, p.y), Color("c9b27a"), 2.0)


func _vines(c: CanvasItem, x: float, w: float, t: float) -> void:
	for i in 18:
		var vy := i * 36.0
		c.draw_rect(Rect2(x + 6.0 + sin(t * 2.0 + i) * 3.0, vy, 8.0, 40.0), Color("3f6a36"))
		c.draw_rect(Rect2(x + 14.0 + cos(t * 1.7 + i) * 3.0, vy + 10.0, 10.0, 28.0), Color("5b8c42"))
	c.draw_rect(Rect2(x, 0, w, 620.0), Color(0.3, 0.55, 0.3, 0.18))


func draw_hazards(c: CanvasItem, sim: LevelSim) -> void:
	var t := sim.level_time
	for h in sim.hazards:
		var x: float = h.x - sim.camera_x
		if x > W + 40.0 or x + h.w < -40.0:
			continue
		var count := maxi(1, int(floor(h.w / 20.0)))
		var step: float = h.w / count
		var pulse := 0.5 + 0.5 * sin(t * 2.4 + h.x * 0.01)
		c.draw_texture_rect(glow, Rect2(x - 20.0, h.y - 24.0, h.w + 40.0, h.h + 50.0), false, Color(0.95, 0.25, 0.45, 0.16 + 0.10 * pulse))
		if _has("thorn_crystals"):
			var th: TileSheet = S["thorn_crystals"]
			var k := maxi(1, int(ceil(h.w / 64.0)))
			var f := 0 if fposmod(t * 1.2 + h.x * 0.003, 2.0) > 0.5 else 1 + int(fposmod(t * 8.0, 4.0))
			for i in k:
				th.draw_at(c, f, x + minf(i * 64.0, maxf(0.0, h.w - 64.0)) + 32.0, h.y + h.h)
			continue
		for i in count:
			var bx := x + i * step
			var tall := 1.0 + 0.35 * float((i * 5) % 3) / 2.0
			var tip := Vector2(bx + step * 0.5, h.y + h.h - h.h * tall)
			c.draw_colored_polygon(PackedVector2Array([Vector2(bx, h.y + h.h), tip, Vector2(bx + step, h.y + h.h)]), Color("3a2a46"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(bx + step * 0.5, h.y + h.h), tip, Vector2(bx + step, h.y + h.h)]), Color("57416a"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(bx + step * 0.38, tip.y + h.h * 0.4), tip, Vector2(bx + step * 0.62, tip.y + h.h * 0.4)]), Color(1.0, 0.55 + 0.3 * pulse, 0.75, 0.95))
		c.draw_rect(Rect2(x, h.y + h.h - 3.0, h.w, 3.0), Color("1c1424"))


func draw_props(c: CanvasItem, sim: LevelSim) -> void:
	var t := sim.level_time
	for s in sim.springs:
		var x: float = s.x - sim.camera_x
		if x > W + 80.0 or x + s.w < -80.0:
			continue
		_marshmallow(c, x + s.w * 0.5, s.y + 18.0, s.squash / 0.25, t)
	for i in sim.checkpoints.size():
		var cp: Dictionary = sim.checkpoints[i]
		var x2: float = float(cp["x"]) - sim.camera_x
		if x2 > W + 60.0 or x2 < -80.0:
			continue
		_orb(c, x2, float(cp["y"]) + 10.0, bool(cp["lit"]), t, i, float(cp["orb_burst_t"]))
	for sd in sim.seeds:
		if sd.taken:
			continue
		var x3: float = sd.x - sim.camera_x
		if x3 > W + 40.0 or x3 < -60.0:
			continue
		var y3: float = sd.y + sin(t * 2.5 + sd.x) * 4.0
		c.draw_texture_rect(glow, Rect2(x3 - 30.0, y3 - 30.0, 82.0, 82.0), false, Color(1.0, 0.85, 0.3, 0.55))
		if _has("hero_seed"):
			var hs: TileSheet = S["hero_seed"]
			hs.draw_at(c, hs.anim_index(t), x3 + 11.0, roundf(y3) + 24.0)
			continue
		c.draw_colored_polygon(PackedVector2Array([Vector2(x3 + 11, y3), Vector2(x3 + 22, y3 + 11), Vector2(x3 + 11, y3 + 24), Vector2(x3, y3 + 11)]), Color("ffd15c"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(x3 + 11, y3 + 3), Vector2(x3 + 17, y3 + 11), Vector2(x3 + 11, y3 + 18), Vector2(x3 + 5, y3 + 11)]), Color("fff4a8"))
	for sh in sim.shots:
		var x4: float = sh.x - sim.camera_x
		c.draw_circle(Vector2(x4 + 8.0, sh.y + 8.0), 8.0, Color("8a3a6a"))
		c.draw_circle(Vector2(x4 + 8.0, sh.y + 8.0), 4.0, Color("f0a0d0"))
	_draw_round2(c, sim)


## The three new enemies, drawn from primitives (the approved sprites are only for the originals).
## A big dreamy marshmallow pad: squashes when bounced on, wobbles back, with a sleepy face.
func _marshmallow(c: CanvasItem, cx: float, base_y: float, sq: float, t: float) -> void:
	if _has("marshmallow"):
		var ms: TileSheet = S["marshmallow"]
		var f := 0
		if sq > 0.6:
			f = 1
		elif sq > 0.0:
			f = 3 + int(floor((1.0 - sq) * 3.99))
		ms.draw_at(c, f, cx, base_y + 2.0)
		return
	var wob := sin(t * 2.0) * 0.02
	var sy := 1.0 - 0.46 * sq + (0.14 * sin(sq * 9.0) * sq if sq > 0.0 else wob)
	var sx := 1.0 + 0.30 * sq
	var rw := 58.0 * sx
	var rh := 40.0 * sy
	var pts := PackedVector2Array()
	for k in 25:
		var a := PI + PI * float(k) / 24.0
		pts.append(Vector2(cx + cos(a) * rw, base_y + sin(a) * rh * 1.15))
	pts.append(Vector2(cx + rw, base_y))
	pts.append(Vector2(cx - rw, base_y))
	c.draw_texture_rect(glow, Rect2(cx - 90.0, base_y - 70.0, 180.0, 100.0), false, Color(1.0, 0.75, 0.9, 0.32))
	c.draw_colored_polygon(pts, Color("ffd9ec"))
	var hl := PackedVector2Array()
	for k in 13:
		var a2 := PI + PI * float(k) / 12.0
		hl.append(Vector2(cx - 10.0 + cos(a2) * rw * 0.6, base_y - 4.0 + sin(a2) * rh * 0.8))
	c.draw_colored_polygon(hl, Color("fff0f7"))
	c.draw_rect(Rect2(cx - rw, base_y - 3.0, rw * 2.0, 3.0), Color("e9a8c8"))
	var ey := base_y - rh * 0.55
	c.draw_arc(Vector2(cx - 15.0, ey), 5.0, 0.2, PI - 0.2, 8, Color("8a5a74"), 2.0)
	c.draw_arc(Vector2(cx + 15.0, ey), 5.0, 0.2, PI - 0.2, 8, Color("8a5a74"), 2.0)
	c.draw_circle(Vector2(cx - 26.0, ey + 8.0), 5.0, Color(1.0, 0.6, 0.7, 0.55))
	c.draw_circle(Vector2(cx + 26.0, ey + 8.0), 5.0, Color(1.0, 0.6, 0.7, 0.55))
	if sq > 0.0:
		for k in 5:
			var ang := -PI * (0.15 + 0.17 * k)
			var r := 30.0 + (1.0 - sq) * 60.0
			c.draw_circle(Vector2(cx + cos(ang) * r * 1.4, base_y - 20.0 + sin(ang) * r), 3.0 * sq + 1.0, Color(1, 0.95, 0.7, sq))


## Checkpoint: a floating dream orb with a cloud swirl inside. Dim and pearly until touched, then warm gold; touching it plays a ~0.5 s burst.
## (cx, cy) is the orb centre. Sheet "dream_orb" (cell 64x64, 6 columns: row 0 idle, row 1 lit, row 2 burst; pivot 32,32) is used when it loads.
func _orb(c: CanvasItem, cx: float, cy: float, lit: bool, t: float, idx: int, burst_t: float) -> void:
	var bob := sin(t * 1.9 + idx * 1.3) * 5.0
	var y := roundf(cy + bob)
	var burst := clampf(1.0 - burst_t / LevelSim.ORB_BURST, 0.0, 1.0) if burst_t > 0.0 else -1.0
	if _has("dream_orb"):
		var os: TileSheet = S["dream_orb"]
		if lit:
			c.draw_texture_rect(glow, Rect2(cx - 90.0, y - 90.0, 180.0, 180.0), false, Color(1.0, 0.78, 0.35, 0.40 + 0.1 * sin(t * 6.0 + idx)))
		var row := 0
		var f := int(floor(t * maxf(os.fps, 8.0) + idx)) % 6
		if burst >= 0.0:
			row = 2
			f = mini(5, int(burst * 6.0))
		elif lit:
			row = 1
		os.draw_at(c, row * 6 + f, cx, y)
		return
	var warm := Color(1.0, 0.80, 0.38) if lit else Color(0.68, 0.80, 0.96)
	var core := Color(1.0, 0.96, 0.78) if lit else Color(0.90, 0.95, 1.0)
	var pulse := 0.5 + 0.5 * sin(t * (6.0 if lit else 2.4) + idx)
	c.draw_texture_rect(glow, Rect2(cx - 78.0, y - 78.0, 156.0, 156.0), false, Color(warm.r, warm.g, warm.b, (0.55 if lit else 0.28) + 0.12 * pulse))
	c.draw_circle(Vector2(cx, y), 21.0, Color(warm.r, warm.g, warm.b, 0.55))
	c.draw_circle(Vector2(cx, y), 17.0, Color(core.r, core.g, core.b, 0.80))
	for k in 3:  # a cloud swirl: three puffs orbiting inside the orb
		var a := t * (1.3 if lit else 0.8) + k * TAU / 3.0 + idx
		var r := 8.0 + 2.0 * sin(t * 2.0 + k)
		var pc := Vector2(cx + cos(a) * r, y + sin(a) * r * 0.7)
		c.draw_circle(pc, 6.0, Color(1, 1, 1, 0.70))
		c.draw_circle(pc + Vector2(4.0, 1.0), 4.5, Color(1, 1, 1, 0.55))
	c.draw_arc(Vector2(cx, y), 14.0, t * 2.0, t * 2.0 + 3.6, 16, Color(warm.r, warm.g, warm.b, 0.9), 2.0)
	c.draw_circle(Vector2(cx - 7.0, y - 8.0), 4.0, Color(1, 1, 1, 0.85))
	if lit:
		for k in 3:
			var ph := fposmod(t * 0.7 + k * 0.33 + idx * 0.1, 1.0)
			c.draw_circle(Vector2(cx + sin(ph * 6.0 + k * 2.0) * 14.0, y - 22.0 - ph * 46.0), 2.2, Color(1.0, 0.92, 0.55, 1.0 - ph))
	if burst >= 0.0:
		var a2 := 1.0 - burst
		c.draw_circle(Vector2(cx, y), 20.0 + burst * 46.0, Color(1.0, 0.95, 0.7, 0.45 * a2))
		c.draw_arc(Vector2(cx, y), 24.0 + burst * 80.0, 0.0, TAU, 40, Color(1.0, 0.85, 0.4, a2), 4.0 * a2 + 1.0)
		for k in 10:
			var ang := TAU * float(k) / 10.0 + 0.3
			var d0 := 18.0 + burst * 30.0
			var d1 := 28.0 + burst * 70.0
			c.draw_line(Vector2(cx + cos(ang) * d0, y + sin(ang) * d0), Vector2(cx + cos(ang) * d1, y + sin(ang) * d1), Color(1.0, 0.95, 0.7, a2), 3.0)


## Sky Skyway cloud platform (one-way): the top edge is the standing surface.
func _cloud(c: CanvasItem, x: float, p: LevelSim.LPlat, t: float) -> void:
	var w := p.w
	c.draw_texture_rect(glow, Rect2(x - 14.0, p.y - 6.0, w + 28.0, 46.0), false, Color(0.80, 0.92, 1.0, 0.22))
	c.draw_rect(Rect2(x + 8.0, p.y + 8.0, w - 16.0, 10.0), Color(0.78, 0.86, 0.96))
	var n := maxi(2, int(w / 36.0))
	for i in n:
		var u := (float(i) + 0.5) / float(n)
		var r := 10.0 + float((i * 7 + int(p.x)) % 4)
		var cx := x + 8.0 + u * (w - 16.0)
		c.draw_circle(Vector2(cx, p.y + r + 1.0), r, Color(0.97, 0.99, 1.0))
		c.draw_circle(Vector2(cx + 3.0, p.y + r + 7.0), r * 0.8, Color(0.84, 0.91, 0.98))
	c.draw_rect(Rect2(x + 6.0, p.y + 2.0, w - 12.0, 8.0), Color(0.99, 1.0, 1.0))
	var sp := fposmod(t * 0.35 + p.x * 0.01, 1.0)
	c.draw_circle(Vector2(x + 10.0 + sp * (w - 20.0), p.y + 2.0), 1.6, Color(1.0, 0.95, 0.7, 0.9 * sin(sp * PI)))


## A beanstalk leaf (one-way platform) that pops out when its segment has grown.
func _leaf_plat(c: CanvasItem, x: float, p: LevelSim.LPlat, sim: LevelSim) -> void:
	if _has("beanstalk"):
		return  # the tiled stalk sheet draws its own leaves (see _stalk_stem)
	var sc := clampf((sim.stalk_grow_t - sim.leaf_threshold(p)) / 0.3 + 1.0, 0.0, 1.0)
	sc = 1.0 - pow(1.0 - sc, 3.0)
	var dir := -1.0 if p.x + p.w * 0.5 < sim.stalk_x else 1.0
	var bx := x + p.w + 5.0 if dir < 0.0 else x - 5.0   # the stem centre
	var pts := PackedVector2Array()
	for uv in [[0.0, 7.0], [0.35, 0.0], [0.8, 1.0], [1.0, 6.0], [0.78, 13.0], [0.35, 14.0]]:
		pts.append(Vector2(bx + dir * (uv[0] * (p.w + 5.0)) * sc, p.y + 7.0 + (uv[1] - 7.0) * sc))
	c.draw_colored_polygon(pts, Color("4f9a4a"))
	c.draw_polyline(PackedVector2Array([pts[1], pts[2], pts[3]]), Color("b9dc6c"), 2.0)
	c.draw_line(Vector2(bx, p.y + 7.0), Vector2(bx + dir * (p.w + 2.0) * sc, p.y + 6.0 * sc + 1.0), Color("2f6e34"), 2.0)
	c.draw_texture_rect(glow, Rect2(x - 8.0, p.y - 10.0, p.w + 16.0, 30.0), false, Color(0.6, 1.0, 0.5, 0.14 * sc))


## The stem, growing up from the pool as grow_t advances (drawn under the leaves).
func _stalk_stem(c: CanvasItem, sim: LevelSim) -> void:
	if not sim.stalk_planted or sim.leaf_count == 0:
		return
	var sx := _x(sim, sim.stalk_x)
	if sx < -120.0 or sx > W + 120.0:
		return
	var top_y := 1e9
	for l in sim.lplats:
		if l.kind == "leaf":
			top_y = minf(top_y, l.y)
	var base := float(sim.pool["y"])
	var frac := clampf(sim.stalk_grow_t / LevelSim.GROW_TIME, 0.0, 1.0)
	var hgt := (base - top_y + 40.0) * (1.0 - pow(1.0 - frac, 2.0))
	if _has("beanstalk"):
		var bs: TileSheet = S["beanstalk"]
		var done := sim.stalk_done()
		for l in sim.lplats:
			if l.kind != "leaf" or not l.in_world:
				continue
			var stage := 3 if done else clampi(int((sim.stalk_grow_t - sim.leaf_threshold(l)) / 0.3 * 4.0 + 3.0), 0, 3)
			var fr := 4 + int(floor(_wt * maxf(bs.fps, 6.0) + l.idx)) % 4 if done else stage
			var flip: bool = l.idx % 2 == 1
			bs.draw_tl(c, fr, sx - 48.0, l.y - 58.0) if not flip else _draw_flipped(c, bs, fr, sx - 48.0, l.y - 58.0)
		c.draw_line(Vector2(sx, base), Vector2(sx, base - hgt), Color("3f8a3c"), 8.0)
		return
	var pts := PackedVector2Array()
	var y := base
	while y > base - hgt:
		pts.append(Vector2(sx + sin(y * 0.03 + _wt * 1.2) * 2.0 * minf(1.0, (base - y) / 200.0), y))
		y -= 10.0
	pts.append(Vector2(sx, base - hgt))
	if pts.size() >= 2:
		c.draw_polyline(pts, Color("2f6e34"), 12.0)
		c.draw_polyline(pts, Color("4f9a4a"), 9.0)
		var hl := PackedVector2Array()
		for q in pts:
			hl.append(q + Vector2(-2.0, 0.0))
		c.draw_polyline(hl, Color("8fd06a"), 2.5)
	if frac < 1.0:
		c.draw_texture_rect(glow, Rect2(sx - 30.0, base - hgt - 30.0, 60.0, 60.0), false, Color(0.7, 1.0, 0.6, 0.6))


func _draw_flipped(c: CanvasItem, sh: TileSheet, i: int, x: float, y: float) -> void:
	c.draw_texture_rect_region(sh.tex, Rect2(roundf(x) + sh.cell.x, roundf(y), -sh.cell.x, sh.cell.y), sh.src(i))


## Round-2 props: Spring Pool, Keeper, sky beans, Heartblooms.
func _draw_round2(c: CanvasItem, sim: LevelSim) -> void:
	var t := sim.level_time
	if not sim.pool.is_empty():
		var px := _x(sim, float(sim.pool["x"]))
		if px < W + 60.0 and px + float(sim.pool["w"]) > -60.0:
			_pool(c, px, float(sim.pool["y"]), float(sim.pool["w"]), sim, t)
	if not sim.npc.is_empty():
		var nx := _x(sim, float(sim.npc["x"]))
		if nx > -80.0 and nx < W + 80.0:
			_keeper(c, nx, float(sim.npc["y"]), sim, t)
	for b in sim.beans:
		if b.taken:
			continue
		var bx: float = b.x - sim.camera_x
		if bx > W + 40.0 or bx < -60.0:
			continue
		_bean(c, bx + 11.0, b.y + 11.0 + sin(t * 2.2 + b.x) * 4.0, t, b.x)
	for h in sim.hearts:
		var hx: float = h.x - sim.camera_x
		if hx > W + 60.0 or hx < -80.0:
			continue
		_heartbloom(c, hx + 18.0, h.y + 40.0, t, h)


func _bean(c: CanvasItem, cx: float, cy: float, t: float, seedv: float) -> void:
	c.draw_texture_rect(glow, Rect2(cx - 34.0, cy - 34.0, 68.0, 68.0), false, Color(0.55, 0.95, 1.0, 0.50))
	if _has("sky_bean"):
		var sb: TileSheet = S["sky_bean"]
		sb.draw_at(c, sb.anim_index(t + seedv * 0.01), cx, roundf(cy))
		return
	var ang := sin(t * 1.6 + seedv) * 0.5 + 0.4
	var spin := absf(cos(t * 2.6 + seedv))  # a slow turn, thin when edge-on
	var pts := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		var rx := 7.0 * (0.35 + 0.65 * spin)
		var ry := 11.0
		var px := cos(a) * rx
		var py := sin(a) * ry + (2.0 * cos(a * 2.0))  # a slight kidney bend
		pts.append(Vector2(cx + px * cos(ang) - py * sin(ang), cy + px * sin(ang) + py * cos(ang)))
	c.draw_colored_polygon(pts, Color("3fc0c2"))
	var hl := PackedVector2Array()
	for k in 8:
		var a2 := TAU * float(k) / 8.0
		hl.append(Vector2(cx - 2.0 + cos(a2) * 2.5 * spin, cy - 4.0 + sin(a2) * 4.0))
	c.draw_colored_polygon(hl, Color(0.85, 1.0, 1.0, 0.8))
	c.draw_line(Vector2(cx, cy - 11.0), Vector2(cx + 3.0, cy - 16.0), Color("7bd36a"), 2.0)
	c.draw_circle(Vector2(cx + 4.0, cy - 16.0), 2.5, Color("a6e68a"))


func _heartbloom(c: CanvasItem, cx: float, base_y: float, t: float, h: LevelSim.Heart) -> void:
	if h.taken:
		if h.collect_t < 0.6:
			if _has("heartbloom"):
				var hb: TileSheet = S["heartbloom"]
				hb.draw_at(c, 4 + mini(5, int(h.collect_t / 0.6 * 6.0)), cx, base_y)
			else:  # a heart rising from the bud as it fades
				var p := h.collect_t / 0.6
				_heart(c, Vector2(cx, base_y - 28.0 - p * 44.0), 14.0 * (1.0 + p * 0.5), true, 1.0 - p)
				c.draw_arc(Vector2(cx, base_y - 26.0), 12.0 + p * 50.0, 0.0, TAU, 32, Color(1.0, 0.8, 0.85, 1.0 - p), 3.0)
		return
	c.draw_texture_rect(glow, Rect2(cx - 50.0, base_y - 76.0, 100.0, 100.0), false, Color(1.0, 0.82, 0.4, 0.45 + 0.12 * sin(t * 3.0)))
	if _has("heartbloom"):
		var hb2: TileSheet = S["heartbloom"]
		hb2.draw_at(c, hb2.anim_index(t, 0, 4), cx, base_y)
		return
	var open := 0.5 + 0.5 * sin(t * 1.4)  # a golden bud that slowly opens to show a heart
	var sway := sin(t * 1.7) * 2.0
	var top := Vector2(cx + sway, base_y - 26.0)
	c.draw_line(Vector2(cx, base_y), top, Color("3f8a40"), 3.0)
	_leaf(c, Vector2(cx, base_y - 8.0), -0.5, 14.0, Color("5bb35a"))
	_leaf(c, Vector2(cx, base_y - 12.0), PI + 0.5, 14.0, Color("4f9a4a"))
	var plen := 9.0 + 9.0 * open
	for k in 5:
		var a := -PI / 2.0 + (float(k) - 2.0) * (0.35 + 0.28 * open)
		c.draw_colored_polygon(PackedVector2Array([top + Vector2(-4, 2), top + Vector2(cos(a), sin(a)) * plen, top + Vector2(4, 2)]), Color("ffd15c"))
		c.draw_line(top, top + Vector2(cos(a), sin(a)) * plen, Color("fff0a5"), 1.5)
	_heart(c, top + Vector2(0.0, -2.0 - open * 3.0), 9.0 + 3.0 * open, true, 0.5 + 0.5 * sin(t * 5.0))


func _pool(c: CanvasItem, x: float, y: float, w: float, sim: LevelSim, t: float) -> void:
	var cx := x + w * 0.5
	var calling := sim.beans_collected >= LevelSim.BEANS_NEEDED and not sim.stalk_planted
	c.draw_texture_rect(glow, Rect2(x - 20.0, y - 40.0, w + 40.0, 70.0), false, Color(0.5, 0.95, 1.0, 0.20 + (0.18 + 0.12 * sin(t * 4.0) if calling else 0.0)))
	if _has("spring_pool"):
		var ps: TileSheet = S["spring_pool"]
		var f := ps.anim_index(t, 0, 4)
		if sim.stalk_planted and sim.stalk_grow_t < 1.0:
			f = 4 + int(sim.stalk_grow_t * 6.0) % 2
		c.draw_texture_rect_region(ps.tex, Rect2(roundf(cx) - 64.0, roundf(y) - 25.0, 128.0, 48.0), ps.src(f))
		return
	var ry := 15.0
	var pts := PackedVector2Array()
	for k in 28:
		var a := TAU * float(k) / 28.0
		pts.append(Vector2(cx + cos(a) * w * 0.5, y + 4.0 + sin(a) * ry))
	c.draw_colored_polygon(pts, Color("1f5f73"))
	var inner := PackedVector2Array()
	for k in 28:
		var a2 := TAU * float(k) / 28.0
		inner.append(Vector2(cx + cos(a2) * (w * 0.5 - 6.0), y + 3.0 + sin(a2) * (ry - 4.0)))
	c.draw_colored_polygon(inner, Color("3aa6c0"))
	for k in 3:  # ripples
		var ph := fposmod(t * 0.45 + k * 0.33, 1.0)
		var rr := ph * (w * 0.4)
		c.draw_arc(Vector2(cx + (k - 1) * 22.0, y + 3.0), rr, 0.0, TAU, 24, Color(0.85, 1.0, 1.0, (1.0 - ph) * 0.6), 2.0)
	for k in 14:  # rim stones
		var a3 := PI + PI * float(k) / 13.0
		c.draw_circle(Vector2(cx + cos(a3) * (w * 0.5 + 1.0), y + 4.0 + sin(a3) * (ry + 1.0)), 4.5, Color("6c8a78"))
	c.draw_arc(Vector2(cx, y + 3.0), w * 0.5 - 8.0, PI + 0.4, TAU - 0.4, 20, Color(1, 1, 1, 0.45), 2.0)
	if sim.stalk_planted and sim.stalk_grow_t < 1.5:
		for k in 6:
			var ph2 := fposmod(sim.stalk_grow_t * 1.6 + k * 0.17, 1.0)
			c.draw_circle(Vector2(cx + (k - 2.5) * 12.0, y - ph2 * 40.0), 3.0, Color(0.8, 0.97, 1.0, 1.0 - ph2))


## The Keeper: a small round mossy tortoise-gardener with a leaf hat. Faces the hero; bobs gently, and bounces while it talks.
func _keeper(c: CanvasItem, cx: float, feet: float, sim: LevelSim, t: float) -> void:
	var dir := 1.0 if sim.player.x + sim.player.w * 0.5 >= float(sim.npc["x"]) else -1.0
	var talking := sim.keeper_line() != ""
	if _has("keeper"):
		var ks: TileSheet = S["keeper"]
		ks.draw_at(c, ks.anim_index(t, 4, 4) if talking else ks.anim_index(t, 0, 4), cx, feet, Color.WHITE, dir < 0.0)
		return
	var bob := absf(sin(t * 9.0)) * -3.0 if talking else sin(t * 2.0) * 1.5
	var y0 := feet + bob
	c.draw_texture_rect(glow, Rect2(cx - 40.0, feet - 12.0, 80.0, 26.0), false, Color(0, 0.05, 0.03, 0.35))
	for sd in [-1.0, 1.0]:  # stubby feet
		c.draw_circle(Vector2(cx + sd * 14.0, feet - 4.0), 6.0, Color("7a8f4a"))
	# shell: a mossy dome with plate lines and tufts
	var shell := PackedVector2Array()
	for k in 21:
		var a := PI + PI * float(k) / 20.0
		shell.append(Vector2(cx - dir * 4.0 + cos(a) * 28.0, y0 - 8.0 + sin(a) * 26.0))
	c.draw_colored_polygon(shell, Color("56734a"))
	c.draw_polyline(shell, Color("2f4a30"), 2.0)
	for k in 3:
		c.draw_line(Vector2(cx - dir * 4.0 + (k - 1) * 14.0, y0 - 8.0), Vector2(cx - dir * 4.0 + (k - 1) * 9.0, y0 - 28.0), Color(0.18, 0.3, 0.2, 0.7), 2.0)
	c.draw_arc(Vector2(cx - dir * 4.0, y0 - 8.0), 17.0, PI + 0.3, TAU - 0.3, 12, Color(0.18, 0.3, 0.2, 0.7), 2.0)
	for k in 3:
		_leaf(c, Vector2(cx - dir * 14.0 + (k - 1) * 9.0, y0 - 30.0), -PI / 2.0 + (k - 1) * 0.5, 10.0, Color(0.45, 0.8, 0.4))
	# head, eyes, mouth
	var hp := Vector2(cx + dir * 25.0, y0 - 18.0)
	c.draw_circle(hp, 12.0, Color("a5b86a"))
	c.draw_circle(hp + Vector2(-dir * 2.0, 5.0), 8.0, Color("c9d68a"))
	var blink := 0.2 if fposmod(t * 0.6, 3.0) < 0.1 else 1.0
	c.draw_circle(hp + Vector2(dir * 4.0, -3.0), 3.4, Color(1, 1, 0.9))
	c.draw_circle(hp + Vector2(dir * 5.0, -3.0), 1.7 * blink, Color(0.1, 0.1, 0.05))
	if talking:
		c.draw_circle(hp + Vector2(dir * 8.0, 5.0), 2.5 + absf(sin(t * 12.0)) * 2.0, Color(0.45, 0.2, 0.2))
	else:
		c.draw_arc(hp + Vector2(dir * 7.0, 3.0), 4.0, 0.3, PI - 0.3, 8, Color(0.35, 0.3, 0.15), 1.5)
	# the big leaf hat, tilted back
	var hat := hp + Vector2(-dir * 2.0, -9.0)
	_leaf(c, hat, (-PI * 0.80 if dir > 0.0 else -PI * 0.20), 30.0, Color("4f9a4a"))
	_leaf(c, hat, (-PI * 0.45 if dir > 0.0 else -PI * 0.55), 24.0, Color("6fbf5a"))


## Wraps text to about `n` characters per line, breaking on spaces.
func wrap_text(s: String, n: int = 34) -> Array:
	var lines: Array = []
	var cur := ""
	for word in s.split(" "):
		if cur != "" and cur.length() + 1 + word.length() > n:
			lines.append(cur)
			cur = word
		else:
			cur = word if cur == "" else cur + " " + word
	if cur != "":
		lines.append(cur)
	return lines


## Speech bubble over the Keeper (fades with distance) and the "Need 3 sky beans" prompt near a dormant pool.
func draw_overlay(c: CanvasItem, sim: LevelSim) -> void:
	if not sim.npc.is_empty():
		var line := sim.keeper_line()
		if line != "":
			var a := clampf((LevelSim.KEEPER_RANGE - sim.keeper_distance()) / 60.0, 0.0, 1.0)
			var lines := wrap_text(line, 34)
			var tw := 0.0
			for l in lines:
				tw = maxf(tw, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
			var bw := tw + 40.0
			var bh := 26.0 + lines.size() * 22.0
			var nx := _x(sim, float(sim.npc["x"]))
			var bx := clampf(nx - bw * 0.5, 12.0, W - 12.0 - bw)
			var by := float(sim.npc["y"]) - 100.0 - bh
			frame(c, Rect2(bx, by, bw, bh), a)
			var tip := clampf(nx, bx + 20.0, bx + bw - 20.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(tip - 9.0, by + bh - 3.0), Vector2(tip + 9.0, by + bh - 3.0), Vector2(nx, by + bh + 16.0)]), Color(PANEL, PANEL.a * a))
			c.draw_polyline(PackedVector2Array([Vector2(tip - 9.0, by + bh - 1.0), Vector2(nx, by + bh + 16.0), Vector2(tip + 9.0, by + bh - 1.0)]), Color(GOLD, 0.85 * a), 2.0)
			_text(c, String(sim.npc.get("name", "Keeper")).to_upper(), Vector2(bx + 20.0, by + 18.0), 11, Color(GOLD, a))
			for i in lines.size():
				_text(c, lines[i], Vector2(bx + 20.0, by + 38.0 + i * 22.0), 16, Color(CREAM, a))
	if not sim.pool.is_empty() and not sim.stalk_planted and sim.beans_collected < LevelSim.BEANS_NEEDED:
		var pcx := float(sim.pool["x"]) + float(sim.pool["w"]) * 0.5
		var d := absf(sim.player.x + sim.player.w * 0.5 - pcx)
		if d < 300.0:
			var a2 := clampf((300.0 - d) / 80.0, 0.0, 1.0)
			var msg := "Need %d sky beans (%d/%d)" % [LevelSim.BEANS_NEEDED, sim.beans_collected, LevelSim.BEANS_NEEDED]
			var mw := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 36.0
			var mx := clampf(_x(sim, pcx) - mw * 0.5, 12.0, W - 12.0 - mw)
			frame(c, Rect2(mx, float(sim.pool["y"]) - 66.0, mw, 34.0), a2)
			_text(c, msg, Vector2(mx + 18.0, float(sim.pool["y"]) - 44.0), 16, Color(CREAM, a2))


func draw_extras(c: CanvasItem, sim: LevelSim) -> void:
	var t := sim.level_time
	for ee in sim.extras:
		var e: LevelSim.Extra = ee
		if not e.alive and e.death_time >= 0.6:
			continue
		var x := e.x - sim.camera_x
		if x > W + 80.0 or x < -120.0:
			continue
		var a := 1.0 if e.alive else clampf((0.6 - e.death_time) / 0.3, 0.0, 1.0)
		var flash := 0.5 if e.hurt > 0.0 else 0.0
		var cx := x + e.w / 2.0
		var bob := sin(t * 3.0 + e.x * 0.01)
		var blink := 0.15 if fposmod(t * 0.7 + e.x * 0.013, 3.0) < 0.12 else 1.0
		match e.t:
			"spitter":  # sporebloom: a purple mushroom that swells before it spits
				var swell := 1.0 + (0.16 if e.telegraph else 0.04 * bob)
				var body := Color("7a4f96").lerp(Color.WHITE, flash)
				var base := Vector2(cx, e.y + e.h)
				c.draw_colored_polygon(PackedVector2Array([base + Vector2(-13, 0), base + Vector2(13, 0), base + Vector2(8, -26), base + Vector2(-8, -26)]), Color("d9c7a8", a))
				var capc := base + Vector2(0, -30.0 - bob)
				c.draw_circle(capc, 24.0 * swell, Color(body, a))
				c.draw_rect(Rect2(capc.x - 24.0 * swell, capc.y, 48.0 * swell, 8.0), Color(0.18, 0.08, 0.26, a * 0.6))
				for k in 3:
					c.draw_circle(capc + Vector2(-12 + k * 12, -12 - (k % 2) * 4), 4.0, Color(1.0, 0.85, 0.95, a * 0.9))
				var eyes := capc + Vector2(e.dir * 6.0, 4.0)
				c.draw_circle(eyes + Vector2(-6, 0), 4.5, Color(1, 1, 0.9, a))
				c.draw_circle(eyes + Vector2(6, 0), 4.5, Color(1, 1, 0.9, a))
				c.draw_circle(eyes + Vector2(-6 + e.dir * 1.5, 0), 2.2 * blink, Color(0.1, 0.05, 0.15, a))
				c.draw_circle(eyes + Vector2(6 + e.dir * 1.5, 0), 2.2 * blink, Color(0.1, 0.05, 0.15, a))
				var mouth := capc + Vector2(e.dir * 22.0, 8.0)
				c.draw_circle(mouth, 5.0 + (6.0 if e.telegraph else 0.0), Color(0.95, 0.5, 0.85, a))
				if e.telegraph:
					c.draw_texture_rect(glow, Rect2(mouth.x - 32.0, mouth.y - 32.0, 64.0, 64.0), false, Color(1.0, 0.6, 0.9, 0.85))
			"diver":  # glimmer-bug: a teal bulb on a silk thread with fluttering wings
				if e.state == "hang" or e.state == "rise":
					c.draw_line(Vector2(cx, 0.0), Vector2(cx, e.y + 6.0), Color(0.85, 0.92, 0.8, 0.55), 2.0)
				var wob := sin(t * 8.0) * 3.0 if e.state == "tell" else 0.0
				var ctr := Vector2(cx + wob, e.y + 28.0)
				var flap := sin(t * 22.0) * 0.5 + 0.5
				for sd in [-1.0, 1.0]:
					c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(sd * 10, -4), ctr + Vector2(sd * (34.0 + flap * 8.0), -18.0 - flap * 8.0), ctr + Vector2(sd * 30, 6)]), Color(0.7, 1.0, 0.95, a * 0.45))
				var body2 := Color("2f8a70").lerp(Color.WHITE, flash)
				c.draw_texture_rect(glow, Rect2(ctr.x - 34, ctr.y - 34, 68, 68), false, Color(0.5, 1.0, 0.8, 0.35 * a))
				c.draw_circle(ctr, 21.0, Color(body2, a))
				c.draw_circle(ctr + Vector2(-6, -7), 7.0, Color(1, 1, 1, a * 0.25))
				c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-12, 14), ctr + Vector2(0, 34), ctr + Vector2(12, 14)]), Color(0.95, 0.88, 0.7, a))  # stinger
				var eye := Color(1.0, 0.4, 0.3, a) if e.state == "tell" or e.state == "drop" else Color(1, 1, 0.85, a)
				c.draw_circle(ctr + Vector2(-7, -2), 5.0, eye)
				c.draw_circle(ctr + Vector2(7, -2), 5.0, eye)
				c.draw_circle(ctr + Vector2(-7, -2), 2.0 * blink, Color(0.05, 0.1, 0.1, a))
				c.draw_circle(ctr + Vector2(7, -2), 2.0 * blink, Color(0.05, 0.1, 0.1, a))
			"pup":  # moss pup: round body, four stepping legs, floppy leaf ears, a plank shield held in front
				var body3 := Color("7f8f4f").lerp(Color.WHITE, flash)
				var gy := e.y + e.h
				var step := t * 10.0
				for k in 4:
					var lx := cx - 16.0 + k * 11.0
					var lift := maxf(0.0, sin(step + k * 1.6)) * 5.0
					c.draw_rect(Rect2(lx - 3.0, gy - 12.0 - lift, 6.0, 12.0), Color(0.36, 0.42, 0.24, a))
				c.draw_circle(Vector2(cx, gy - 26.0 + bob), 22.0, Color(body3, a))
				c.draw_rect(Rect2(cx - 22.0, gy - 26.0 + bob, 44.0, 12.0), Color(body3, a))
				for k in 3:  # a tuft of leaves on the back
					_leaf(c, Vector2(cx - e.dir * 10.0 + (k - 1) * 8.0, gy - 44.0 + bob), -PI / 2.0 + (k - 1) * 0.5, 16.0, Color(0.35, 0.75, 0.35, a))
				var hx := cx + e.dir * 10.0
				c.draw_circle(Vector2(hx, gy - 30.0 + bob), 3.5, Color(1, 1, 0.85, a))
				c.draw_circle(Vector2(hx + e.dir * 1.2, gy - 30.0 + bob), 1.6 * blink, Color(0.05, 0.1, 0.05, a))
				_leaf(c, Vector2(cx - e.dir * 4.0, gy - 40.0 + bob), PI / 2.0 + e.dir * 1.2, 14.0, Color(0.30, 0.55, 0.30, a))
				var sx := cx + e.dir * 26.0
				c.draw_rect(Rect2(sx - 7.0, gy - 46.0, 14.0, 42.0), Color(0.62, 0.45, 0.26, a))
				for k in 3:
					c.draw_line(Vector2(sx - 7.0, gy - 40.0 + k * 13.0), Vector2(sx + 7.0, gy - 40.0 + k * 13.0), Color(0.35, 0.24, 0.12, a), 2.0)
				c.draw_rect(Rect2(sx - 7.0, gy - 46.0, 14.0, 42.0), Color(0.25, 0.17, 0.08, a), false, 2.0)


func draw_foreground(c: CanvasItem, sim: LevelSim) -> void:
	var cam := sim.camera_x
	var t := sim.level_time
	# low foreground grass tufts at the bottom edge
	for i in 18:
		var gx := fposmod(i * 150.0 - cam * 1.3, W + 300.0) - 150.0
		for j in 5:
			var gh := 20.0 + fmod(i * 29.0 + j * 13.0, 22.0)
			var sway := sin(t * 1.8 + i + j) * 4.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(gx + j * 7.0, H + 2.0), Vector2(gx + j * 7.0 + 3.0 + sway, H - gh), Vector2(gx + j * 7.0 + 8.0, H + 2.0)]),
				Color(0.08 + j * 0.02, 0.28 + j * 0.03, 0.14, 0.7))
	# vignette
	c.draw_texture_rect(glow, Rect2(-300, -200, W + 600.0, H + 400.0), false, Color(0, 0, 0, 0.0))


# ------------------------------------------------------------------ HUD and menus (drawn in code)

const GOLD := Color("ffd15c")
const CREAM := Color("fff0c2")
const PANEL := Color(0.02, 0.10, 0.10, 0.82)

var heart_flash := 0.0
var heal_flash := 0.0
var _hud_hearts := 0
var _last_hp := -1
var ui_t := 0.0


func _chamfer(r: Rect2, k: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(r.position.x + k, r.position.y), Vector2(r.end.x - k, r.position.y), Vector2(r.end.x, r.position.y + k),
		Vector2(r.end.x, r.end.y - k), Vector2(r.end.x - k, r.end.y), Vector2(r.position.x + k, r.end.y),
		Vector2(r.position.x, r.end.y - k), Vector2(r.position.x, r.position.y + k)])


func _leaf(c: CanvasItem, p: Vector2, ang: float, size: float, col: Color) -> void:
	var d := Vector2(cos(ang), sin(ang))
	var n := Vector2(-d.y, d.x)
	c.draw_colored_polygon(PackedVector2Array([p, p + d * size * 0.5 + n * size * 0.28, p + d * size, p + d * size * 0.5 - n * size * 0.28]), col)


## Carved-leaf panel: dark glass body, gold double border, chamfered corners with a small leaf at each corner.
func frame(c: CanvasItem, r: Rect2, alpha: float = 1.0) -> void:
	if _has("frame"):
		S["frame"].draw_nine(c, r, Color(1, 1, 1, alpha))
		return
	var pts := _chamfer(r, 10.0)
	c.draw_colored_polygon(pts, Color(PANEL, PANEL.a * alpha))
	c.draw_colored_polygon(_chamfer(Rect2(r.position.x + 3, r.position.y + 3, r.size.x - 6, 12.0), 6.0), Color(1, 1, 1, 0.05 * alpha))
	var edge := pts.duplicate()
	edge.append(pts[0])
	c.draw_polyline(edge, Color(GOLD, 0.85 * alpha), 2.0)
	var inner := _chamfer(Rect2(r.position.x + 5, r.position.y + 5, r.size.x - 10, r.size.y - 10), 7.0)
	inner.append(inner[0])
	c.draw_polyline(inner, Color(0.45, 0.75, 0.45, 0.35 * alpha), 1.0)
	var leaf := Color(0.45, 0.80, 0.45, 0.9 * alpha)
	_leaf(c, r.position + Vector2(6, 6), 0.8, 14.0, leaf)
	_leaf(c, Vector2(r.end.x - 6, r.position.y + 6), PI - 0.8, 14.0, leaf)
	_leaf(c, Vector2(r.position.x + 6, r.end.y - 6), -0.8, 14.0, leaf)
	_leaf(c, Vector2(r.end.x - 6, r.end.y - 6), PI + 0.8, 14.0, leaf)


func _heart(c: CanvasItem, p: Vector2, sz: float, full: bool, pulse: float) -> void:
	if _has("heart"):
		S["heart"].draw_at(c, 0 if full else 1, p.x, p.y + sz * 0.1)
		return
	var s := sz * (1.0 + 0.12 * pulse)
	var col := Color("ff5a6e") if full else Color("3a2f33")
	if full:
		c.draw_texture_rect(glow, Rect2(p.x - s * 1.2, p.y - s * 1.1, s * 2.4, s * 2.4), false, Color(1.0, 0.3, 0.4, 0.35 + 0.35 * pulse))
	c.draw_circle(p + Vector2(-s * 0.32, -s * 0.12), s * 0.38, col)
	c.draw_circle(p + Vector2(s * 0.32, -s * 0.12), s * 0.38, col)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.68, 0.0), p + Vector2(s * 0.68, 0.0), p + Vector2(0, s * 0.78)]), col)
	if full:
		c.draw_circle(p + Vector2(-s * 0.4, -s * 0.22), s * 0.12, Color(1, 1, 1, 0.7))
	else:
		c.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.68, 0.0), p + Vector2(0, s * 0.78), p + Vector2(s * 0.68, 0.0)]), Color(0.6, 0.5, 0.55, 0.5), 1.5)


func _seed_icon(c: CanvasItem, p: Vector2, t: float) -> void:
	if _has("seed_icon"):
		var si: TileSheet = S["seed_icon"]
		si.draw_at(c, si.anim_index(t), p.x, p.y)
		return
	c.draw_texture_rect(glow, Rect2(p.x - 20, p.y - 20, 40, 40), false, Color(1.0, 0.85, 0.35, 0.45 + 0.2 * sin(t * 3.0)))
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -11), p + Vector2(8, 0), p + Vector2(0, 11), p + Vector2(-8, 0)]), GOLD)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -11), p + Vector2(8, 0), p + Vector2(0, 0)]), Color("fff3b0"))


func _text(c: CanvasItem, s: String, pos: Vector2, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	c.draw_string(font, pos + Vector2(1.5, 1.5), s, align, width, size, Color(0, 0, 0, col.a * 0.6))
	c.draw_string(font, pos, s, align, width, size, col)


func draw_hud(c: CanvasItem, sim: LevelSim) -> void:
	var p := sim.player
	ui_t += 1.0 / 60.0
	if _last_hp >= 0 and p.health < _last_hp:
		heart_flash = 1.0
	_last_hp = p.health
	heart_flash = maxf(0.0, heart_flash - 1.0 / 30.0)
	if sim.hearts_collected > _hud_hearts:
		heal_flash = 1.0
	_hud_hearts = sim.hearts_collected
	heal_flash = maxf(0.0, heal_flash - 1.0 / 40.0)
	# health + dash panel
	var hw := 40.0 + p.max_health * 36.0 + 80.0
	frame(c, Rect2(20, 18, hw, 84))
	_text(c, "LOGAN", Vector2(40, 44), 18, CREAM)
	var low := p.health <= 1
	if heal_flash > 0.0:  # a Heartbloom was taken: the panel glows and the newest heart pops
		c.draw_texture_rect(glow, Rect2(10, 8, hw + 20.0, 104), false, Color(1.0, 0.5, 0.6, 0.55 * heal_flash))
	for i in p.max_health:
		var pulse := heal_flash if (i == p.health - 1 and heal_flash > 0.0) else heart_flash if i == p.health else (0.5 + 0.5 * sin(ui_t * 7.0) if (low and i < p.health) else 0.0)
		_heart(c, Vector2(52 + i * 36, 72), 17.0, i < p.health, pulse)
	# dash ring
	var rc := Vector2(20 + hw - 44, 60)
	c.draw_circle(rc, 22.0, Color(0, 0, 0, 0.45))
	if p.has_spark:
		var ready := p.dash_cooldown <= 0.0
		var frac := 1.0 - clampf(p.dash_cooldown / 0.65, 0.0, 1.0)
		c.draw_arc(rc, 19.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 32, Color("fff0a5") if ready else Color("7fb0a8"), 4.0)
		if ready:
			c.draw_texture_rect(glow, Rect2(rc.x - 30, rc.y - 30, 60, 60), false, Color(1.0, 0.9, 0.45, 0.4 + 0.2 * sin(ui_t * 4.0)))
		c.draw_colored_polygon(PackedVector2Array([rc + Vector2(-3, -11), rc + Vector2(8, -1), rc + Vector2(1, -1), rc + Vector2(4, 11), rc + Vector2(-8, 1), rc + Vector2(-1, 1)]), Color("fff0a5") if ready else Color("9fc4bc"))
	else:
		c.draw_arc(rc, 19.0, 0.0, TAU, 32, Color(0.35, 0.40, 0.40), 3.0)
		_text(c, "?", rc + Vector2(-5, 7), 20, Color(0.5, 0.55, 0.55))
	# objective chip under the panel
	var obj := "Find the Hero Spark"
	if p.has_spark:
		obj = "Defeat the Mossback Guardian" if sim.boss_awake else "Dash on - reach the ancient gate"
	_text(c, obj, Vector2(30, 126), 16, Color(GOLD, 0.95))
	# seeds, top right under the pause button
	var total := sim.seeds.size()
	frame(c, Rect2(W - 214, 58, 194, 40))
	_seed_icon(c, Vector2(W - 190, 78), ui_t)
	_text(c, "%d / %d" % [sim.seeds_collected, total], Vector2(W - 168, 85), 20, CREAM)
	_text(c, "SEEDS", Vector2(W - 100, 84), 12, Color(0.75, 0.85, 0.7))
	frame(c, Rect2(W - 214, 102, 194, 34))  # sky beans
	c.draw_circle(Vector2(W - 190, 119), 7.0, Color("3fc0c2"))
	c.draw_circle(Vector2(W - 192, 116), 2.5, Color(0.9, 1, 1, 0.85))
	_text(c, "Sky beans %d/%d" % [sim.beans_collected, LevelSim.BEANS_NEEDED], Vector2(W - 174, 125), 16, CREAM)
	_progress_path(c, sim)
	# boss plate
	if sim.boss_awake and sim.boss.alive:
		var bw := 520.0
		var bx := W * 0.5 - bw * 0.5
		frame(c, Rect2(bx, 84, bw, 52))
		_text(c, "MOSSBACK GUARDIAN", Vector2(bx, 106), 15, CREAM, HORIZONTAL_ALIGNMENT_CENTER, bw)
		c.draw_rect(Rect2(bx + 22, 114, bw - 44, 11), Color(0.08, 0.12, 0.10))
		var fr := float(sim.boss.health) / float(sim.boss.max_health)
		c.draw_rect(Rect2(bx + 22, 114, (bw - 44) * fr, 11), Color("9fd45a"))
		c.draw_rect(Rect2(bx + 22, 114, (bw - 44) * fr, 4), Color("d8f08a"))
	# zone banner: slides in, gold flourish lines either side
	if banner_t < 3.6 and banner_zone != "":
		var a := clampf(minf(banner_t / 0.5, (3.6 - banner_t) / 0.8), 0.0, 1.0)
		var slide := (1.0 - clampf(banner_t / 0.5, 0.0, 1.0)) * 40.0
		_text(c, "ZONE", Vector2(0, 168 - slide), 14, Color(0.75, 0.9, 0.7, a), HORIZONTAL_ALIGNMENT_CENTER, W)
		_text(c, banner_zone.to_upper(), Vector2(0, 214 - slide), 50, Color(1.0, 0.95, 0.78, a), HORIZONTAL_ALIGNMENT_CENTER, W)
		var lw := 160.0 * a
		c.draw_line(Vector2(W * 0.5 - 40 - lw, 196 - slide), Vector2(W * 0.5 - 40, 196 - slide), Color(GOLD, a * 0.0), 2.0)
		c.draw_line(Vector2(W * 0.5 - 150 - lw, 232 - slide), Vector2(W * 0.5 - 20, 232 - slide), Color(GOLD, a), 2.0)
		c.draw_line(Vector2(W * 0.5 + 20, 232 - slide), Vector2(W * 0.5 + 150 + lw, 232 - slide), Color(GOLD, a), 2.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(W * 0.5, 224 - slide), Vector2(W * 0.5 + 8, 232 - slide), Vector2(W * 0.5, 240 - slide), Vector2(W * 0.5 - 8, 232 - slide)]), Color(GOLD, a))
	if toast_t < 1.6:
		var a2 := clampf((1.6 - toast_t) / 0.6, 0.0, 1.0)
		_text(c, toast, Vector2(0, 275.0 - (1.0 - a2) * 10.0), 22, Color(1.0, 0.86, 0.4, a2), HORIZONTAL_ALIGNMENT_CENTER, W)
	if sim.paused:
		c.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.08, 0.07, 0.72))
		frame(c, Rect2(W * 0.5 - 230, H * 0.5 - 90, 460, 170))
		_text(c, "QUEST PAUSED", Vector2(0, H * 0.5 - 20), 48, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
		_text(c, "Press Escape to continue", Vector2(0, H * 0.5 + 30), 20, CREAM, HORIZONTAL_ALIGNMENT_CENTER, W)


## A mini map of the whole level: zones as segments, checkpoints as lanterns, Logan as a glowing diamond.
func _progress_path(c: CanvasItem, sim: LevelSim) -> void:
	var x0 := 400.0
	var x1 := W - 240.0
	var y := 36.0
	frame(c, Rect2(x0 - 22, 14, x1 - x0 + 44, 44))
	c.draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.25, 0.35, 0.30), 4.0)
	var pct := clampf(sim.player.x / sim.world_width, 0.0, 1.0)
	c.draw_line(Vector2(x0, y), Vector2(x0 + (x1 - x0) * pct, y), GOLD, 4.0)
	for z in sim.zones:
		var zx := x0 + (x1 - x0) * float(z["x0"]) / sim.world_width
		c.draw_line(Vector2(zx, y - 7), Vector2(zx, y + 7), Color(0.75, 0.9, 0.7, 0.8), 2.0)
	for i in sim.checkpoints.size():
		var cx := x0 + (x1 - x0) * float(sim.checkpoints[i]["x"]) / sim.world_width
		var lit: bool = bool(sim.checkpoints[i]["lit"])
		c.draw_circle(Vector2(cx, y), 4.0, Color("ffb347") if lit else Color(0.35, 0.40, 0.38))
		if lit:
			c.draw_texture_rect(glow, Rect2(cx - 9, y - 9, 18, 18), false, Color(1.0, 0.7, 0.3, 0.6))
	var px := x0 + (x1 - x0) * pct
	c.draw_texture_rect(glow, Rect2(px - 16, y - 16, 32, 32), false, Color(1.0, 0.9, 0.5, 0.7))
	c.draw_colored_polygon(PackedVector2Array([Vector2(px, y - 8), Vector2(px + 6, y), Vector2(px, y + 8), Vector2(px - 6, y)]), Color.WHITE)


## Title, result and other full-screen panels for the new level.
func draw_panel(c: CanvasItem, kicker: String, title: String, body: String, button: String, extra: String) -> void:
	ui_t += 1.0 / 60.0
	c.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.09, 0.08, 0.74))
	for i in 18:  # drifting golden motes
		var mx := fposmod(i * 97.0 + ui_t * (10.0 + i % 5 * 4.0), W)
		var my := fposmod(i * 173.0 - ui_t * (14.0 + i % 4 * 6.0), H)
		c.draw_texture_rect(glow, Rect2(mx - 8, my - 8, 16, 16), false, Color(1.0, 0.88, 0.5, 0.35 + 0.25 * sin(ui_t * 2.0 + i)))
	frame(c, Rect2(W * 0.5 - 430, 150, 860, 400))
	_text(c, kicker.to_upper(), Vector2(0, 200), 20, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
	_text(c, title, Vector2(0, 280), 68, CREAM, HORIZONTAL_ALIGNMENT_CENTER, W)
	var lines := body.split("\n")
	for i in lines.size():
		_text(c, lines[i], Vector2(0, 340 + i * 28), 19, Color("e6efd0"), HORIZONTAL_ALIGNMENT_CENTER, W)
	var bob := sin(ui_t * 3.0) * 2.0
	var br := Rect2(W * 0.5 - 170, 432 + bob, 340, 56)
	c.draw_texture_rect(glow, Rect2(br.position.x - 40, br.position.y - 30, br.size.x + 80, br.size.y + 60), false, Color(1.0, 0.8, 0.35, 0.35 + 0.15 * sin(ui_t * 3.0)))
	c.draw_colored_polygon(_chamfer(br, 12.0), GOLD)
	c.draw_colored_polygon(_chamfer(Rect2(br.position.x, br.position.y, br.size.x, 22.0), 12.0), Color(1, 1, 1, 0.18))
	_text(c, button, Vector2(br.position.x, br.position.y + 37), 24, Color("1b2b24"), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
	if extra != "":
		_text(c, extra, Vector2(0, 520), 15, Color("c8d6b3"), HORIZONTAL_ALIGNMENT_CENTER, W)
