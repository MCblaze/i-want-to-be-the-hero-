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
	_test_round2(manifest)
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
	_check(s.seeds.size() == 16 and s.checkpoints.size() >= 15, "level: seeds (11 + 5 sky seeds) and checkpoints loaded")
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
	_check(lr_t.S.size() == 20, "pixel sheets: the renderer loads the 15 round-1 sheets plus 5 round-2 prop sheets (keeper not drawn yet) when the switch is on")
	var lr_o := LevelRenderer.new(null, null)
	lr_o.enable_pixel_art(false)
	_check(lr_o.S.is_empty() and not lr_o.pix, "pixel sheets: with the switch off nothing loads, so the original art stays the default")


# ---------------------------------------------------------------- round 2: dream orbs, Heartbloom, sky beans, Spring Pool, beanstalk, Keeper, Sky Skyway

func _step(s: LevelSim, n: int, inp: Dictionary = {}) -> void:
	for i in n:
		s.update(1.0 / 60.0, inp)


func _at(s: LevelSim, x: float, y: float) -> void:
	s.player.x = x
	s.player.y = y
	s.player.vx = 0.0
	s.player.vy = 0.0
	s.player.invulnerable = 99.0


func _take_beans(s: LevelSim, n: int) -> void:
	for i in n:
		_at(s, s.beans[i].x - 8.0, s.beans[i].y - 30.0)
		_step(s, 1)


func _plant(s: LevelSim) -> void:
	_take_beans(s, 3)
	_at(s, float(s.pool["x"]) + 60.0, float(s.pool["y"]) - s.player.h)
	_step(s, 2)


## Brute-force one hop with normal jump inputs (walk a few frames, jump, steer): true if some pattern lands on `target`.
func _hop(s: LevelSim, target: Rect2) -> bool:
	var snap := s.save_state()
	for dir in [1, -1]:
		for walk in [0, 6, 12, 20, 30]:
			for steer in [18, 28, 40, 90]:
				s.load_state(snap)
				for f in walk:
					s.update(1.0 / 60.0, {"right": dir > 0, "left": dir < 0})
				for f in 120:
					var held: bool = f < steer
					s.update(1.0 / 60.0, {"right": dir > 0 and held, "left": dir < 0 and held, "jump": f < 34, "jump_pressed": f == 0})
					s.player.invulnerable = 99.0
					if f > 20 and s.player.grounded:
						break
				var p := s.player
				if p.grounded and absf(p.y + p.h - target.position.y) < 3.0 and p.x + p.w > target.position.x and p.x < target.end.x:
					return true
	s.load_state(snap)
	return false


func _test_round2(manifest: Dictionary) -> void:
	var s := _level_sim(manifest)
	_check(s.beans.size() == 3 and s.hearts.size() == 2 and s.beans_collected == 0 and s.hearts_collected == 0, "round2: level has 3 sky beans and exactly 2 Heartblooms")
	_check(not s.pool.is_empty() and not s.npc.is_empty() and s.leaf_count == 5 and not s.stalk_planted, "round2: pool, Keeper and a 5-leaf stalk are loaded and dormant")
	# ---- dream orb: burst timer on touch, counts down, survives save/load
	var cp0: Dictionary = s.checkpoints[0]
	_check(float(cp0["orb_burst_t"]) == 0.0 and not cp0["lit"], "orb: unlit and not bursting at the start")
	_at(s, float(cp0["x"]) + 5.0, 540.0)
	_step(s, 1)
	_check(cp0["lit"] and float(cp0["orb_burst_t"]) == LevelSim.ORB_BURST and s.cp_index == 0, "orb: touching a checkpoint lights it and starts the 0.5 s burst timer")
	var snap0 := s.save_state()
	_step(s, 12)
	var mid_t := float(cp0["orb_burst_t"])
	s.load_state(snap0)
	_check(float(s.checkpoints[0]["orb_burst_t"]) == float(snap0["ob"][0]) and float(s.checkpoints[0]["orb_burst_t"]) > mid_t, "orb: the burst timer is part of save_state/load_state")
	var rings := 0
	var motes := 0
	for pt in s.particles:
		if pt.get("kind", "") == "ring":
			rings += 1
		elif pt.get("kind", "") == "glow":
			motes += 1
	var chime := 0
	for ev in s.sound_events:
		if ev[3] == "sine" and ev[1] > ev[0]:
			chime += 1
	_check(rings >= 2 and motes >= 8 and chime >= 2, "orb: lighting plays ring + spiral particles and a rising chime (%d rings, %d motes, %d rising notes)" % [rings, motes, chime])
	_step(s, 40)
	_check(float(s.checkpoints[0]["orb_burst_t"]) == 0.0, "orb: the burst ends after about half a second")
	# the sky orb lights only when touched, not when the hero passes below it
	var sky_i := -1
	for i in s.checkpoints.size():
		if s.checkpoints[i]["sky"]:
			sky_i = i
	var sky: Dictionary = s.checkpoints[sky_i]
	_at(s, float(sky["x"]) + 3.0, 540.0)
	_step(s, 2)
	_check(not sky["lit"], "orb: running under the sky orb on the ground does not light it")
	_at(s, float(sky["x"]) - 19.0, float(sky["y"]))
	_step(s, 1)
	_check(sky["lit"] and s.player.checkpoint_x == float(sky["x"]) - 30.0 and s.player.checkpoint_y == float(sky["y"]), "orb: the sky orb lights on touch and becomes the respawn point")
	# ---- Heartbloom: heal +1 capped, persists across respawn, never consumed at full health
	var h := _level_sim(manifest)
	var hb: LevelSim.Heart = h.hearts[1]
	h.player.health = 3
	_at(h, hb.x, hb.y)
	_step(h, 1)
	_check(hb.taken and h.player.health == 4 and h.hearts_collected == 1, "heart: heals +1 (3 -> 4) and is taken")
	var rr := 0
	for pt in h.particles:
		if pt.get("kind", "") == "ring":
			rr += 1
	_check(rr >= 1 and h.sound_events.size() >= 3, "heart: sparkle ring/spiral particles and a sound event are produced")
	h.respawn_player()
	_check(hb.taken and h.hearts_collected == 1, "heart: the taken flag persists across death and respawn (like seeds)")
	var h2 := _level_sim(manifest)
	var hb2: LevelSim.Heart = h2.hearts[1]
	h2.player.health = h2.player.max_health - 1
	_at(h2, hb2.x, hb2.y)
	_step(h2, 1)
	_check(h2.player.health == h2.player.max_health and hb2.taken, "heart: heal is capped at the player's maximum health")
	var h3 := _level_sim(manifest)
	var hb3: LevelSim.Heart = h3.hearts[0]
	_at(h3, hb3.x, hb3.y)
	_step(h3, 30)
	_check(not hb3.taken and h3.hearts_collected == 0 and h3.player.health == h3.player.max_health, "heart: at full health it is NOT consumed (never wasted), it only sparkles")
	_at(h3, hb3.x, hb3.y)
	h3.player.health = 2
	_step(h3, 1)
	_check(hb3.taken and h3.player.health == 3, "heart: the same bloom can still be collected later when hurt")
	_check(h3.enemies.is_empty() and h3.hearts.size() == 2, "heart: the heart list is fixed level data, nothing drops hearts")
	# ---- sky beans: pickup, counter, persistence
	var b := _level_sim(manifest)
	_at(b, b.beans[0].x - 8.0, b.beans[0].y - 30.0)
	_step(b, 1)
	_check(b.beans[0].taken and b.beans_collected == 1 and b.seeds_collected == 0, "beans: pickup counts in its own counter (not the Hero Seeds)")
	b.respawn_player()
	_check(b.beans[0].taken and b.beans_collected == 1, "beans: taken flags persist across death and respawn")
	_step(b, 20)
	_check(b.beans_collected == 1, "beans: a taken bean cannot be taken twice")
	# ---- Spring Pool + beanstalk
	var p := _level_sim(manifest)
	_take_beans(p, 2)
	_at(p, float(p.pool["x"]) + 60.0, float(p.pool["y"]) - p.player.h)
	_step(p, 60)
	_check(not p.stalk_planted and p.platforms.size() == p.lplats.size() - p.leaf_count, "pool: with only 2 beans nothing happens, the pool stays dormant")
	_take_beans(p, 3)
	_at(p, float(p.pool["x"]) - 120.0, float(p.pool["y"]) - p.player.h)
	_step(p, 5)
	_check(not p.stalk_planted, "pool: with 3 beans, standing outside the pool does not plant")
	_at(p, float(p.pool["x"]) + 60.0, float(p.pool["y"]) - p.player.h)
	p.sound_events.clear()
	_step(p, 1)
	_check(p.stalk_planted and p.stalk_grow_t <= 1.0 / 60.0 + 1e-6, "pool: entering with 3 beans plants the stalk automatically (no input)")
	_check(p.sound_events.size() >= 2 and p.particles.size() >= 20, "pool: planting plays splash particles and sound events")
	# growth timeline: leaf i is solid from grow_t >= 4 s * (i + 1) / 5
	var solid := func() -> int:
		var n := 0
		for l in p.lplats:
			if l.kind == "leaf" and l.in_world and p.platforms.has(l):
				n += 1
		return n
	_step(p, 30)
	_check(solid.call() == 0, "stalk: no leaf is solid at 0.5 s (first segment is at 0.8 s)")
	_step(p, 20)
	_check(solid.call() == 1, "stalk: the first leaf is solid at 0.85 s")
	_step(p, 100)
	_check(solid.call() == 3 and not p.stalk_done(), "stalk: three leaves at 2.5 s, still growing")
	_step(p, 100)
	_check(solid.call() == 5 and p.stalk_done(), "stalk: all five leaves are solid after about 4 s")
	# leaves are solid only after their segment has grown (checked by dropping the hero on the top leaf)
	var q := _level_sim(manifest)
	_take_beans(q, 3)
	_at(q, float(q.pool["x"]) + 60.0, float(q.pool["y"]) - q.player.h)
	_step(q, 2)
	var top: LevelSim.LPlat = q.lplats[q.lplats.size() - 1]
	var tx := top.x + top.w / 2.0 - q.player.w / 2.0
	_at(q, tx, top.y - 100.0)
	_step(q, 40)
	_check(q.player.y + q.player.h > top.y + 20.0, "stalk: a leaf that has not grown yet lets the hero fall through")
	var q2 := _level_sim(manifest)
	_take_beans(q2, 3)
	_at(q2, float(q2.pool["x"]) + 60.0, float(q2.pool["y"]) - q2.player.h)
	_step(q2, 2 + 260)
	var top2: LevelSim.LPlat = q2.lplats[q2.lplats.size() - 1]
	_at(q2, top2.x + top2.w / 2.0 - q2.player.w / 2.0, top2.y - 100.0)
	_step(q2, 40)
	_check(q2.player.grounded and absf(q2.player.y + q2.player.h - top2.y) < 2.0, "stalk: a grown leaf holds the hero who lands on it")
	# a one-way leaf: jump up through it from underneath
	var l0: LevelSim.LPlat = null
	for l in q2.lplats:
		if l.kind == "leaf" and l.idx == 0:
			l0 = l
	_at(q2, l0.x + 4.0, l0.y + 20.0)
	q2.player.vy = -600.0
	_step(q2, 3)
	_check(q2.player.y < l0.y + 20.0 - 10.0, "stalk: leaves are one-way (the hero jumps up through them)")
	# the stalk persists across death
	var q3 := _level_sim(manifest)
	_take_beans(q3, 3)
	_at(q3, float(q3.pool["x"]) + 60.0, float(q3.pool["y"]) - q3.player.h)
	_step(q3, 270)
	q3.respawn_player()
	var after := 0
	for pf in q3.platforms:
		if pf is LevelSim.LPlat and pf.kind == "leaf":
			after += 1
	_check(q3.stalk_planted and after == 5, "stalk: the grown stalk survives a death and respawn")
	# the hero can climb with normal jumps (brute-force over simple input patterns)
	var c := _level_sim(manifest)
	_take_beans(c, 3)
	_at(c, float(c.pool["x"]) + 60.0, float(c.pool["y"]) - c.player.h)
	_step(c, 270)
	_at(c, c.stalk_x - 60.0, 620.0 - c.player.h)
	_step(c, 10)
	var climbed := true
	var where := ""
	var rects: Array = []
	for l in c.lplats:
		if l.kind == "leaf":
			rects.append(Rect2(l.x, l.y, l.w, l.h))
	var first_cloud: LevelSim.LPlat = null
	for l in c.lplats:
		if l.kind == "cloud" and (first_cloud == null or l.x < first_cloud.x):
			first_cloud = l
	rects.append(Rect2(first_cloud.x, first_cloud.y, first_cloud.w, first_cloud.h))
	for i in rects.size():
		if not _hop(c, rects[i]):
			climbed = false
			where = "hop %d" % i
			break
	_check(climbed, "stalk: normal jumps climb ground -> leaf 1..5 -> first skyway cloud (%s)" % ("all 6 hops" if climbed else "failed at " + where))
	# ---- Keeper lines
	var k := _level_sim(manifest)
	_at(k, float(k.npc["x"]) - 100.0, 540.0)
	_step(k, 1)
	_check(k.keeper_line() == "Sky beans grow where the spring runs. Find 3, bring them to my pool. (0/3)", "keeper: line with 0 beans")
	k.beans[0].taken = true
	k.beans[1].taken = true
	k.beans_collected = 2
	_check(k.keeper_line().ends_with("(2/3)"), "keeper: line with 2 beans shows the count")
	k.beans[2].taken = true
	k.beans_collected = 3
	_check(k.keeper_line() == "That's all three! Drop them in the water.", "keeper: line with 3 beans, not yet planted")
	_at(k, float(k.pool["x"]) + 60.0, float(k.pool["y"]) - k.player.h)
	_step(k, 2)
	_at(k, float(k.npc["x"]) - 100.0, 540.0)
	_check(k.stalk_planted and k.keeper_line() == "Stand back... it's growing!", "keeper: line while the stalk grows")
	_step(k, 270)
	_check(k.keeper_line() == "Climb the leaves. The skyway has treasures above the canopy.", "keeper: line once the stalk is grown")
	_at(k, float(k.npc["x"]) - 300.0, 540.0)
	_check(k.keeper_line() == "", "keeper: silent when the hero is more than 220 px away")
	_at(k, float(k.npc["x"]) + 219.0 - k.player.w / 2.0, 540.0)
	_check(k.keeper_line() != "", "keeper: speaks within 220 px")
	var lines := LevelRenderer.new(null, null).wrap_text(k.keeper_text(), 34)
	var wrap_ok := lines.size() >= 2
	for ln in lines:
		wrap_ok = wrap_ok and ln.length() <= 34
	_check(wrap_ok, "keeper: the speech bubble wraps the line to at most 34 characters (%d lines)" % lines.size())
	# ---- skyway: clouds are one-way, hold the hero
	var cl: LevelSim.LPlat = first_cloud
	var w := _level_sim(manifest)
	_at(w, cl.x + 30.0, cl.y + 20.0)
	w.player.vy = -600.0
	_step(w, 3)
	_check(w.player.y < cl.y + 20.0 - 10.0, "skyway: a cloud can be jumped up through")
	_at(w, cl.x + 30.0, cl.y - 100.0)
	_step(w, 40)
	_check(w.player.grounded and absf(w.player.y + w.player.h - cl.y) < 2.0, "skyway: a cloud holds the hero who lands on it")
	# ---- save/load round trip is exact for everything new
	var r := _level_sim(manifest)
	_take_beans(r, 2)
	r.hearts[1].taken = true
	r.hearts_collected = 1
	_step(r, 3)
	_at(r, float(r.checkpoints[1]["x"]) + 5.0, 540.0)
	_step(r, 4)
	var snap := r.save_state()
	var beans_a := r.beans_collected
	var burst_a := float(r.checkpoints[1]["orb_burst_t"])
	_take_beans(r, 3)
	_at(r, float(r.pool["x"]) + 60.0, float(r.pool["y"]) - r.player.h)
	_step(r, 150)
	_check(r.stalk_planted and r.beans_collected == 3, "save: (setup) a later state differs")
	r.load_state(snap)
	var flags_ok := true
	for i in r.beans.size():
		flags_ok = flags_ok and r.beans[i].taken == (i < 2)
	var leaves_in := 0
	for pf in r.platforms:
		if pf is LevelSim.LPlat and pf.kind == "leaf":
			leaves_in += 1
	_check(r.beans_collected == beans_a and flags_ok and not r.stalk_planted and r.stalk_grow_t == 0.0 and leaves_in == 0, "save: beans and an unplanted stalk restore exactly")
	_check(float(r.checkpoints[1]["orb_burst_t"]) == burst_a and r.hearts[1].taken and r.hearts[0].taken == false and r.hearts_collected == 1, "save: orb timers and heart flags restore exactly")
	_take_beans(r, 3)
	_at(r, float(r.pool["x"]) + 60.0, float(r.pool["y"]) - r.player.h)
	_step(r, 100)
	var snap2 := r.save_state()
	var grow_a := r.stalk_grow_t
	_step(r, 200)
	r.load_state(snap2)
	var leaves_b := 0
	for pf in r.platforms:
		if pf is LevelSim.LPlat and pf.kind == "leaf":
			leaves_b += 1
	_check(r.stalk_planted and r.stalk_grow_t == grow_a and leaves_b == 2, "save: a growing stalk (grow_t and its solid leaves) restores exactly")
	_step(r, 200)
	var done_a := r.stalk_done()
	r.load_state(snap2)
	_step(r, 200)
	_check(done_a and r.stalk_done() and r.stalk_grow_t == LevelSim.GROW_TIME, "save: replaying from the snapshot grows the stalk identically")
