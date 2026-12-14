extends SceneTree
## Headless parity and unit tests.
## Run: Godot_v4.8-stable_win64_console.exe --headless --path godot --script res://tests/run_tests.gd
## Goldens come from the web build's real game.js (node tools/gen-parity-trace.cjs).

const GOLDEN_DIR := "res://tests/golden/"
const TOL := 1e-6

var failures: int = 0
var checks: int = 0


func _init() -> void:
	var manifest: Dictionary = _load_json("res://assets/animations/manifest.json")
	_test_manifest(manifest)
	_test_anim_timing(manifest)
	_test_sfx()
	_test_sim_basics(manifest)
	_test_touch(manifest)
	_test_viewer()
	_test_level(manifest)
	var dir := DirAccess.open(GOLDEN_DIR)
	var names: Array = []
	for f in dir.get_files():
		if f.ends_with(".json"):
			names.append(f)
	names.sort()
	for n in names:
		_test_golden(manifest, n)
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _load_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)


func _test_manifest(manifest: Dictionary) -> void:
	for d in manifest["characters"]:
		for c in d["clips"]:
			_check(c["fps"] > 0 and c["frames"].size() > 0, "%s/%s fps+frames" % [d["id"], c["name"]])
			for i in c["frames"]:
				_check(int(i) >= 0 and int(i) < int(d["columns"]) * int(d["rows"]), "%s/%s frame %s in range" % [d["id"], c["name"], i])
		_check(d["regions"].size() == int(d["columns"]) * int(d["rows"]), "%s region count" % d["id"])


func _test_anim_timing(manifest: Dictionary) -> void:
	var logan: Dictionary = {}
	for d in manifest["characters"]:
		if d["id"] == "logan":
			logan = d
	var frames: Array = []
	for rate in [30, 60, 120]:
		var a := HeroAnim.new(logan).play("run")
		for i in rate:
			a.update(1.0 / rate)
		frames.append(a.frame())
	_check(frames[0] == frames[1] and frames[1] == frames[2], "run timing same at 30/60/120 Hz: %s" % [frames])
	var atk := HeroAnim.new(logan).play("attack").update(10.0)
	_check(atk.finished() and atk.frame() == 15, "non-looping clip holds last frame")


func _same(a: Variant, b: Variant) -> bool:
	var ta := typeof(a)
	var tb := typeof(b)
	if (ta == TYPE_INT or ta == TYPE_FLOAT) and (tb == TYPE_INT or tb == TYPE_FLOAT):
		return absf(float(a) - float(b)) <= TOL
	return a == b


func _test_golden(manifest: Dictionary, file: String) -> void:
	var g: Dictionary = _load_json(GOLDEN_DIR + file)
	var sim := GameSim.new(manifest)
	sim.start_game()
	var seed_v: int = int(g["seed"])
	var prev_jump := false
	var inp: Dictionary = {}
	var ops: Array = g["ops"]
	var trace: Array = g["trace"]
	var every: int = int(g["sample_every"])
	var sample := 0
	var first_bad := ""
	var rows_bad := 0
	for f in int(g["frames"]):
		for op in ops:
			if int(op["frame"]) != f:
				continue
			_apply_op(sim, op)
		if f % 8 == 0:
			seed_v = (seed_v * 48271) % 2147483647
			var r1 := seed_v % 100
			seed_v = (seed_v * 48271) % 2147483647
			var r2 := seed_v % 100
			seed_v = (seed_v * 48271) % 2147483647
			var r3 := seed_v % 100
			seed_v = (seed_v * 48271) % 2147483647
			var r4 := seed_v % 100
			var left := r1 < 12
			var jump := r2 < 40
			inp = {"left": left, "right": (not left) and r1 < 72, "jump": jump, "jump_pressed": jump and not prev_jump,
				"attack_pressed": r3 < 22, "dash_pressed": r4 < 15}
			prev_jump = jump
		else:
			inp["jump_pressed"] = false
			inp["attack_pressed"] = false
			inp["dash_pressed"] = false
		sim.update(1.0 / 60.0, inp)
		if f % every == every - 1:
			var want: Array = trace[sample]
			var got := sim.snapshot()
			var bad := ""
			if want.size() != got.size():
				bad = "row size %d vs %d" % [got.size(), want.size()]
			else:
				for i in want.size():
					if not _same(got[i], want[i]):
						bad = "col %d got %s want %s" % [i, got[i], want[i]]
						break
			if bad != "":
				rows_bad += 1
				if first_bad == "":
					first_bad = "frame %d: %s" % [f, bad]
			sample += 1
	_check(rows_bad == 0, "%s: %d/%d sampled rows differ; first: %s" % [file, rows_bad, sample, first_bad])
	var ws: Array = g["sounds"]
	var gs: Array = sim.sound_events
	var sound_bad := ws.size() != gs.size()
	if not sound_bad:
		for i in ws.size():
			for j in 5:
				if not _same(gs[i][j], ws[i][j]):
					sound_bad = true
	_check(not sound_bad, "%s: sound events %d vs %d (params must match)" % [file, gs.size(), ws.size()])
	print("%s: %d rows compared, %d sounds" % [file, sample, ws.size()])


func _apply_op(sim: GameSim, op: Dictionary) -> void:
	match op["op"]:
		"collectSpark":
			sim.collect_spark()
		"defeatBoss":
			sim.defeat_boss()
		"hurtPlayer":
			sim.hurt_player(float(op["value"]))
		"set":
			var target: Object = sim.boss if op["target"] == "boss" else sim.player
			var field: String = {"hasSpark": "has_spark", "checkpointX": "checkpoint_x", "checkpointY": "checkpoint_y"}.get(op["field"], op["field"])
			var v: Variant = op["value"]
			if field == "health":
				v = int(v)
			target.set(field, v)


func _test_sfx() -> void:
	for type in ["square", "sawtooth", "triangle", "sine"]:
		var w := Sfx.synth(310.0, 620.0, 0.1, type, 0.035)
		var peak := 0
		for i in range(0, w.data.size(), 2):
			peak = maxi(peak, absi(w.data.decode_s16(i)))
		_check(w.data.size() == int(0.1 * Sfx.RATE) * 2, "sfx %s length" % type)
		_check(peak > 100 and peak <= int(0.035 * 32767.0) + 1, "sfx %s peak %d within volume envelope" % [type, peak])


func _test_sim_basics(manifest: Dictionary) -> void:
	var sim := GameSim.new(manifest)
	_check(sim.state == "title" and sim.enemies.size() == 5 and sim.platforms.size() == 16 and sim.hazards.size() == 5, "initial world")
	sim.start_game()
	for i in 120:
		sim.update(1.0 / 60.0, {})
	_check(sim.player.grounded and absf(sim.player.y - (620.0 - 62.0)) < 0.01, "player lands on the ground and stays")
	sim.paused = true
	var x0 := sim.player.x
	sim.update(1.0 / 60.0, {"right": true})
	_check(sim.player.x == x0, "paused sim does not advance")
	sim.paused = false
	sim.defeat_boss()
	for i in 120:
		sim.update(1.0 / 60.0, {})
	_check(sim.state == "won" and sim.result_ready, "victory delay ends and result becomes ready")
	sim.start_game()
	_check(sim.state == "playing" and not sim.result_ready and sim.boss.alive and sim.player.health == 5, "restart resets the run")


func _touch_event(index: int, pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	return e


func _test_touch(manifest: Dictionary) -> void:
	for a in ["move_left", "move_right", "jump", "attack", "dash"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	var sim := GameSim.new(manifest)
	var t := TouchControls.new()
	t.sim = sim
	t.force_visible = true
	var starts := [0]
	var pauses := [0]
	var viewers := [0]
	t.viewer_requested.connect(func() -> void: viewers[0] += 1)
	t.start_requested.connect(func() -> void: starts[0] += 1)
	t.pause_requested.connect(func() -> void: pauses[0] += 1)
	# hit areas
	_check(t.hit_control(Vector2(64, 660)) == "left" and t.hit_control(Vector2(166, 660)) == "right", "touch: left/right hit areas")
	_check(t.hit_control(Vector2(1206, 650)) == "jump" and t.hit_control(Vector2(1094, 660)) == "attack" and t.hit_control(Vector2(992, 660)) == "dash", "touch: jump/attack/dash hit areas")
	_check(t.hit_control(Vector2(640, 300)) == "", "touch: the play area is not a button")
	# title: only the panel button starts the game
	t._input(_touch_event(0, Vector2(640, 300), true))
	_check(starts[0] == 0, "touch: tapping outside the title button does not start")
	t._input(_touch_event(0, Vector2(640, 468), true))
	_check(starts[0] == 1, "touch: tapping the title button requests start")
	t._input(_touch_event(0, Vector2(1206, 650), true))
	_check(not Input.is_action_pressed("jump"), "touch: gameplay buttons do nothing on the title screen")
	t._input(_touch_event(0, Vector2(640, 600), true))
	_check(viewers[0] == 1, "touch: the title screen's Animation viewer button requests the viewer")
	t._input(_touch_event(0, Vector2(640, 540), true))
	_check(viewers[0] == 1, "touch: tapping near, but not on, the viewer button does nothing")
	sim.start_game()
	# multi-touch: hold right, then jump; release jump only
	t._input(_touch_event(1, Vector2(166, 660), true))
	t._input(_touch_event(2, Vector2(1206, 650), true))
	_check(Input.is_action_pressed("move_right") and Input.is_action_pressed("jump"), "touch: two fingers hold two actions")
	t._input(_touch_event(2, Vector2(1206, 650), false))
	_check(Input.is_action_pressed("move_right") and not Input.is_action_pressed("jump"), "touch: releasing one finger keeps the other action")
	t._input(_touch_event(1, Vector2(0, 0), false))
	_check(not Input.is_action_pressed("move_right"), "touch: a button is released by its own finger wherever it lifts")
	# mouse works too
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.position = Vector2(992, 660)
	m.pressed = true
	t._input(m)
	_check(Input.is_action_pressed("dash"), "touch: mouse click presses a button")
	m = m.duplicate()
	m.pressed = false
	t._input(m)
	_check(not Input.is_action_pressed("dash"), "touch: mouse release lets go")
	# pause button, and no gameplay buttons while paused
	t._input(_touch_event(3, Vector2(1246, 32), true))
	_check(pauses[0] == 1, "touch: pause button requests pause")
	sim.paused = true
	t._input(_touch_event(4, Vector2(1206, 650), true))
	_check(not Input.is_action_pressed("jump"), "touch: no gameplay input while paused")
	sim.paused = false
	# leaving play releases everything
	t._input(_touch_event(5, Vector2(64, 660), true))
	_check(Input.is_action_pressed("move_left"), "touch: left held")
	sim.state = "title"
	t._process(0.0)
	_check(not Input.is_action_pressed("move_left") and t.held.is_empty(), "touch: all buttons released when play ends")
	# hidden on a desktop without touch: no input
	sim.start_game()
	t.force_visible = false
	t.touch_seen = false
	if not DisplayServer.is_touchscreen_available():
		t._input(m.duplicate())
		var m2 := InputEventMouseButton.new()
		m2.button_index = MOUSE_BUTTON_LEFT
		m2.position = Vector2(1206, 650)
		m2.pressed = true
		t._input(m2)
		_check(not Input.is_action_pressed("jump"), "touch: controls inactive on a non-touch desktop")
	t.free()


func _test_viewer() -> void:
	var v: AnimViewer = load("res://scenes/viewer.tscn").instantiate()
	v._ready()  # tests start inside _init, before the tree would run _ready; call it directly
	for id in AnimViewer.CHARACTERS:
		v.select_character(id)
		var def: Dictionary = v.defs[id]
		_check(v.cards.size() == def["clips"].size() and v.cards.size() > 0, "viewer: %s shows one card per clip (%d)" % [id, v.cards.size()])
		var named := true
		for clip in def["clips"]:
			named = named and AnimViewer.NAMES.has(clip["name"])
		_check(named, "viewer: every %s clip has a display name" % id)
		_check(v.summary.text == "%d frames · %d clips" % [int(def["columns"]) * int(def["rows"]), def["clips"].size()], "viewer: %s summary text" % id)
	v.select_character("logan")
	var idle: HeroAnim = v.cards[0]["anim"]
	_check(idle.clip_name == "idle" and idle.time == 0.0, "viewer: cards start at the first frame of their clip")
	v.step(1.0)
	_check(absf(idle.time - 0.05) < 1e-9, "viewer: one big frame step is capped at 0.05 s")
	v.speed = 2.0
	idle.seek(0.0)
	v.step(0.02)
	_check(absf(idle.time - 0.04) < 1e-9, "viewer: 2x speed doubles the step")
	v.speed = 1.0
	v.set_paused(true)
	var before := idle.time
	v.step(0.05)
	_check(idle.time == before and v.pause_btn.text == "Play", "viewer: pause freezes animation and relabels the button")
	v.set_paused(false)
	_check(v.pause_btn.text == "Pause", "viewer: resume relabels the button")
	var attack_card: Dictionary = {}
	for c in v.cards:
		if c["anim"].clip_name == "attack":
			attack_card = c
	var atk: HeroAnim = attack_card["anim"]
	_check(not atk.clip["loop"], "viewer: attack is an action clip")
	atk.seek(atk.duration())
	for i in 5:
		v.step(0.05)
	_check(atk.time == atk.duration(), "viewer: finished action clip holds its last pose for a moment")
	for i in 8:
		v.step(0.05)
	_check(atk.time < atk.duration(), "viewer: finished action clip restarts after the rest")
	v.free()


# ---------------------------------------------------------------- revamped level (LevelSim)

func _level_sim(manifest: Dictionary) -> LevelSim:
	var s := LevelSim.new(manifest, _load_json("res://levels/sunleaf_1.json"))
	s.start_game()
	s.enemies.clear()
	s.extras.clear()
	return s


func _first(s: LevelSim, kind: String) -> LevelSim.LPlat:
	for p in s.lplats:
		if p.kind == kind:
			return p
	return null


func _put_on(s: LevelSim, pl: LevelSim.LPlat) -> void:
	s.player.x = pl.x + pl.w / 2.0 - s.player.w / 2.0
	s.player.y = pl.y - s.player.h
	s.player.vy = 0.0
	s.player.vx = 0.0


func _test_level(manifest: Dictionary) -> void:
	var plain := LevelSim.new(manifest)
	_check(plain.world_width == GameSim.WORLD_WIDTH and plain.platforms.size() == 16, "level: an empty LevelSim is the original level")
	var s := _level_sim(manifest)
	_check(s.world_width == 47360.0 and s.zones.size() == 6, "level: 37 rooms, 6 zones")
	_check(s.seeds.size() == 11 and s.checkpoints.size() >= 15, "level: seeds and checkpoints loaded")
	# polish pass: reach, effects and layered sound
	_check(s.attack_hitbox().w == 110.0 and plain.attack_hitbox().w == 70.0, "level: sword reach is 110 px in the new level and 70 px in the original")
	var rich := Sfx.synth_rich(300.0, 120.0, 0.1, "sawtooth", 0.04)
	var rich2 := Sfx.synth_rich(300.0, 120.0, 0.1, "sawtooth", 0.04)
	_check(rich.data == rich2.data and rich.data.size() > Sfx.synth(300.0, 120.0, 0.1, "sawtooth", 0.04).data.size(), "sfx: layered synthesis is deterministic and has an echo tail")
	_check(Sfx.ambient_loop(1.0).loop_mode == AudioStreamWAV.LOOP_FORWARD, "sfx: the ambient bed loops")
	var fx := _level_sim(manifest)
	fx._ring(100.0, 100.0, "#ffffff", 30.0)
	fx._spiral(100.0, 100.0, "#ffffff", 6)
	var rings := 0
	for pt in fx.particles:
		if pt.get("kind", "") == "ring":
			rings += 1
	_check(rings == 1 and fx.particles.size() == 7, "level: ring and spiral effects are added as particles")
	var cj := _level_sim(manifest)
	var crj := _first(cj, "crumble")
	cj.player.x = crj.x + 30.0
	cj.player.y = crj.y + crj.h + 6.0  # just under it
	cj.player.vy = -500.0
	cj.player.grounded = false
	cj.player.invulnerable = 9.0
	for i in 10:
		cj.update(1.0 / 60.0, {})
	_check(cj.player.y + cj.player.h <= crj.y + 4.0 or cj.player.y < crj.y, "level: the player can jump up through a crumble platform (no pit trap)")
	# moving platform carries its rider
	var mv := _first(s, "moving")
	_put_on(s, mv)
	var px0 := s.player.x
	var bx0 := mv.x
	var by0 := mv.y
	for i in 30:
		s.update(1.0 / 60.0, {})
	var moved := absf(mv.x - bx0) + absf(mv.y - by0)
	_check(moved > 1.0 and s.player.grounded, "level: the moving platform moves (%.1f px) and the player stays on it" % moved)
	if mv.ax == "x":
		_check(absf((s.player.x - px0) - (mv.x - bx0)) < 6.0, "level: a rider is carried sideways with the platform")
	else:
		_check(s.player.grounded and absf(s.player.y + s.player.h - mv.y) < 4.0, "level: a rider is carried up and down with the platform")
	# crumbling platform falls after about half a second and returns
	var s2 := _level_sim(manifest)
	var cr := _first(s2, "crumble")
	_put_on(s2, cr)
	for i in 20:
		s2.update(1.0 / 60.0, {})
	_check(cr.in_world, "level: a crumble platform still holds the player at 0.33 s")
	for i in 30:
		s2.update(1.0 / 60.0, {})
	_check(not cr.in_world, "level: a crumble platform has fallen by about 0.8 s")
	s2.player.x = cr.x + 600.0  # step away so it is free to return
	for i in int(LevelSim.CRUMBLE_RETURN * 60.0) + 30:
		s2.update(1.0 / 60.0, {})
	_check(cr.in_world and cr.state == "idle", "level: a crumble platform returns after a few seconds")
	# spring launches the player higher than a jump
	var s3 := _level_sim(manifest)
	var sp: LevelSim.Spring = s3.springs[0]
	s3.player.x = sp.x + sp.w / 2.0 - s3.player.w / 2.0
	s3.player.y = sp.y - s3.player.h - 2.0
	s3.player.vy = 200.0
	var top := s3.player.y
	for i in 60:
		s3.update(1.0 / 60.0, {})
		top = minf(top, s3.player.y)
	_check(sp.y - s3.player.h - top > 200.0, "level: a spring rises more than 200 px even with the jump key released (a full jump is 137)")
	# one-way ledge: pass up through it, land on it from above
	var s4 := _level_sim(manifest)
	var ow := _first(s4, "oneway")
	s4.player.x = ow.x + ow.w / 2.0 - s4.player.w / 2.0
	s4.player.y = ow.y + 20.0
	s4.player.vy = -600.0
	s4.update(1.0 / 60.0, {})
	_check(s4.player.y < ow.y + 20.0, "level: a one-way ledge lets the player jump up through it")
	_put_on(s4, ow)
	for i in 20:
		s4.update(1.0 / 60.0, {})
	_check(s4.player.grounded and absf(s4.player.y + s4.player.h - ow.y) < 2.0, "level: a one-way ledge holds the player who lands from above")
	# save/load round trip is exact (the playtest bot depends on it)
	var s5 := _level_sim(manifest)
	for i in 120:
		s5.update(1.0 / 60.0, {"right": true, "jump": i % 40 < 12, "jump_pressed": i % 40 == 0})
	var snap := s5.save_state()
	var x_a := 0.0
	for i in 90:
		s5.update(1.0 / 60.0, {"right": true})
	x_a = s5.player.x
	s5.load_state(snap)
	for i in 90:
		s5.update(1.0 / 60.0, {"right": true})
	_check(s5.player.x == x_a, "level: save_state/load_state replays identically")
	# draft pixel-art sheets: every sheet loads, slices to its manifest, and a missing sheet is safe
	var pix_ids := {"terrain": ["ground_lip", "grass_sway", "earth", "ledge", "crumble", "bridge", "rune_platform", "oneway"],
		"props": ["lantern", "marshmallow", "hero_seed", "thorn_crystals", "flowers"], "hud": ["frame", "heart", "dash_ring", "seed_icon", "boss_plate", "button"]}
	var all_load := true
	for fam in pix_ids:
		for id in pix_ids[fam]:
			var ts := TileSheet.load_sheet(fam, id)
			if not ts.ok or ts.count() == 0 or ts.tex.get_width() != ts.cell.x * ts.cols:
				all_load = false
	_check(all_load, "pixel sheets: terrain, props and hud sheets all load and match their manifest grid")
	_check(not TileSheet.load_sheet("terrain", "no_such_sheet").ok, "pixel sheets: a missing sheet reports not-ok instead of crashing")
	var lip := TileSheet.load_sheet("terrain", "ground_lip")
	_check(lip.index_of("left_cap") == 0 and lip.src(1).position.x == 64.0, "pixel sheets: frames slice by manifest order")
	_check(TileSheet.load_sheet("hud", "frame").nine.has("left"), "pixel sheets: the HUD frame carries its nine-patch margins")
	var lr_t := LevelRenderer.new(null, null)
	lr_t.enable_pixel_art(true)
	_check(lr_t.S.size() == 15, "pixel sheets: the renderer loads all 15 wired sheets when the switch is on")
	var lr_o := LevelRenderer.new(null, null)
	lr_o.enable_pixel_art(false)
	_check(lr_o.S.is_empty() and not lr_o.pix, "pixel sheets: with the switch off nothing loads, so the original art stays the default")
