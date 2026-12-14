extends Node2D
## Presentation layer: input, drawing (a faithful port of web/game.js render()) and sound playback.
## All gameplay lives in GameSim; this file never changes game state except through sim.update().

const W := 1280.0
const H := 720.0
const STORY := "The Hero Spark is waiting in the Sunleaf Ruins. Find it, master its power, and prove your courage to the ancient Mossback Guardian."

var sim: GameSim
var lsim: LevelSim  # same object as sim when the revamped level is loaded, else null
var lr: LevelRenderer
var hitstop: float = 0.0
var idle_t := 0.0  # seconds Logan has stood still: after a few he turns to the player and waves
var wave_anim: HeroAnim
var pixel_art := false  # `-- --pixel`: draft pixel-art sheets (F9 toggles); off by default
var legacy := false  # `-- --legacy` plays the original 5100 px parity level
var level_path := "res://levels/sunleaf_1.json"
var sfx: Sfx
var touch: TouchControls
var manifest: Dictionary
var sheets: Dictionary = {}  # character id -> Texture2D
var bg: Texture2D
var glow_tex: GradientTexture2D
var motes: Array = []
var pad_prev: Dictionary = {"jump": false, "attack": false, "dash": false}
var shake_offset := Vector2.ZERO
var font: Font = ThemeDB.fallback_font


func _ready() -> void:
	_register_actions()
	var f := FileAccess.open("res://assets/animations/manifest.json", FileAccess.READ)
	manifest = JSON.parse_string(f.get_as_text())
	for d in manifest["characters"]:
		var path: String = "res://assets/animations/" + d["image"]
		if ResourceLoader.exists(path):  # logan-wand is Unity-only (not used by the web loop)
			sheets[d["id"]] = load(path)
	bg = load("res://assets/sunleaf-ruins.png")
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.65), Color(1, 1, 1, 0.0)])
	glow_tex = GradientTexture2D.new()
	glow_tex.gradient = grad
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	glow_tex.width = 128
	glow_tex.height = 128
	for i in 70:
		motes.append({"x": float((i * 283) % int(GameSim.WORLD_WIDTH)), "y": 100.0 + float((i * 97) % 450),
			"phase": i * 0.71, "size": 1 + (i % 3)})
	for a in OS.get_cmdline_user_args():
		if a == "--legacy":
			legacy = true
		elif a == "--pixel":
			pixel_art = true
	if legacy:
		sim = GameSim.new(manifest)
	else:
		lsim = LevelSim.new(manifest, JSON.parse_string(FileAccess.get_file_as_string(level_path)))
		sim = lsim
		lr = LevelRenderer.new(bg, glow_tex)
		lr.enable_pixel_art(pixel_art)
	sfx = Sfx.new()
	add_child(sfx)
	sfx.rich = lsim != null
	if lsim != null:
		sfx.start_ambient()
	sim.rng.randomize()
	touch = TouchControls.new()
	touch.sim = sim
	touch.start_requested.connect(_on_start_requested)
	touch.pause_requested.connect(func() -> void: sim.toggle_pause())
	touch.viewer_requested.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/viewer.tscn"))
	add_child(touch)
	_handle_cli()


func _on_start_requested() -> void:
	sim.start_game()
	_drain_sound()


func _register_actions() -> void:
	var keys := {
		"move_left": [KEY_LEFT, KEY_A], "move_right": [KEY_RIGHT, KEY_D], "jump": [KEY_UP, KEY_W, KEY_SPACE],
		"attack": [KEY_J, KEY_X], "dash": [KEY_SHIFT, KEY_K], "start": [KEY_ENTER, KEY_SPACE],
		"pause": [KEY_ESCAPE], "restart": [KEY_R], "viewer": [KEY_V]}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
	# Gamepad (web: A=jump, X=attack, B=dash; d-pad/left stick move)
	for pair in [["jump", JOY_BUTTON_A], ["attack", JOY_BUTTON_X], ["dash", JOY_BUTTON_B],
			["move_left", JOY_BUTTON_DPAD_LEFT], ["move_right", JOY_BUTTON_DPAD_RIGHT]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		InputMap.action_add_event(pair[0], e)
	for pair in [["move_left", -1.0], ["move_right", 1.0]]:
		var e := InputEventJoypadMotion.new()
		e.axis = JOY_AXIS_LEFT_X
		e.axis_value = pair[1]
		InputMap.action_add_event(pair[0], e)
		InputMap.action_set_deadzone(pair[0], 0.25)


## Dev/CI hooks: `-- --screenshot=<path> --scene-state=<playing|won> --frames=<n>` renders and saves one frame.
## `-- --touch` shows the on-screen controls on a desktop; `--touch-hold=jump,right` draws them pressed.
func _handle_cli() -> void:
	var args := OS.get_cmdline_user_args()
	var shot := ""
	var want := "title"
	var frames := 30
	var at_x := -1.0
	for a in args:
		if a.begins_with("--screenshot="):
			shot = a.substr(13)
		elif a.begins_with("--scene-state="):
			want = a.substr(14)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--at="):  # screenshot aid (level mode): start at this world x
			at_x = float(a.substr(5))
		elif a == "--touch":
			touch.force_visible = true  # show the on-screen controls on a desktop
		elif a.begins_with("--touch-hold="):  # screenshot aid: draw these buttons as pressed
			var n := 100
			for id in a.substr(13).split(","):
				touch.held[n] = id
				n += 1
	if shot == "":
		return
	if want != "title":
		sim.start_game()
		if want == "boss" or want == "won":
			sim.collect_spark()
			sim.player.x = 4300.0
			sim.player.y = 540.0
		if want == "spark":
			sim.player.x = 2900.0
	if lsim != null and at_x >= 0.0:
		sim.start_game()
		if at_x > 25.0 * 1280.0:
			sim.collect_spark()
		sim.player.x = at_x
		sim.player.y = 540.0
		sim.player.checkpoint_x = at_x
		sim.camera_x = maxf(0.0, at_x - 400.0)
		if want == "stalk":  # screenshot aid: the beans are in, the stalk is fully grown (or `stalk-growing`: 2 s in)
			for b in lsim.beans:
				b.taken = true
			lsim.beans_collected = lsim.beans.size()
			lsim.stalk_planted = true
			lsim.stalk_grow_t = LevelSim.GROW_TIME
			lsim._reset_platforms()
	for i in frames:
		if lsim != null:
			lr.update(lsim, 1.0 / 60.0)
		sim.update(1.0 / 60.0, {"right": want == "spark" or i % 40 < 20, "jump": i % 50 < 10, "jump_pressed": i % 50 == 0,
			"attack_pressed": i % 25 == 0})
	if want == "won":
		sim.defeat_boss()
		for i in 130:
			sim.update(1.0 / 60.0, {})
	sim.sound_events.clear()
	_shot_path = shot
	set_process(true)


var _shot_path := ""
var _shot_wait := 3


func _unhandled_key_input(e: InputEvent) -> void:
	if lr != null and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F9:
		pixel_art = not pixel_art
		lr.enable_pixel_art(pixel_art)


func _process(_delta: float) -> void:
	queue_redraw()
	if _shot_path != "":
		_shot_wait -= 1
		if _shot_wait == 0:
			get_viewport().get_texture().get_image().save_png(_shot_path)
			get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and sim != null and sim.state == "playing":
		sim.paused = true


func _physics_process(_delta: float) -> void:
	if _shot_path != "":
		return
	if sim.state == "title" and Input.is_action_just_pressed("viewer"):
		get_tree().change_scene_to_file("res://scenes/viewer.tscn")
		return
	if sim.state != "playing" and Input.is_action_just_pressed("start"):
		sim.start_game()
		_drain_sound()
		return
	if sim.state == "playing":
		if Input.is_action_just_pressed("pause"):
			sim.toggle_pause()
		if Input.is_action_just_pressed("restart"):
			sim.start_game()
	var inp := {
		"left": Input.is_action_pressed("move_left"), "right": Input.is_action_pressed("move_right"),
		"jump": Input.is_action_pressed("jump"),
		"jump_pressed": Input.is_action_just_pressed("jump"),
		"attack_pressed": Input.is_action_just_pressed("attack"),
		"dash_pressed": Input.is_action_just_pressed("dash")}
	if hitstop > 0.0:
		hitstop -= 1.0 / 60.0  # a brief freeze on a sword hit makes it feel heavier
		return
	sim.update(1.0 / 60.0, inp)
	if lsim != null:
		lr.update(lsim, 1.0 / 60.0)
		var still: bool = sim.state == "playing" and not sim.paused and sim.player.grounded and absf(sim.player.vx) < 5.0 \
			and not (inp["left"] or inp["right"] or inp["jump"] or inp["attack_pressed"] or inp["dash_pressed"])
		idle_t = idle_t + 1.0 / 60.0 if still else 0.0
		if wave_anim == null:
			wave_anim = HeroAnim.new(sim.anim_defs["logan"])
		if idle_t > 3.0:
			wave_anim.play("victory").update(1.0 / 60.0)
		else:
			wave_anim.play("victory", true)
	_drain_sound()


func _drain_sound() -> void:
	if lsim != null:
		for ev in sim.sound_events:
			if ev[0] == 155.0 and ev[3] == "square":
				hitstop = 0.05
	if lr != null and lr.zone_sting:
		lr.zone_sting = false
		if sim.state == "playing":
			for n in [[523.0, 523.0, 0.18, "sine", 0.03], [659.0, 659.0, 0.18, "sine", 0.03], [784.0, 988.0, 0.4, "triangle", 0.035]]:
				sim.sound_events.append(n)
	for ev in sim.sound_events:
		sfx.play(ev)
	sim.sound_events.clear()


# ---------------------------------------------------------------- drawing

func _tx(pos: Vector2, scale: Vector2 = Vector2.ONE) -> void:
	draw_set_transform_matrix(Transform2D(0.0, scale, 0.0, pos + shake_offset))


func _draw() -> void:
	if sim == null:
		return
	shake_offset = Vector2((randf() - 0.5) * 14.0, (randf() - 0.5) * 10.0) if sim.shake > 0.0 else Vector2.ZERO
	_tx(Vector2.ZERO)
	if lsim != null:
		lr.draw_background(self, lsim)
		lr.draw_motes(self, lsim)
		lr.draw_terrain(self, lsim)
		lr.draw_hazards(self, lsim)
		lr.draw_props(self, lsim)
		_draw_spark()
		lr.draw_extras(self, lsim)
		_draw_entities()
		_draw_particles()
		lr.draw_overlay(self, lsim)
		lr.draw_foreground(self, lsim)
	else:
		_draw_background()
		_draw_motes()
		_draw_platforms()
		_draw_hazards()
		_draw_checkpoint()
		_draw_spark()
		_draw_entities()
		_draw_particles()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if sim.state == "playing":
		if lsim != null:
			lr.draw_hud(self, lsim)
		else:
			_draw_hud()
	if sim.flash > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(1, 0.945, 0.698, minf(0.65, sim.flash)))
	if sim.state == "title":
		_draw_title()
	elif sim.result_ready:
		_draw_result()


func _draw_background() -> void:
	var src_w := bg.get_width() * 0.78
	var sx := (sim.camera_x / (GameSim.WORLD_WIDTH - W)) * (bg.get_width() - src_w)
	draw_texture_rect_region(bg, Rect2(0, 0, W, H), Rect2(sx, 0, src_w, bg.get_height()))
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)])
	var top := Color(15 / 255.0, 49 / 255.0, 49 / 255.0, 0.08)
	var bottom := Color(4 / 255.0, 22 / 255.0, 20 / 255.0, 0.5)
	draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


func _draw_motes() -> void:
	for m in motes:
		var x: float = m["x"] - sim.camera_x * 0.7
		if x < 0.0 or x > W:
			continue
		var y: float = m["y"] + sin(sim.elapsed * 1.7 + m["phase"]) * 7.0
		draw_rect(Rect2(roundf(x), roundf(y), m["size"], m["size"]),
			Color(1.0, 0.871, 0.396, 0.25 + 0.2 * sin(sim.elapsed + m["phase"])))


func _draw_platforms() -> void:
	for p in sim.platforms:
		var x := roundf(p.x - sim.camera_x)
		if x > W or x + p.w < 0.0:
			continue
		draw_rect(Rect2(x, p.y, p.w, p.h), Color("263c32"))
		draw_rect(Rect2(x, p.y, p.w, minf(10.0, p.h)), Color("657d45"))
		var gx := x + 5.0
		while gx < x + p.w:
			draw_rect(Rect2(gx, p.y - 3.0 - fmod(gx / 18.0, 2.0) * 2.0, 10, 5), Color("9ebc55"))
			gx += 18.0
		if p.h > 30.0:
			var bx := x + 24.0
			while bx < x + p.w:
				draw_rect(Rect2(bx, p.y + 30.0, 4, 4), Color(5 / 255.0, 19 / 255.0, 17 / 255.0, 0.28))
				bx += 58.0


func _draw_hazards() -> void:
	for h in sim.hazards:
		var x := h.x - sim.camera_x
		var count := maxi(1, int(floor(h.w / 18.0)))
		var step := h.w / count
		for i in count:
			var bx := x + i * step
			draw_colored_polygon(PackedVector2Array([Vector2(bx, h.y + h.h), Vector2(bx + step / 2.0, h.y),
				Vector2(bx + step, h.y + h.h)]), Color("372f2c"))


func _draw_glow(x: float, y: float, radius: float, rgb: Color) -> void:
	draw_texture_rect(glow_tex, Rect2(x - radius, y - radius, radius * 2.0, radius * 2.0), false, rgb)


func _draw_checkpoint() -> void:
	var x := sim.checkpoint_x - sim.camera_x
	var y := sim.checkpoint_y
	draw_rect(Rect2(x, y - 45.0, 7, 80), Color("4b3327"))
	draw_colored_polygon(PackedVector2Array([Vector2(x + 7, y - 44), Vector2(x + 48, y - 28), Vector2(x + 7, y - 13)]),
		Color("ffd15c") if sim.checkpoint_lit else Color("c8d6b3"))
	if sim.checkpoint_lit:
		_draw_glow(x + 21.0, y - 27.0, 35.0, Color8(255, 209, 92))


func _draw_spark() -> void:
	if sim.spark_collected:
		return
	var x := sim.spark_x - sim.camera_x
	var y := sim.spark_y + sin(sim.spark_phase) * 8.0
	_draw_glow(x, y, 52.0, Color8(255, 209, 92))
	var pts := PackedVector2Array()
	var rot := sim.spark_phase * 0.18
	for i in 10:
		var radius := 9.0 if i % 2 == 1 else 22.0
		var angle := -PI / 2.0 + i * PI / 5.0 + rot
		pts.append(Vector2(x + cos(angle) * radius, y + sin(angle) * radius))
	draw_colored_polygon(pts, Color("fff4a8"))


func _draw_anim(id: String, anim: HeroAnim, foot_x: float, foot_y: float, direction: int, alpha: float) -> void:
	var def: Dictionary = sim.anim_defs[id]
	var tex: Texture2D = sheets[id]
	var fr := anim.frame()
	var r: Dictionary = def["regions"][fr]
	var scale: float = float(def["displayHeight"]) / (float(tex.get_height()) / float(def["rows"]))
	var w: float = float(r["w"]) * scale
	var h: float = float(r["h"]) * scale
	var pv: Dictionary = def["pivots"][fr]
	_tx(Vector2(roundf(foot_x), roundf(foot_y)), Vector2(1.0 if direction == int(def["facing"]) else -1.0, 1.0))
	draw_texture_rect_region(tex, Rect2(roundf(-w * float(pv["x"])), roundf(-h * float(pv["y"])), roundf(w), roundf(h)),
		Rect2(r["x"], r["y"], r["w"], r["h"]), Color(1, 1, 1, clampf(alpha, 0.0, 1.0)))
	_tx(Vector2.ZERO)


func _draw_entities() -> void:
	var cam := sim.camera_x
	for g in sim.ghosts:
		if lsim != null:
			_draw_glow(g.x - cam, g.y - 30.0, 46.0, Color(0.55, 0.95, 1.0, g.life / 0.16 * 0.35))
		_draw_anim("logan", g.animation, g.x - cam, g.y, g.direction, g.life / 0.16 * 0.26)
	for e in sim.enemies:
		if not e.alive and e.death_time >= 0.75:
			continue
		var a := 1.0 if e.alive else minf(1.0, (0.75 - e.death_time) / 0.25)
		_draw_anim("thornling", e.animation, e.x - cam + e.w / 2.0, e.y + e.h, int(signf(e.vx)), a)
	var b := sim.boss
	if b.alive or b.death_time < 1.8:
		if b.state == "telegraph" and int(floor(b.timer * 12.0)) % 2 != 0:
			_draw_glow(b.x - cam + b.w / 2.0, b.y + b.h / 2.0, 120.0, Color8(255, 163, 62))
		var ba := 1.0 if b.alive else minf(1.0, (1.8 - b.death_time) / 0.6)
		_draw_anim("mossback-guardian", b.animation, b.x - cam + b.w / 2.0, b.y + b.h, b.dir, ba)
	var p := sim.player
	var pa := 0.4 if (p.invulnerable > 0.0 and int(floor(p.invulnerable * 18.0)) % 2 != 0) else 1.0
	if p.has_spark:
		_draw_glow(p.x - cam + p.w / 2.0, p.y + p.h / 2.0, 54.0, Color8(255, 209, 92))
	if lsim != null and idle_t > 3.0 and wave_anim != null:
		# fourth wall: after a few idle seconds Logan grins and waves at the player, with a little bob
		var bob := sin(idle_t * 5.0) * 2.0
		_draw_anim("logan", wave_anim, p.x - cam + p.w / 2.0, p.y + p.h + bob, p.dir, pa)
		var hx := p.x - cam + p.w / 2.0 - 4.0
		for k in 3:
			var ph := fposmod(idle_t * 0.8 + k * 0.33, 1.0)
			_draw_glow(hx + (k - 1) * 14.0, p.y - 14.0 - ph * 40.0, 8.0, Color(1.0, 0.8, 0.9, 1.0 - ph))
	else:
		_draw_anim("logan", p.animation, p.x - cam + p.w / 2.0, p.y + p.h, p.dir, pa)
	var age := GameSim.ATTACK_DURATION - p.attack_timer
	if p.attack_timer > 0.0 and age >= GameSim.ATTACK_ACTIVE_START and age < GameSim.ATTACK_ACTIVE_END:
		var long := lsim != null
		var reach := 58.0 if long else 38.0
		var rad := 56.0 if long else 32.0
		var cx := p.x - cam + p.w / 2.0 + p.dir * reach
		var cy := p.y + 31.0
		var col := Color("fff4a8") if p.has_spark else Color("ead49c")
		var prog := clampf((age - GameSim.ATTACK_ACTIVE_START) / (GameSim.ATTACK_ACTIVE_END - GameSim.ATTACK_ACTIVE_START), 0.0, 1.0)
		for k in (4 if long else 1):  # a fading trail of arcs, thinnest and faintest last
			var back := k * 0.16
			var a0 := (-1.25 + back) if p.dir > 0 else PI - 1.25 + back
			var a1 := (1.25 - back * 0.4) if p.dir > 0 else PI + 1.25 - back * 0.4
			var c2 := Color(col, (1.0 - k * 0.24) * (1.0 - prog * 0.5))
			draw_arc(Vector2(cx, cy), rad - k * 5.0, a0, a1, 20, c2, 6.0 - k)
		if long:
			var tip := Vector2(cx + p.dir * rad * 0.8, cy)
			_draw_glow(tip.x, tip.y, 34.0 + prog * 18.0, Color(1.0, 0.95, 0.6, 0.8 * (1.0 - prog)))


func _draw_particles() -> void:
	for pt in sim.particles:
		var c := Color(pt["color"])
		c.a = maxf(0.0, pt["life"] / pt["max"])
		var kind: String = pt.get("kind", "")
		if kind == "ring":
			var k := 1.0 - c.a
			draw_arc(Vector2(pt["x0"] - sim.camera_x, pt["y0"]), float(pt["size"]) * (0.25 + 0.75 * k), 0.0, TAU, 28, c, 3.0 * c.a + 1.0)
			continue
		if kind == "glow":
			_draw_glow(pt["x"] - sim.camera_x, pt["y"], float(pt["size"]) * (0.6 + c.a), Color(c.r, c.g, c.b, c.a))
			continue
		if lsim != null and float(pt["size"]) >= 3.0 and c.a > 0.0 and String(pt["color"]) != "#d6c797":
			_draw_glow(pt["x"] - sim.camera_x, pt["y"], float(pt["size"]) * 2.2, Color(c.r, c.g, c.b, c.a * 0.55))
		draw_rect(Rect2(roundf(pt["x"] - sim.camera_x), roundf(pt["y"]), pt["size"], pt["size"]), c)


func _text(s: String, pos: Vector2, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(font, pos, s, align, width, size, color)


func _objective() -> String:
	if not sim.player.has_spark:
		return "Find the Hero Spark"
	if not sim.boss_awake:
		return "Use your dash · Reach the ancient gate"
	return "Defeat the Mossback Guardian"


func _draw_hud() -> void:
	var p := sim.player
	draw_rect(Rect2(24, 22, 590, 78), Color(5 / 255.0, 27 / 255.0, 25 / 255.0, 0.78))
	draw_rect(Rect2(24, 22, 590, 78), Color(1.0, 0.902, 0.608, 0.7), false, 3.0)
	_text("LOGAN", Vector2(43, 51), 22, Color("fff0c2"))
	for i in p.max_health:
		var c := Color("e85d3f") if i < p.health else Color("493c39")
		draw_rect(Rect2(43 + i * 30, 64, 22, 18), c)
		draw_rect(Rect2(47 + i * 30, 60, 6, 6), c)
		draw_rect(Rect2(57 + i * 30, 60, 6, 6), c)
	_text(_objective(), Vector2(205, 72), 17, Color("ffd15c"), HORIZONTAL_ALIGNMENT_LEFT, 385.0)
	_text("HERO DASH READY" if p.has_spark else "POWER NOT YET FOUND", Vector2(205, 91), 13,
		Color("fff0a5") if p.has_spark else Color("78928a"))
	if sim.boss_awake and sim.boss.alive:
		var bw := 500.0
		var bx := W - bw - 120.0
		draw_rect(Rect2(bx, 28, bw, 48), Color(5 / 255.0, 27 / 255.0, 25 / 255.0, 0.86))
		_text("MOSSBACK GUARDIAN", Vector2(bx, 48), 15, Color("fff0c2"), HORIZONTAL_ALIGNMENT_CENTER, bw)
		draw_rect(Rect2(bx + 18, 57, bw - 36, 10), Color("3e4940"))
		draw_rect(Rect2(bx + 18, 57, (bw - 36) * (float(sim.boss.health) / float(sim.boss.max_health)), 10), Color("c9df67"))
	if sim.paused:
		draw_rect(Rect2(0, 0, W, H), Color(4 / 255.0, 20 / 255.0, 18 / 255.0, 0.72))
		_text("QUEST PAUSED", Vector2(0, H / 2.0), 58, Color("ffd15c"), HORIZONTAL_ALIGNMENT_CENTER, W)
		_text("Press Escape to continue", Vector2(0, H / 2.0 + 42.0), 20, Color("fff0c2"), HORIZONTAL_ALIGNMENT_CENTER, W)


func _panel(title_kicker: String, title: String, body: String, button: String, extra: String) -> void:
	if lsim != null:
		lr.draw_panel(self, title_kicker, title, body, button, extra)
		return
	draw_rect(Rect2(0, 0, W, H), Color(4 / 255.0, 20 / 255.0, 18 / 255.0, 0.72))
	var cx := W / 2.0
	_text(title_kicker.to_upper(), Vector2(0, 200), 20, Color("ffd15c"), HORIZONTAL_ALIGNMENT_CENTER, W)
	_text(title, Vector2(0, 285), 72, Color("fff0c2"), HORIZONTAL_ALIGNMENT_CENTER, W)
	var lines := body.split("\n")
	for i in lines.size():
		_text(lines[i], Vector2(0, 345 + i * 28), 20, Color("e6efd0"), HORIZONTAL_ALIGNMENT_CENTER, W)
	draw_rect(Rect2(cx - 160, 440, 320, 56), Color("ffd15c"))
	_text(button, Vector2(cx - 160, 477), 24, Color("1b2b24"), HORIZONTAL_ALIGNMENT_CENTER, 320.0)
	if extra != "":
		_text(extra, Vector2(0, 540), 16, Color("c8d6b3"), HORIZONTAL_ALIGNMENT_CENTER, W)


func _draw_title() -> void:
	_panel("Logan's First Quest", "I Want to Be the Hero", STORY.replace(". Find", ".\nFind"),
		"Begin the quest (Enter)", "Move: A/D or arrows · Jump: Space · Attack: J/X · Dash: Shift/K · Animation viewer: V")


func _draw_result() -> void:
	var minutes := int(sim.elapsed / 60.0)
	var seconds := int(fmod(sim.elapsed, 60.0))
	var copy := "Logan found the Hero Spark and befriended the Mossback Guardian in %d:%02d.\nBeing a hero was never about being the strongest — it was about trying again." % [minutes, seconds]
	_panel("Quest complete", "Hero of Sunleaf!", copy, "Play again (Enter)", "")
