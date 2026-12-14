extends SceneTree
## Playtest bot: plays a level start to finish on the REAL LevelSim by trying a handful of input macros
## on a saved copy of the state, keeping the best one, and repeating (a tiny search, not a trained agent).
## It proves a route exists and measures a LOWER BOUND on play time (it never explores, reads or hesitates).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path godot --script res://tools/level_bot.gd -- [level.json] [--max-min=25] [--quiet]
## `--sky` plays the optional route instead: collect the 3 sky beans, plant them at the Spring Pool, climb the beanstalk, ride the
## Sky Skyway and drop down to the main path. It prints `BOT SKY RESULT: WON` or an honest FAILED/UNVERIFIED with where it got stuck.
## (Phases: beans = normal progress scoring plus a bean bonus, then go-to targets scored by distance to the next platform.)

const DT := 1.0 / 60.0
const STEP := 8          # real frames played per decision
const HORIZON := 30      # frames each candidate is simulated for
const COMMIT := {"jump": 24, "hop": 12, "jumpdash": 26, "jump_stay": 24, "dash": 12, "attack": 14, "stay_attack": 14, "jumpl": 24, "hopl": 12, "jump_m": 24, "jump_s": 24, "jumpl_s": 24, "jumpr_s": 24}
const MACROS := ["run", "jump", "hop", "jumpdash", "dash", "attack", "stay_attack", "back", "stay", "jump_stay"]
const SKY_MACROS := ["run", "jump", "hop", "back", "stay", "jump_stay", "jumpl", "hopl", "attack", "jump_m", "jump_s", "jumpl_s", "jumpr_s"]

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
var sky := false
var give_beans := false
var plan_fail_x := -1.0
var plan_fail_y := -1.0
var plan_inputs: Array = []   # sky mode: a found hop (walk, jump, steer) played frame by frame
var stall := 0
var stall_x := -1.0
var stall_y := -1.0
var last_follow: Dictionary = {}
var goal: Dictionary = {}     # sky mode: {"type": "goto", "x0", "x1", "y"} (stand on a surface) or empty = normal progress
var sky_phase := "beans"
var sky_targets: Array = []   # [x0, x1, y, label]
var sky_idx := 0
var sky_retries := 0
var sky_log: Array = []
var sky_wait := 0
var sky_sig := ""
var sky_sig_frame := 0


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
		elif a == "--sky":
			sky = true
		elif a == "--give-beans":
			give_beans = true  # tuning aid only; the result line says so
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
	if give_beans:
		for b in sim.beans:
			b.taken = true
		sim.beans_collected = sim.beans.size()
	var frames := 0
	var best_x := 0.0
	var best_x_frame := 0
	var room_time: Dictionary = {}
	var hp_lost := 0
	var last_hp := sim.player.health
	var result := "TIMEOUT"
	var stuck_at := -1.0
	while frames < max_frames:
		if sky:
			var r := _sky_step()
			if r == "WON":
				result = "SKY_WON"
				break
			if r == "STUCK":
				result = "SKY_STUCK"
				break
			var sig := "%s/%d/%d/%s" % [sky_phase, sky_idx, sim.beans_collected, sim.stalk_planted]
			if sig != sky_sig:
				sky_sig = sig
				sky_sig_frame = frames
			elif frames - sky_sig_frame > 60 * 150:
				result = "SKY_STUCK"
				break
		if sky and not goal.is_empty():
			if absf(sim.player.x - stall_x) < 3.0 and absf(sim.player.y - stall_y) < 3.0:
				stall += 1
			else:
				stall = 0
			stall_x = sim.player.x
			stall_y = sim.player.y
		else:
			stall = 0
		var m := _choose()
		if trace and frames % 30 == 0:
			print("T t=%.1f x=%.0f y=%.0f vy=%.0f grounded=%s macro=%s" % [frames / 60.0, sim.player.x, sim.player.y, sim.player.vy, sim.player.grounded, m])
		if debug and sky and sky_phase != "climb" and (frames / 8) % 25 == 0:
			print("P t=%.1f phase=%s x=%.0f y=%.0f beans=%d goal=%s" % [frames / 60.0, sky_phase, sim.player.x, sim.player.y, sim.beans_collected, str(goal)])
		if debug and sky and sky_phase == "climb":
			print("D t=%.1f x=%.0f y=%.0f vy=%.0f gr=%s macro=%s target=%d goal=%s" % [frames / 60.0, sim.player.x, sim.player.y, sim.player.vy, sim.player.grounded, m, sky_idx, str(goal)])
		var before_deaths := sim.deaths
		var px := sim.player.x
		var py := sim.player.y
		var steps := plan_inputs.size() if m == "plan" else COMMIT.get(m, STEP) as int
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
		if sky and sky_phase == "won":
			result = "SKY_WON"
			break
		if not sky and frames - best_x_frame > 60 * 90:
			result = "STUCK"
			stuck_at = best_x
			break
	var lines := []
	if sky:
		var sky_seeds := 0
		for sd in sim.seeds:
			if sd.taken and sd.y < 400.0:
				sky_seeds += 1
		var verdict := "WON" if result == "SKY_WON" else ("FAILED (%s)" % result)
		lines.append("BOT SKY RESULT: %s phase=%s target=%d/%d retries=%d" % [verdict, sky_phase, sky_idx, sky_targets.size(), sky_retries])
		if give_beans:
			lines.append("NOTE: --give-beans was used (tuning run, the beans were NOT collected by the bot)")
		lines.append("sky: beans %d/3 planted=%s grown=%s | sky seeds %d | hearts %d/2 | sky orb lit %s | deaths %d | time %.1f s | final x=%.0f y=%.0f grounded=%s" % [
			sim.beans_collected, sim.stalk_planted, sim.stalk_done(), sky_seeds, sim.hearts_collected, _sky_orb_lit(), sim.deaths, frames / 60.0, sim.player.x, sim.player.y, sim.player.grounded])
		if result != "SKY_WON":
			lines.append("STUCK in phase '%s' at target %d of %d, x=%.0f y=%.0f" % [sky_phase, sky_idx, sky_targets.size(), sim.player.x, sim.player.y])
		for l in sky_log:
			lines.append("  " + l)
		for l in lines:
			print(l)
		quit(0 if result == "SKY_WON" else 1)
		return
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
	if m == "plan":
		return plan_inputs[f] if f < plan_inputs.size() else {}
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
		"jump_m": return {"right": true, "jump": f < 20, "jump_pressed": f == 0}
		"jump_s": return {"right": true, "jump": f < 28, "jump_pressed": f == 0}
		"jumpl_s": return {"left": f < 12, "jump": f < 34, "jump_pressed": f == 0}
		"jumpr_s": return {"right": f < 12, "jump": f < 34, "jump_pressed": f == 0}
		"jumpl": return {"left": true, "jump": f < 34, "jump_pressed": f == 0}
		"hopl": return {"left": true, "jump": f < 8, "jump_pressed": f == 0}
	return {}


func _score(base: Dictionary) -> float:
	var p := sim.player
	if not goal.is_empty():
		return _goto_score(base)
	var s := p.x
	if sky:
		s += 900.0 * (sim.beans_collected - int(base["beans"]))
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
	if sky and (sky_phase == "climb" or sky_phase == "backtrack") and not goal.is_empty() and float(goal["y"]) < 600.0 and sim.player.grounded:
		if _find_plan():
			return "plan"
	var saved := sim.save_state()
	var base := {"deaths": sim.deaths, "health": sim.player.health, "defeated": sim.player.defeated,
		"seeds": sim.seeds_collected, "boss": sim.boss.health, "beans": sim.beans_collected}
	var best := "run"
	var best_score := -1e18
	for m in (SKY_MACROS if sky else MACROS):
		if (m == "dash" or m == "jumpdash") and not sim.player.has_spark:
			continue
		if m == "stay" and not goal.is_empty():
			var pc0 := sim.player.x + sim.player.w / 2.0
			if pc0 < float(goal["x0"]) or pc0 > float(goal["x1"]):
				continue  # waiting is only a candidate once the hero is over the target (else the follow-through makes it look as good as walking and the bot idles)
		var horizon := HORIZON if goal.is_empty() else 52  # sky goals: follow through to the landing
		var pcx := sim.player.x + sim.player.w / 2.0
		var follow := {"right": true}
		if not goal.is_empty():
			var gx0 := float(goal["x0"])
			var gx1 := float(goal["x1"])
			follow = {"right": pcx < gx0, "left": pcx > gx1}
			last_follow = follow
		var mid_err := 0.0
		for f in horizon:
			if not goal.is_empty() and f == 12:
				mid_err = _goto_err()  # progress after 12 frames, the same for every macro (waiting then walking must not look as good as walking)
			var inp := _input(m, f) if f < 24 else (_input("run", f) if goal.is_empty() else follow)
			sim.update(DT, inp)
			sim.sound_events.clear()
			if sim.state != "playing":
				break
		var sc := _score(base) - 1.0 * mid_err
		if not goal.is_empty() and stall >= 3:
			sc += rng.randf() * 120.0 * stall  # not getting anywhere: try something else, like a person would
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


# ---- sky mode ----

func _sky_orb_lit() -> bool:
	for c in sim.checkpoints:
		if c["sky"] and c["lit"]:
			return true
	return false


func _goto_err() -> float:
	var p := sim.player
	var pcx := p.x + p.w / 2.0
	var dx := maxf(0.0, maxf(float(goal["x0"]) - pcx, pcx - float(goal["x1"])))
	return dx + 1.5 * absf(p.y + p.h - float(goal["y"]))


func _goto_score(base: Dictionary) -> float:
	var p := sim.player
	var s := -_goto_err()
	if sim.deaths > int(base["deaths"]):
		s -= 6000.0
	s -= 350.0 * maxi(0, int(base["health"]) - p.health)
	s += 400.0 * (sim.beans_collected - int(base["beans"]))
	if not p.grounded:
		s -= 25.0
	if p.y > 640.0 and p.vy > 0.0 and not _over_safe_floor():
		s -= 6000.0
	return s


func _sky_build_targets() -> void:
	sky_targets.clear()
	var leaves: Array = []
	var clouds: Array = []
	for l in sim.lplats:
		if l.kind == "leaf":
			leaves.append(l)
		elif l.kind == "cloud":
			clouds.append(l)
	leaves.sort_custom(func(a, b): return a.idx < b.idx)
	clouds.sort_custom(func(a, b): return a.x < b.x)
	for l in leaves:
		sky_targets.append([l.x, l.x + l.w, l.y, "leaf %d" % l.idx])
	for i in clouds.size():
		sky_targets.append([clouds[i].x, clouds[i].x + clouds[i].w, clouds[i].y, "cloud %d" % i])
	var last = clouds[clouds.size() - 1]
	sky_targets.append([last.x + last.w + 20.0, last.x + last.w + 200.0, 620.0, "drop to the main path"])


## Decides the current goal. Returns "WON" when the sky route is finished.
func _sky_step() -> String:
	var p := sim.player
	var pcx := p.x + p.w / 2.0
	if sky_targets.is_empty():
		_sky_build_targets()
	match sky_phase:
		"beans":
			goal = {}
			if sim.beans_collected >= 3:
				sky_phase = "plant"
			else:
				for b in sim.beans:
					if not b.taken and p.x > b.x + 350.0:
						sky_phase = "backtrack"  # walked past a bean without taking it: go back for it
		"backtrack":
			var miss = null
			for b in sim.beans:
				if not b.taken and b.x < p.x + 200.0 and (miss == null or b.x > miss.x):
					miss = b
			if miss == null:
				sky_phase = "plant" if sim.beans_collected >= 3 else "beans"
				goal = {}
			else:
				# stand on the surface under the bean if there is one (hop plan), else just reach its height
				var surf: float = miss.y + 40.0
				for l in sim.lplats:
					if l.kind in ["ledge", "oneway"] and l.x - 40.0 < miss.x and l.x + l.w + 40.0 > miss.x and l.y > miss.y + 15.0 and l.y - miss.y < 200.0:
						surf = minf(surf if surf > miss.y + 41.0 else 1e9, l.y)
				goal = {"x0": miss.x - 6.0, "x1": miss.x + 28.0, "y": surf}
		"plant":
			goal = {"x0": float(sim.pool["x"]) + 40.0, "x1": float(sim.pool["x"]) + float(sim.pool["w"]) - 40.0, "y": 620.0}
			if sim.stalk_planted:
				sky_phase = "grow"
				sky_log.append("planted at t=%.1f s" % sim.level_time)
		"grow":
			goal = {"x0": float(sim.pool["x"]) + 40.0, "x1": float(sim.pool["x"]) + float(sim.pool["w"]) - 40.0, "y": 620.0}
			if sim.stalk_done():
				sky_phase = "climb"
				sky_idx = 0
				sky_log.append("stalk grown at t=%.1f s" % sim.level_time)
	if sky_phase == "climb":
		var t: Array = sky_targets[sky_idx]
		var onground := p.grounded and absf(p.y + p.h - float(t[2])) < 3.0 and pcx >= float(t[0]) - 2.0 and pcx <= float(t[1]) + 2.0
		if onground:
			sky_log.append("reached %s at t=%.1f s" % [t[3], sim.level_time])
			sky_idx += 1
			if sky_idx >= sky_targets.size():
				sky_phase = "won"
				return "WON"
			t = sky_targets[sky_idx]
		elif p.grounded and p.y + p.h >= 618.0 and sky_idx > 0 and sky_idx < sky_targets.size() - 1:
			sky_retries += 1
			sky_log.append("fell back to the ground at target %d (%s), retry %d" % [sky_idx, sky_targets[sky_idx][3], sky_retries])
			sky_idx = 0
			t = sky_targets[0]
		goal = {"x0": float(t[0]) + 4.0, "x1": float(t[1]) - 4.0, "y": float(t[2])}
		if sky_retries > 25:
			return "STUCK"
	return ""


## Sky climb: search small hop plans (walk a few frames, jump with a chosen hold, steer for a while) on saved copies of the state and
## keep the first one that lands on the target platform. Normal jumps and moves only, like the unit test for the stalk.
func _goal_reached() -> bool:
	var p := sim.player
	var pcx := p.x + p.w / 2.0
	return p.grounded and absf(p.y + p.h - float(goal["y"])) < 3.0 and pcx >= float(goal["x0"]) and pcx <= float(goal["x1"])


func _find_plan() -> bool:
	var p0 := sim.player
	if absf(p0.x - plan_fail_x) < 2.0 and absf(p0.y - plan_fail_y) < 2.0:
		return false  # already searched from this exact spot without success
	var saved := sim.save_state()
	var gcx := (float(goal["x0"]) + float(goal["x1"])) / 2.0
	var first := 1 if gcx >= p0.x + p0.w / 2.0 else -1
	for dir in [first, -first]:
		for walk in ([0, 6, 12, 20, 30, 45, 60, 80] if sky_phase == "climb" else [0, 12, 30, 60]):
			for hold in ([34, 28, 22, 16, 10] if sky_phase == "climb" else [34, 22]):
				for steer in ([14, 24, 40, 90] if sky_phase == "climb" else [24, 90]):
					var seq: Array = []
					for f in walk:
						seq.append({"right": dir > 0, "left": dir < 0})
					for f in 80:
						var held: bool = f < steer
						seq.append({"right": dir > 0 and held, "left": dir < 0 and held, "jump": f < hold, "jump_pressed": f == 0})
					sim.load_state(saved)
					var used := 0
					var ok := false
					for i in seq.size():
						sim.update(DT, seq[i])
						sim.sound_events.clear()
						used = i + 1
						if sim.state != "playing" or sim.deaths > int(saved["s"][6]):
							break
						if i > walk + 6 and (_goal_reached() or sim.beans_collected > int(saved["sk"][2])):
							ok = true
							break
					if ok:
						sim.load_state(saved)
						plan_inputs = seq.slice(0, used)
						return true
	sim.load_state(saved)
	plan_fail_x = p0.x
	plan_fail_y = p0.y
	return false
