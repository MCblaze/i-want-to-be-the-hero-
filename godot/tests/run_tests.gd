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
