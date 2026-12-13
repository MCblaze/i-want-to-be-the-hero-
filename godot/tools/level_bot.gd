extends SceneTree
## Playtest bot: plays a level start to finish on the REAL LevelSim by trying a handful of input macros
## on a saved copy of the state, keeping the best one, and repeating (a tiny search, not a trained agent).
## It proves a route exists and measures a LOWER BOUND on play time (it never explores, reads or hesitates).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path godot --script res://tools/level_bot.gd -- [level.json] [--max-min=25] [--quiet]

const DT := 1.0 / 60.0
const STEP := 8          # real frames played per decision
const HORIZON := 30      # frames each candidate is simulated for
const COMMIT := {"jump": 24, "hop": 12, "jumpdash": 26, "jump_stay": 24, "dash": 12, "attack": 14, "stay_attack": 14}
const MACROS := ["run", "jump", "hop", "jumpdash", "dash", "attack", "stay_attack", "back", "stay", "jump_stay"]

var sim: LevelSim
var level_path := "res://levels/sunleaf_1.json"
var max_frames := 60 * 60 * 25
var quiet := false
var start_room := 0
var debug := false
var trace := false
var frames_from := -1
var noise := 0.0  # grows with repeated deaths at the same spot: tries different timings, like a person would
var rng := RandomNumberGenerator.new()
var since_progress_deaths := 0
var progress_x := 0.0
var death_log: Array = []


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.ends_with(".json"):
			level_path = a
		elif a.begins_with("--max-min="):
			max_frames = 60 * 60 * int(a.substr(10))
		elif a == "--quiet":
			quiet = true
		elif a.begins_with("--frames-from="):
			frames_from = int(a.substr(14))
		elif a == "--trace":
			trace = true
		elif a == "--debug":
			debug = true
		elif a.begins_with("--start-room="):
			start_room = int(a.substr(13))
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/manifest.json"))
	var lvl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(level_path))
	rng.seed = 7
	sim = LevelSim.new(manifest, lvl)
	sim.start_game()
	if start_room > 0:
		sim.player.x = start_room * 1280.0 + 60.0
		sim.player.checkpoint_x = sim.player.x
		if start_room >= 21:
			sim.collect_spark()
	var frames := 0
	var best_x := 0.0
	var best_x_frame := 0
	var room_time: Dictionary = {}
	var hp_lost := 0
	var last_hp := sim.player.health
	var result := "TIMEOUT"
	var stuck_at := -1.0
	while frames < max_frames:
		var m := _choose()
		if trace and frames % 30 == 0:
			print("T t=%.1f x=%.0f y=%.0f vy=%.0f grounded=%s macro=%s" % [frames / 60.0, sim.player.x, sim.player.y, sim.player.vy, sim.player.grounded, m])
		var before_deaths := sim.deaths
		var px := sim.player.x
		var py := sim.player.y
		var steps := COMMIT.get(m, STEP) as int
		for f in steps:
			px = sim.player.x
			py = sim.player.y
			sim.update(DT, _input(m, f))
			sim.sound_events.clear()
			frames += 1
			if frames_from >= 0 and frames / 60 >= frames_from and frames / 60 < frames_from + 5:
				var near := []
				for e in sim.enemies:
					if absf(e.x - sim.player.x) < 300.0:
						near.append("th@%.0f,%.0f a=%s hp=%d vx=%.0f" % [e.x, e.y, e.alive, e.health, e.vx])
				print("F %d x=%.0f y=%.0f vy=%.0f vx=%.0f hp=%d inv=%.2f deaths=%d grounded=%s macro=%s %s" % [frames, sim.player.x, sim.player.y, sim.player.vy, sim.player.vx, sim.player.health, sim.player.invulnerable, sim.deaths, sim.player.grounded, m, str(near)])
			if sim.state != "playing":
				break
		if debug and sim.deaths > before_deaths:
			print("DEATH t=%.1f from %.0f,%.0f macro=%s hp_before=%d respawn_at=%.0f,%.0f" % [frames / 60.0, px, py, m, last_hp, sim.player.x, sim.player.y])
		if sim.deaths > before_deaths:
			since_progress_deaths += sim.deaths - before_deaths
			noise = minf(900.0, 120.0 * since_progress_deaths)
		if sim.player.x > progress_x + 250.0:
			progress_x = sim.player.x
			since_progress_deaths = 0
			noise = 0.0
		if sim.deaths > before_deaths and death_log.size() < 40:
			death_log.append("x=%.0f y=%.0f t=%.0f macro=%s" % [px, py, frames / 60.0, m])
		if debug and sim.player.health < last_hp:
			var near := []
			for e in sim.extras:
				if absf(e.x - sim.player.x) < 200.0:
					near.append("%s(%s) at %.0f,%.0f" % [e.t, e.state, e.x, e.y])
			for e in sim.enemies:
				if e.alive and absf(e.x - sim.player.x) < 200.0:
					near.append("thornling at %.0f,%.0f" % [e.x, e.y])
			print("HIT t=%.1f hp %d->%d player %.0f,%.0f macro=%s near=%s shots=%d" % [frames / 60.0, last_hp, sim.player.health, sim.player.x, sim.player.y, m, str(near), sim.shots.size()])
		if sim.player.health < last_hp:
			hp_lost += last_hp - sim.player.health
		last_hp = sim.player.health
		var room := int(sim.player.x / 1280.0)
		if sim.player.x > best_x:
			best_x = sim.player.x
			best_x_frame = frames
		if not room_time.has(room):
			room_time[room] = frames / 60.0
		if sim.state == "won":
			result = "WON"
			break
		if frames - best_x_frame > 60 * 90:
			result = "STUCK"
			stuck_at = best_x
			break
	var lines := []
	lines.append("BOT RESULT: %s level=%s" % [result, level_path])
	lines.append("time %.1f s (%.1f min) | deaths %d | health lost %d | seeds %d/%d | thornlings+extras beaten %d | boss hp %d | furthest x %.0f of %.0f" % [
		frames / 60.0, frames / 3600.0, sim.deaths, hp_lost, sim.seeds_collected, sim.seeds.size(), sim.player.defeated, sim.boss.health, best_x, sim.world_width])
	if result == "STUCK":
		lines.append("STUCK at x=%.0f (room %d), y=%.0f" % [stuck_at, int(stuck_at / 1280.0), sim.player.y])
	var rooms := []
	for r in room_time.keys():
		rooms.append("%d:%.0f" % [r, room_time[r]])
	lines.append("first time in room (s): " + " ".join(rooms))
	if death_log.size() > 0:
		lines.append("deaths at: " + " | ".join(death_log))
	for l in lines:
		print(l)
	quit(0 if result == "WON" else 1)


func _input(m: String, f: int) -> Dictionary:
	match m:
		"run": return {"right": true}
		"jump": return {"right": true, "jump": f < 34, "jump_pressed": f == 0}
		"hop": return {"right": true, "jump": f < 8, "jump_pressed": f == 0}
		"jumpdash": return {"right": true, "jump": f < 34, "jump_pressed": f == 0, "dash_pressed": f == 10}
		"dash": return {"right": true, "dash_pressed": f == 0}
		"attack": return {"right": true, "attack_pressed": f == 0 or f == 12}
		"stay_attack": return {"attack_pressed": f == 0 or f == 12}
		"back": return {"left": true}
		"jump_stay": return {"jump": f < 34, "jump_pressed": f == 0}
	return {}


func _score(base: Dictionary) -> float:
	var p := sim.player
	var s := p.x
	if sim.deaths > int(base["deaths"]):
		s -= 6000.0
	s -= 350.0 * maxi(0, int(base["health"]) - p.health)
	s += 60.0 * (p.defeated - int(base["defeated"]))
	s += 400.0 * (sim.seeds_collected - int(base["seeds"]))
	s += 700.0 * (int(base["boss"]) - sim.boss.health)
	if sim.state == "won":
		s += 20000.0
	# staying on solid ground is better than being mid-air at the end of the horizon
	if not p.grounded:
		s -= 25.0
	if p.y > 640.0 and p.vy > 0.0 and not _over_safe_floor():
		s -= 6000.0  # falling below the ground line over a pit: the lookahead ends before the kill plane, so treat it as death
	return s


func _choose() -> String:
	var saved := sim.save_state()
	var base := {"deaths": sim.deaths, "health": sim.player.health, "defeated": sim.player.defeated,
		"seeds": sim.seeds_collected, "boss": sim.boss.health}
	var best := "run"
	var best_score := -1e18
	for m in MACROS:
		if (m == "dash" or m == "jumpdash") and not sim.player.has_spark:
			continue
		for f in HORIZON:
			var inp := _input(m, f) if f < 24 else _input("run", f)
			sim.update(DT, inp)
			sim.sound_events.clear()
			if sim.state != "playing":
				break
		var sc := _score(base)
		if noise > 0.0:
			sc += rng.randf() * noise
		if m == "run":
			sc += 5.0  # tie-break towards the plain move
		if sc > best_score:
			best_score = sc
			best = m
		sim.load_state(saved)
	return best


func _over_safe_floor() -> bool:
	var p := sim.player
	for pl in sim.platforms:
		if p.x + p.w > pl.x and p.x < pl.x + pl.w and pl.y >= p.y + p.h - 4.0 and pl.y < 760.0:
			return true
	return false
