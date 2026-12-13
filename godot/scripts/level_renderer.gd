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
var _last_zone := ""
var _last_cp := -1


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


func update(sim: LevelSim, dt: float) -> void:
	banner_t += dt
	toast_t += dt
	var z := sim.zone_at(sim.player.x)
	if not z.is_empty() and z["name"] != _last_zone:
		_last_zone = z["name"]
		banner_zone = z["name"]
		banner_t = 0.0
	if sim.cp_index != _last_cp:
		if sim.cp_index >= 0 and _last_cp >= 0:
			toast = "Checkpoint"
			toast_t = 0.0
		_last_cp = sim.cp_index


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
	# depth layers (far to near), each a flat silhouette whose tint gets darker towards the camera
	for p in peaks:
		var x: float = p["x"] - cam * 0.08
		x = fposmod(x, 60 * 520.0) - 400.0
		if x > W or x + p["w"] < 0.0:
			continue
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, 470), Vector2(x + p["w"] * 0.5, 470 - p["h"]), Vector2(x + p["w"], 470)]),
			Color(0.12, 0.30, 0.31, 0.18).lerp(Color(g.r, g.g, g.b, 0.18), 0.25))
	for r in ruins:
		var x2: float = r["x"] - cam * 0.22
		x2 = fposmod(x2, 70 * 470.0) - 300.0
		if x2 > W or x2 + r["w"] < 0.0:
			continue
		var col := Color(0.07, 0.21, 0.20, 0.16).lerp(Color(g.r, g.g, g.b, 0.16), 0.25)
		c.draw_rect(Rect2(x2, 560 - r["h"], r["w"], r["h"] + 80), col)
		if r["arch"]:
			c.draw_circle(Vector2(x2 + r["w"] * 0.5, 600), r["w"] * 0.25, Color(0.03, 0.12, 0.12, 0.75))
			c.draw_rect(Rect2(x2 + r["w"] * 0.25, 600, r["w"] * 0.5, 60), Color(0.03, 0.12, 0.12, 0.75))
	# light shafts
	for i in 7:
		var lx := fposmod(i * 410.0 - cam * 0.30 + sin(t * 0.2 + i) * 20.0, W + 400.0) - 200.0
		var a := 0.045 + 0.02 * sin(t * 0.5 + i * 1.7)
		c.draw_colored_polygon(PackedVector2Array([Vector2(lx, 0), Vector2(lx + 90, 0), Vector2(lx + 330, 680), Vector2(lx + 170, 680)]), Color(1.0, 0.93, 0.60, a))
	for tr in trees:
		var x3: float = tr["x"] - cam * 0.42
		x3 = fposmod(x3, 90 * 330.0) - 200.0
		if x3 > W or x3 + tr["w"] + 120.0 < 0.0:
			continue
		var top: float = 640.0 - tr["h"]
		var col2 := Color(0.04, 0.16, 0.13, 0.34).lerp(Color(g.r, g.g, g.b, 0.34), 0.2)
		c.draw_rect(Rect2(x3, top, tr["w"] * 0.6, tr["h"]), col2)  # thin trunks only; the canopy is the foreground foliage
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
	var t := sim.level_time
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
	if sim.gate != null:
		_vines(c, _x(sim, sim.gate.x), sim.gate.w, t)


func _stone(c: CanvasItem, x: float, y: float, w: float, h: float, moss: bool) -> void:
	c.draw_rect(Rect2(x, y, w, h), Color("263c32"))
	c.draw_rect(Rect2(x, y + h * 0.5, w, h * 0.5), Color("1d3029"))
	if h > 30.0:
		var by := y + 14.0
		while by < y + h:
			c.draw_rect(Rect2(x, by, w, 1.5), Color(0.02, 0.09, 0.08, 0.35))
			var bx := x + 22.0 + fmod(by * 3.1, 40.0)
			while bx < x + w:
				c.draw_rect(Rect2(bx, by, 1.5, 28.0), Color(0.02, 0.09, 0.08, 0.30))
				bx += 62.0
			by += 28.0
	else:
		var sx := x + 14.0
		while sx < x + w:
			c.draw_rect(Rect2(sx, y + 6.0, 1.5, h - 8.0), Color(0.02, 0.09, 0.08, 0.30))
			sx += 46.0
	if moss:
		c.draw_rect(Rect2(x, y, w, minf(10.0, h)), Color("657d45"))
		c.draw_rect(Rect2(x, y, w, 3.0), Color("86a54f"))
		var gx := x + 5.0
		while gx < x + w:
			c.draw_rect(Rect2(gx, y - 3.0 - fmod(gx / 18.0, 2.0) * 2.0, 8, 5), Color("9ebc55"))
			gx += 15.0
		if h <= 30.0:  # hanging vines under ledges
			var vx := x + 10.0
			while vx < x + w - 6.0:
				var len := 16.0 + fmod(vx * 1.7, 26.0)
				c.draw_rect(Rect2(vx, y + h, 2.5, len), Color("4f7a3a"))
				c.draw_rect(Rect2(vx - 2.0, y + h + len - 3.0, 7, 5), Color("6c9a44"))
				vx += 34.0


func _floor(c: CanvasItem, x: float, y: float, w: float, h: float, t: float) -> void:
	c.draw_rect(Rect2(x, y, w, h), Color("14231f"))
	c.draw_rect(Rect2(x, y, w, 4.0), Color("2a4a36"))
	var tx := x + 8.0
	while tx < x + w:
		var hh := 10.0 + fmod(tx * 1.3, 12.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(tx, y), Vector2(tx + 9.0, y - hh), Vector2(tx + 18.0, y)]), Color("2b3a30"))
		tx += 26.0
	c.draw_texture_rect(glow, Rect2(x, y - 50.0, w, 70.0), false, Color(0.5, 0.9, 0.7, 0.10 + 0.04 * sin(t * 2.0)))


func _plank(c: CanvasItem, x: float, y: float, w: float) -> void:
	c.draw_rect(Rect2(x, y, w, 9.0), Color("8a6a3e"))
	c.draw_rect(Rect2(x, y, w, 3.0), Color("b08a50"))
	c.draw_rect(Rect2(x, y + 9.0, w, 2.0), Color(0, 0, 0, 0.3))
	for px in [x + 8.0, x + w - 14.0]:
		c.draw_rect(Rect2(px, y + 9.0, 6.0, 10.0), Color("5e4628"))


func _slab(c: CanvasItem, x: float, y: float, w: float, h: float, t: float) -> void:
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
	c.draw_rect(Rect2(x + sh, p.y, p.w, p.h), Color("4d5a46"))
	c.draw_rect(Rect2(x + sh, p.y, p.w, 6.0), Color("93a064"))
	c.draw_line(Vector2(x + sh + p.w * 0.3, p.y), Vector2(x + sh + p.w * 0.45, p.y + p.h), Color(0.05, 0.1, 0.08, 0.7), 2.0)
	c.draw_line(Vector2(x + sh + p.w * 0.45, p.y + p.h * 0.5), Vector2(x + sh + p.w * 0.7, p.y + p.h), Color(0.05, 0.1, 0.08, 0.7), 2.0)


func _bridge(c: CanvasItem, x: float, p: LevelSim.LPlat, t: float) -> void:
	if p.state == "fallen":
		return
	var sh := sin(t * 60.0) * 2.0 if p.state == "shaking" else 0.0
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
	for h in sim.hazards:
		var x: float = h.x - sim.camera_x
		if x > W + 40.0 or x + h.w < -40.0:
			continue
		var count := maxi(1, int(floor(h.w / 18.0)))
		var step: float = h.w / count
		for i in count:
			var bx := x + i * step
			c.draw_colored_polygon(PackedVector2Array([Vector2(bx, h.y + h.h), Vector2(bx + step / 2.0, h.y), Vector2(bx + step, h.y + h.h)]), Color("4a3a3a"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(bx + step * 0.35, h.y + h.h * 0.5), Vector2(bx + step / 2.0, h.y), Vector2(bx + step * 0.65, h.y + h.h * 0.5)]), Color("e8dcc0"))


func draw_props(c: CanvasItem, sim: LevelSim) -> void:
	var t := sim.level_time
	for s in sim.springs:
		var x: float = s.x - sim.camera_x
		if x > W + 40.0 or x + s.w < -40.0:
			continue
		var sq: float = s.squash / 0.25
		var hgt := 18.0 - 8.0 * sq
		c.draw_rect(Rect2(x + s.w * 0.5 - 3.0, s.y + 18.0 - hgt, 6.0, hgt), Color("4f7a3a"))
		c.draw_circle(Vector2(x + s.w * 0.5, s.y + 18.0 - hgt - 4.0 + sq * 4.0), 15.0, Color("e8a1c4"))
		c.draw_circle(Vector2(x + s.w * 0.5, s.y + 18.0 - hgt - 4.0 + sq * 4.0), 7.0, Color("ffe27a"))
		c.draw_texture_rect(glow, Rect2(x + s.w * 0.5 - 30.0, s.y - 26.0, 60.0, 60.0), false, Color(1.0, 0.7, 0.85, 0.35))
	for i in sim.checkpoints.size():
		var cp: Dictionary = sim.checkpoints[i]
		var x2: float = float(cp["x"]) - sim.camera_x - 20.0
		if x2 > W + 60.0 or x2 < -80.0:
			continue
		var y: float = 620.0
		c.draw_rect(Rect2(x2, y - 90.0, 7, 90), Color("4b3327"))
		var lit: bool = cp["lit"]
		c.draw_colored_polygon(PackedVector2Array([Vector2(x2 + 7, y - 88), Vector2(x2 + 50, y - 72), Vector2(x2 + 7, y - 57)]), Color("ffd15c") if lit else Color("c8d6b3"))
		if lit:
			c.draw_texture_rect(glow, Rect2(x2 - 30.0, y - 130.0, 100.0, 100.0), false, Color(1.0, 0.82, 0.36, 0.55 + 0.1 * sin(t * 4.0)))
	for sd in sim.seeds:
		if sd.taken:
			continue
		var x3: float = sd.x - sim.camera_x
		if x3 > W + 40.0 or x3 < -60.0:
			continue
		var y3: float = sd.y + sin(t * 2.5 + sd.x) * 4.0
		c.draw_texture_rect(glow, Rect2(x3 - 30.0, y3 - 30.0, 82.0, 82.0), false, Color(1.0, 0.85, 0.3, 0.55))
		c.draw_colored_polygon(PackedVector2Array([Vector2(x3 + 11, y3), Vector2(x3 + 22, y3 + 11), Vector2(x3 + 11, y3 + 24), Vector2(x3, y3 + 11)]), Color("ffd15c"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(x3 + 11, y3 + 3), Vector2(x3 + 17, y3 + 11), Vector2(x3 + 11, y3 + 18), Vector2(x3 + 5, y3 + 11)]), Color("fff4a8"))
	for sh in sim.shots:
		var x4: float = sh.x - sim.camera_x
		c.draw_circle(Vector2(x4 + 8.0, sh.y + 8.0), 8.0, Color("8a3a6a"))
		c.draw_circle(Vector2(x4 + 8.0, sh.y + 8.0), 4.0, Color("f0a0d0"))


## The three new enemies, drawn from primitives (the approved sprites are only for the originals).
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
		match e.t:
			"spitter":
				var body := Color("5a3a6e").lerp(Color.WHITE, flash)
				c.draw_rect(Rect2(x + 8.0, e.y + 26.0, 30.0, 26.0), Color(body, a))
				c.draw_circle(Vector2(cx, e.y + 24.0), 20.0, Color(body, a))
				var mouth := Vector2(cx + e.dir * 18.0, e.y + 22.0)
				c.draw_circle(mouth, 7.0 + (5.0 if e.telegraph else 0.0), Color(0.95, 0.55, 0.85, a))
				if e.telegraph:
					c.draw_texture_rect(glow, Rect2(mouth.x - 28.0, mouth.y - 28.0, 56.0, 56.0), false, Color(1.0, 0.6, 0.9, 0.8))
				c.draw_circle(Vector2(cx - e.dir * 4.0, e.y + 14.0), 3.0, Color(1, 1, 0.8, a))
			"diver":
				if e.state == "hang" or e.state == "rise":
					c.draw_line(Vector2(cx, 0.0), Vector2(cx, e.y + 6.0), Color(0.78, 0.85, 0.7, 0.5), 2.0)
				var wob := sin(t * 8.0) * 3.0 if e.state == "tell" else 0.0
				var body2 := Color("2f6b57").lerp(Color.WHITE, flash)
				c.draw_circle(Vector2(cx + wob, e.y + 28.0), 22.0, Color(body2, a))
				c.draw_colored_polygon(PackedVector2Array([Vector2(cx - 14.0 + wob, e.y + 42.0), Vector2(cx + wob, e.y + 62.0), Vector2(cx + 14.0 + wob, e.y + 42.0)]), Color(0.9, 0.85, 0.7, a))
				var eye := Color(1.0, 0.4, 0.3, a) if e.state == "tell" or e.state == "drop" else Color(1, 1, 0.8, a)
				c.draw_circle(Vector2(cx - 7.0 + wob, e.y + 24.0), 4.0, eye)
				c.draw_circle(Vector2(cx + 7.0 + wob, e.y + 24.0), 4.0, eye)
			"pup":
				var body3 := Color("6d7a4a").lerp(Color.WHITE, flash)
				c.draw_rect(Rect2(x + 4.0, e.y + 16.0, 38.0, 36.0), Color(body3, a))
				c.draw_circle(Vector2(cx, e.y + 16.0), 19.0, Color(body3, a))
				var sx := cx + e.dir * 22.0
				c.draw_rect(Rect2(sx - 6.0, e.y + 8.0, 12.0, 40.0), Color(0.72, 0.78, 0.66, a))  # the shield blocks frontal hits
				c.draw_rect(Rect2(sx - 6.0, e.y + 8.0, 12.0, 40.0), Color(0.2, 0.3, 0.2, a), false, 2.0)
				c.draw_circle(Vector2(cx - e.dir * 6.0, e.y + 12.0), 3.0, Color(1, 1, 0.8, a))


func draw_foreground(c: CanvasItem, sim: LevelSim) -> void:
	var cam := sim.camera_x
	# foreground foliage at the top edge and grass at the bottom, moving faster than the world; kept off the play area
	for i in 14:
		var x := fposmod(i * 190.0 - cam * 1.25, W + 380.0) - 190.0
		var h := 60.0 + fmod(i * 37.0, 50.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x - 60, -4), Vector2(x + 60, -4), Vector2(x + 20, h), Vector2(x - 10, h + 18.0), Vector2(x - 40, h - 8.0)]),
			Color(0.03, 0.14, 0.10, 0.92))
		c.draw_circle(Vector2(x, h * 0.3), 46.0, Color(0.05, 0.19, 0.13, 0.9))
	for i in 24:
		var gx := fposmod(i * 120.0 - cam * 1.3, W + 240.0) - 120.0
		var gh := 22.0 + fmod(i * 29.0, 26.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(gx, H + 2.0), Vector2(gx + 8.0, H - gh), Vector2(gx + 18.0, H + 2.0)]), Color(0.03, 0.15, 0.09, 0.95))
	# vignette
	c.draw_texture_rect(glow, Rect2(-300, -200, W + 600.0, H + 400.0), false, Color(0, 0, 0, 0.0))


func draw_hud(c: CanvasItem, sim: LevelSim) -> void:
	var f: Font = font
	# seeds and progress, top right under the pause button
	var total := sim.seeds.size()
	c.draw_rect(Rect2(W - 204.0, 58.0, 190.0, 30.0), Color(0.03, 0.15, 0.14, 0.75))
	c.draw_colored_polygon(PackedVector2Array([Vector2(W - 190, 73), Vector2(W - 181, 64), Vector2(W - 172, 73), Vector2(W - 181, 82)]), Color("ffd15c"))
	c.draw_string(f, Vector2(W - 162.0, 80.0), "Hero Seeds %d / %d" % [sim.seeds_collected, total], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color("fff0c2"))
	# progress bar along the top
	var pct := clampf(sim.player.x / sim.world_width, 0.0, 1.0)
	c.draw_rect(Rect2(0, 0, W, 4.0), Color(0, 0, 0, 0.35))
	c.draw_rect(Rect2(0, 0, W * pct, 4.0), Color("ffd15c"))
	# zone banner
	if banner_t < 3.6 and banner_zone != "":
		var a := clampf(minf(banner_t / 0.5, (3.6 - banner_t) / 0.8), 0.0, 1.0)
		c.draw_string(f, Vector2(0, 150.0), banner_zone.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, W, 46, Color(1.0, 0.94, 0.76, a))
		c.draw_rect(Rect2(W * 0.5 - 90.0, 162.0, 180.0, 2.0), Color(1.0, 0.82, 0.36, a))
	if toast_t < 1.6:
		var a2 := clampf((1.6 - toast_t) / 0.6, 0.0, 1.0)
		c.draw_string(f, Vector2(0, 205.0), toast, HORIZONTAL_ALIGNMENT_CENTER, W, 22, Color(1.0, 0.86, 0.4, a2))
