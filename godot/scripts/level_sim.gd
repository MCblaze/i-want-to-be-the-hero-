class_name LevelSim
extends GameSim
## Runs a data-driven level (godot/levels/*.json) on top of the parity-tested GameSim.
## The player's moves, the Thornling patrol and the boss are the parent's code. This class adds the new level
## elements: moving, crumbling, one-way and bridge platforms, springs, Hero Seed collectibles, many checkpoints,
## three new enemies (seed-spitter, diver, shield pup) and a configurable boss arena.
## With an empty level it behaves exactly like GameSim (so GameSim(manifest) fixtures are unaffected).

const SPRING_IMPULSE := 1050.0  # rises about 240 px (v^2 / 2g with g = 2300)
const CRUMBLE_STAND := 0.5
const CRUMBLE_RETURN := 3.0
const BRIDGE_LEAD := 0.9
const BRIDGE_STEP := 0.48
const RUN_SLOWDOWN := 0.38  # fraction of the run animation speed removed
const ORB_BURST := 0.5       # seconds a dream orb plays its touch burst
const GROW_TIME := 4.0       # seconds the beanstalk takes to grow after planting
const BEANS_NEEDED := 3
const KEEPER_RANGE := 220.0  # the Keeper speaks when the hero is this close (px)
const ORB_TOUCH := 64.0      # sky orbs light when the hero's centre is this close to the orb centre

class LPlat extends GameSim.Box:
	var kind: String = "ledge"
	var oneway: bool = false
	var ax: String = "x"
	var range_px: float = 0.0
	var period: float = 4.0
	var phase: float = 0.0
	var base_x: float = 0.0
	var base_y: float = 0.0
	var state: String = "idle"
	var timer: float = 0.0
	var in_world: bool = true
	var trigger_x: float = 0.0
	var idx: int = 0
	var group: String = ""

class Spring extends GameSim.Box:
	var squash: float = 0.0

class Seed extends GameSim.Box:
	var taken: bool = false
	var hint: String = ""

class Bean extends GameSim.Box:
	var taken: bool = false
	var hint: String = ""

## Heartbloom: heals +1 when touched while hurt. At full health it is NOT consumed (so it is never wasted); it only sparkles.
class Heart extends GameSim.Box:
	var taken: bool = false
	var hint: String = ""
	var cooldown: float = 0.0   # presentation only (limits the "full health" sparkle)
	var collect_t: float = 99.0  # seconds since it was taken (presentation only)

class Shot extends GameSim.Box:
	var vx: float = 0.0
	var life: float = 0.0

class Extra extends GameSim.Body:
	var t: String = "spitter"
	var health: int = 2
	var alive: bool = true
	var hurt: float = 0.0
	var timer: float = 0.0
	var state: String = "idle"
	var min_x: float = 0.0
	var max_x: float = 0.0
	var home_y: float = 0.0
	var dir: int = -1
	var turn_timer: float = 0.0
	var death_time: float = 0.0
	var telegraph: bool = false

var level: Dictionary = {}
var _loaded: bool = false
var level_time: float = 0.0
var lplats: Array = []
var springs: Array = []
var seeds: Array = []
var shots: Array = []
var extras: Array = []
var checkpoints: Array = []  # {x, y, lit, sky, orb_burst_t}  (dream orbs)
var beans: Array = []
var hearts: Array = []
var beans_collected: int = 0
var hearts_collected: int = 0
var pool: Dictionary = {}    # {x, y, w}: the Spring Pool standing zone
var npc: Dictionary = {}     # {x, y, name}: the Keeper
var stalk_planted: bool = false
var stalk_grow_t: float = 0.0
var stalk_x: float = 0.0     # stem centre
var leaf_count: int = 0
var cp_index: int = -1
var deaths: int = 0
var seeds_collected: int = 0
var bridge_t0: Dictionary = {}  # group -> level_time when the collapse started
var boss_wake_x: float = 4160.0
var arena_min: float = 4110.0
var arena_max: float = 5010.0
var gate: Box = null
var zones: Array = []
var step_dust: float = 0.0
var was_grounded: bool = true
var spring_hold: float = 0.0  # a spring bounce is not cut short when the jump key is let go (the parent cuts rising jumps)


func _init(manifest: Dictionary, lvl: Dictionary = {}) -> void:
	super._init(manifest)
	if not lvl.is_empty():
		_load(lvl)


func _load(lvl: Dictionary) -> void:
	level = lvl
	_loaded = true
	world_width = float(lvl["width"])
	zones = lvl.get("zones", [])
	platforms.clear()
	hazards.clear()
	lplats.clear()
	springs.clear()
	for d in lvl["platforms"]:
		var p := LPlat.new()
		p.x = float(d["x"])
		p.y = float(d["y"])
		p.w = float(d["w"])
		p.h = float(d.get("h", 28))
		p.kind = d.get("k", "ledge")
		p.oneway = p.kind == "oneway" or p.kind == "crumble" or p.kind == "cloud"  # crumbles can be jumped up through, so a pit under them is never a trap
		p.ax = d.get("ax", "x")
		p.range_px = float(d.get("range", 0))
		p.period = float(d.get("period", 4.0))
		p.phase = float(d.get("phase", 0.0))
		p.base_x = p.x
		p.base_y = p.y
		p.trigger_x = float(d.get("trigger_x", 0))
		p.idx = int(d.get("idx", 0))
		p.group = str(d.get("group", ""))
		lplats.append(p)
	for r in lvl.get("hazards", []):
		hazards.append(GameSim.Box.new(r[0], r[1], r[2], r[3]))
	for r in lvl.get("springs", []):
		var s := Spring.new()
		s.x = float(r[0])
		s.y = float(r[1]) - 18.0
		s.w = float(r[2])
		s.h = 18.0
		springs.append(s)
	pool = lvl.get("pool", {})
	npc = lvl.get("npc", {})
	var st: Dictionary = lvl.get("stalk", {})
	stalk_x = float(st.get("x", 0.0))
	leaf_count = 0
	for i in (st.get("leaves", []) as Array).size():
		var ld: Array = st["leaves"][i]
		var lf := LPlat.new()
		lf.kind = "leaf"
		lf.oneway = true
		lf.x = float(ld[0])
		lf.y = float(ld[1])
		lf.w = float(ld[2])
		lf.h = 16.0
		lf.base_x = lf.x
		lf.base_y = lf.y
		lf.idx = i
		lf.group = "stalk"
		lf.in_world = false
		lplats.append(lf)
		leaf_count += 1
	var sp: Array = lvl["spark"]
	spark_x = float(sp[0])
	spark_y = float(sp[1])
	var b: Dictionary = lvl["boss"]
	boss_wake_x = float(b["wake_x"])
	arena_min = float(b["min_x"])
	arena_max = float(b["max_x"])
	reset_game()


func reset_game() -> void:
	super.reset_game()
	if not _loaded:
		return
	level_time = 0.0
	deaths = 0
	seeds_collected = 0
	beans_collected = 0
	hearts_collected = 0
	stalk_planted = false
	stalk_grow_t = 0.0
	cp_index = -1
	spring_hold = 0.0
	bridge_t0.clear()
	shots.clear()
	gate = null
	var sp: Array = level["spawn"]
	player.x = float(sp[0])
	player.y = float(sp[1])
	player.checkpoint_x = player.x
	player.checkpoint_y = player.y
	checkpoint_lit = true  # the parent's single checkpoint is not used in level mode
	camera_x = 0.0
	enemies.clear()
	for a in level["thornlings"]:  # [x, min, max, surface_y]
		var e := _make_enemy(float(a[0]), float(a[1]), float(a[2]))
		e.y = float(a[3]) - e.h
		if a.size() > 4 and int(a[4]) < 0:
			e.vx = -absf(e.vx)
		enemies.append(e)
	var b: Dictionary = level["boss"]
	boss.x = float(b["x"])
	boss.y = float(b["y"])
	extras.clear()
	for d in level.get("extras", []):
		extras.append(_make_extra(d))
	seeds.clear()
	for r in level.get("seeds", []):
		var s := Seed.new()
		s.x = float(r[0])
		s.y = float(r[1])
		s.w = 22.0
		s.h = 22.0
		s.hint = str(r[2]) if r.size() > 2 else ""
		seeds.append(s)
	beans.clear()
	for r in level.get("beans", []):
		var bn := Bean.new()
		bn.x = float(r[0])
		bn.y = float(r[1])
		bn.w = 22.0
		bn.h = 22.0
		bn.hint = str(r[2]) if r.size() > 2 else ""
		beans.append(bn)
	hearts.clear()
	for r in level.get("hearts", []):
		var ht := Heart.new()
		ht.x = float(r[0])
		ht.y = float(r[1])
		ht.w = 36.0
		ht.h = 36.0
		ht.hint = str(r[2]) if r.size() > 2 else ""
		hearts.append(ht)
	checkpoints.clear()
	for r in level.get("checkpoints", []):
		checkpoints.append({"x": float(r[0]), "y": float(r[1]), "lit": false, "sky": float(r[1]) < 400.0, "orb_burst_t": 0.0})
	_reset_platforms()


func _reset_platforms() -> void:
	platforms.clear()
	for p in lplats:
		var lp: LPlat = p
		lp.x = lp.base_x
		lp.y = lp.base_y
		lp.state = "idle"
		lp.timer = 0.0
		lp.in_world = _leaf_grown(lp) if lp.kind == "leaf" else true
		if lp.in_world:
			platforms.append(lp)
	if gate != null:
		platforms.append(gate)


## A stalk leaf is solid only once its segment has grown: leaf i appears at grow_t >= GROW_TIME * (i + 1) / leaf_count.
func leaf_threshold(lp: LPlat) -> float:
	return GROW_TIME * float(lp.idx + 1) / float(maxi(1, leaf_count))


func _leaf_grown(lp: LPlat) -> bool:
	return stalk_planted and stalk_grow_t >= leaf_threshold(lp) - 1e-6


func stalk_done() -> bool:
	return stalk_planted and stalk_grow_t >= GROW_TIME - 1e-6


func _make_extra(d: Dictionary) -> Extra:
	var e := Extra.new()
	e.t = d["t"]
	e.x = float(d["x"])
	e.w = 46.0
	e.h = 52.0
	e.y = float(d["y"]) - e.h
	e.home_y = e.y
	e.min_x = float(d.get("min", e.x))
	e.max_x = float(d.get("max", e.x + e.w))
	e.dir = int(d.get("dir", -1))
	e.timer = float(d.get("offset", 0.0))
	match e.t:
		"pup":
			e.vx = 48.0 * e.dir
			e.health = 3
		"diver":
			e.state = "hang"
		"spitter":
			e.health = 2
	e.animation = animator("thornling")
	return e


## Longer sword reach than the original (110 px instead of 70); only the revamped level uses it.
func attack_hitbox() -> Box:
	if not _loaded:
		return super.attack_hitbox()
	var p := player
	return Box.new(p.x + p.w - 4.0 if p.dir > 0 else p.x - 106.0, p.y + 2.0, 110.0, 58.0)


## The sheet's run cycle plays too fast for the level; slow it (looks calmer, same frames).
func _update_animations(dt: float) -> void:
	super._update_animations(dt)
	if _loaded and player.animation.clip_name == "run":
		var a := player.animation
		var rate := maxf(0.5, absf(player.vx) / 285.0)
		a.time = maxf(0.0, a.time - dt * rate * RUN_SLOWDOWN)


func _dust(x: float, y: float, n: int, spread: float) -> void:
	for i in n:
		var k := float(i) - (n - 1) / 2.0
		particles.append({"x": x + k * 5.0, "y": y, "vx": k * spread, "vy": -28.0 - absf(k) * 6.0,
			"life": 0.34, "max": 0.45, "color": "#d6c797", "size": 3.0})


## Expanding ring, drawn by the renderer at (x0, y0); "size" is its final radius.
func _ring(x: float, y: float, color: String, radius: float, life: float = 0.42) -> void:
	particles.append({"x": x, "y": y, "vx": 0.0, "vy": 0.0, "x0": x, "y0": y, "kind": "ring",
		"life": life, "max": life, "color": color, "size": radius})


## Glowing motes that spiral outward and rise: pickups, checkpoints, defeat.
func _spiral(x: float, y: float, color: String, n: int, speed: float = 120.0) -> void:
	for i in n:
		var a := TAU * float(i) / float(n)
		particles.append({"x": x, "y": y, "vx": cos(a) * speed, "vy": sin(a) * speed - 90.0, "kind": "glow",
			"life": 0.7, "max": 0.7, "color": color, "size": 7.0})


func zone_at(x: float) -> Dictionary:
	for z in zones:
		if x >= float(z["x0"]) and x < float(z["x1"]):
			return z
	return {}


func respawn_player() -> void:
	if _loaded:
		deaths += 1
		_reset_platforms()
		shots.clear()
		for k in bridge_t0.keys():
			if player.checkpoint_x < _bridge_trigger(k):
				bridge_t0.erase(k)
	super.respawn_player()


func _bridge_trigger(group: String) -> float:
	for p in lplats:
		if p.group == group:
			return p.trigger_x
	return 1e9


## One-way ledges only stop a body that lands on them from above; everything else is the parent's rule.
func _move_and_collide(body: GameSim.Body, dt: float) -> void:
	if not _loaded:
		super._move_and_collide(body, dt)
		return
	var old_x := body.x
	body.x += body.vx * dt
	for p in platforms:
		if p is LPlat and p.oneway:
			continue
		if not body.overlaps(p):
			continue
		if old_x + body.w <= p.x + 2.0:
			body.x = p.x - body.w
		elif old_x >= p.x + p.w - 2.0:
			body.x = p.x + p.w
		body.vx = 0.0
	var old_y := body.y
	body.y += body.vy * dt
	body.grounded = false
	for p in platforms:
		if not body.overlaps(p):
			continue
		var ow: bool = p is LPlat and p.oneway
		if body.vy >= 0.0 and old_y + body.h <= p.y + 8.0:
			body.y = p.y - body.h
			body.vy = 0.0
			body.grounded = true
		elif body.vy < 0.0 and not ow and old_y >= p.y + p.h - 8.0:
			body.y = p.y + p.h
			body.vy = 0.0


func update(dt: float, inp: Dictionary) -> void:
	if not _loaded or paused or state != "playing":
		super.update(dt, inp)
		return
	level_time += dt
	_step_platforms(dt)
	if spring_hold > 0.0:
		inp = inp.duplicate()
		inp["jump"] = true
		spring_hold -= dt
	super.update(dt, inp)
	if state != "playing":
		return
	step_dust -= dt
	if player.grounded and absf(player.vx) > 150.0 and step_dust <= 0.0:
		step_dust = 0.16
		_dust(player.x + player.w / 2.0 - player.dir * 10.0, player.y + player.h - 2.0, 2, 14.0)
		_sound(95.0 + float(int(player.x) % 3) * 12.0, 0.05, "triangle", 0.018, 60.0)  # soft footstep
	if player.grounded and not was_grounded:
		_dust(player.x + player.w / 2.0, player.y + player.h - 2.0, 5, 40.0)
		_ring(player.x + player.w / 2.0, player.y + player.h - 2.0, "#d6c797", 26.0, 0.28)
		_sound(120.0, 0.09, "sine", 0.03, 55.0)  # landing thud
	if was_grounded and not player.grounded and player.vy < -200.0:
		_ring(player.x + player.w / 2.0, player.y + player.h, "#ffffff", 30.0, 0.32)  # jump ring
	was_grounded = player.grounded
	_springs(dt)
	_seeds()
	_beans()
	_hearts(dt)
	_checkpoints(dt)
	_stalk(dt)
	_extras(dt)
	_shots(dt)


func _riding(p: LPlat) -> bool:
	var pl := player
	return pl.grounded and absf(pl.y + pl.h - p.y) < 3.0 and pl.x + pl.w > p.x and pl.x < p.x + p.w


func _set_in_world(p: LPlat, on: bool) -> void:
	if p.in_world == on:
		return
	p.in_world = on
	if on:
		platforms.append(p)
	else:
		platforms.erase(p)


func _step_platforms(dt: float) -> void:
	for pp in lplats:
		var p: LPlat = pp
		match p.kind:
			"moving":
				var s := sin(TAU * (level_time / p.period + p.phase)) * p.range_px
				var nx := p.base_x + (s if p.ax == "x" else 0.0)
				var ny := p.base_y + (s if p.ax == "y" else 0.0)
				if _riding(p):
					player.x += nx - p.x
					player.y += ny - p.y
				p.x = nx
				p.y = ny
			"crumble":
				if p.state == "idle" and _riding(p):
					p.state = "shaking"
					p.timer = CRUMBLE_STAND
				elif p.state == "shaking":
					p.timer -= dt
					if p.timer <= 0.0:
						p.state = "fallen"
						p.timer = CRUMBLE_RETURN
						_set_in_world(p, false)
						_sound(140.0, 0.2, "triangle", 0.04, 60.0)
				elif p.state == "fallen":
					p.timer -= dt
					if p.timer <= 0.0 and not player.overlaps(p):
						p.state = "idle"
						_set_in_world(p, true)
			"bridge":
				if not bridge_t0.has(p.group) and player.x > p.trigger_x:
					bridge_t0[p.group] = level_time
					shake = 0.3
					_sound(90.0, 0.5, "sawtooth", 0.05, 50.0)
				if bridge_t0.has(p.group):
					var age: float = level_time - float(bridge_t0[p.group]) - BRIDGE_LEAD - p.idx * BRIDGE_STEP
					if age > 0.0 and p.state == "idle":
						p.state = "shaking"
						p.timer = 0.25
					elif p.state == "shaking":
						p.timer -= dt
						if p.timer <= 0.0:
							p.state = "fallen"
							_set_in_world(p, false)
							_sound(120.0, 0.15, "triangle", 0.04, 55.0)


func _springs(dt: float) -> void:
	var p := player
	for s in springs:
		var sp: Spring = s
		sp.squash = maxf(0.0, sp.squash - dt)
		if p.vy >= 0.0 and p.overlaps(sp) and p.y + p.h <= sp.y + sp.h + 6.0 and p.hurt_timer <= 0.0:
			p.vy = -SPRING_IMPULSE
			p.grounded = false
			p.coyote = 0.0
			sp.squash = 0.25
			spring_hold = 0.5
			_burst(sp.x + sp.w / 2.0, sp.y, "#ff9ec4", 8)
			_ring(sp.x + sp.w / 2.0, sp.y, "#ffd6e8", 60.0, 0.5)
			_spiral(sp.x + sp.w / 2.0, sp.y, "#ffe9f2", 8, 90.0)
			_sound(260.0, 0.16, "sine", 0.045, 760.0)


func _seeds() -> void:
	for s in seeds:
		var sd: Seed = s
		if not sd.taken and player.overlaps(sd):
			sd.taken = true
			seeds_collected += 1
			_burst(sd.x + 11.0, sd.y + 11.0, "#ffd15c", 14)
			_spiral(sd.x + 11.0, sd.y + 11.0, "#fff0a5", 10)
			_ring(sd.x + 11.0, sd.y + 11.0, "#ffd15c", 44.0)
			_sound(620.0, 0.18, "triangle", 0.05, 1240.0)


## Dream orbs. Ground orbs light when the hero passes their x (in order); a sky orb lights when the hero touches it.
func _checkpoints(dt: float) -> void:
	for c in checkpoints:
		c["orb_burst_t"] = maxf(0.0, float(c["orb_burst_t"]) - dt)
	var pc := Vector2(player.x + player.w / 2.0, player.y + player.h / 2.0)
	for i in checkpoints.size():
		var c: Dictionary = checkpoints[i]
		if c["lit"]:
			continue
		var touched := false
		if c["sky"]:
			touched = pc.distance_to(Vector2(float(c["x"]), float(c["y"]) + 10.0)) < ORB_TOUCH
		else:
			touched = i > cp_index and player.x > float(c["x"]) - 20.0
		if not touched:
			continue
		cp_index = maxi(cp_index, i)
		c["lit"] = true
		c["orb_burst_t"] = ORB_BURST
		player.checkpoint_x = float(c["x"]) - 30.0
		player.checkpoint_y = float(c["y"])
		var oy := float(c["y"]) + 10.0
		_spiral(float(c["x"]), oy, "#ffb347", 14, 150.0)
		_spiral(float(c["x"]), oy, "#fff0c2", 8, 90.0)
		_ring(float(c["x"]), oy, "#ffd15c", 90.0, 0.7)
		_ring(float(c["x"]), oy, "#ffffff", 50.0, 0.4)
		_sound(440.0, 0.12, "sine", 0.04, 880.0)      # a rising three-note chime
		_sound(660.0, 0.14, "sine", 0.035, 1100.0)
		_sound(990.0, 0.30, "triangle", 0.035, 1480.0)


func _beans() -> void:
	for b in beans:
		var bn: Bean = b
		if not bn.taken and player.overlaps(bn):
			bn.taken = true
			beans_collected += 1
			_burst(bn.x + 11.0, bn.y + 11.0, "#8fe6ff", 12)
			_spiral(bn.x + 11.0, bn.y + 11.0, "#d7f7ff", 8)
			_ring(bn.x + 11.0, bn.y + 11.0, "#8fe6ff", 40.0)
			_sound(520.0, 0.16, "triangle", 0.05, 1040.0)


func _hearts(dt: float) -> void:
	for h in hearts:
		var ht: Heart = h
		ht.cooldown = maxf(0.0, ht.cooldown - dt)
		ht.collect_t += dt
		if ht.taken or not player.overlaps(ht):
			continue
		var cx := ht.x + ht.w / 2.0
		var cy := ht.y + ht.h / 2.0
		if player.health < player.max_health:
			ht.taken = true
			ht.collect_t = 0.0
			hearts_collected += 1
			player.health += 1
			_burst(cx, cy, "#ff7a95", 14)
			_spiral(cx, cy, "#ffd1dc", 12, 130.0)
			_ring(cx, cy, "#ff9eb4", 70.0, 0.6)
			_sound(523.0, 0.14, "sine", 0.045, 784.0)
			_sound(784.0, 0.18, "sine", 0.04, 1175.0)
			_sound(1047.0, 0.34, "triangle", 0.04, 1568.0)
		elif ht.cooldown <= 0.0:
			ht.cooldown = 1.2  # full health: not consumed, it only sparkles so it is never wasted
			_spiral(cx, cy, "#ffd1dc", 6, 90.0)
			_ring(cx, cy, "#ff9eb4", 46.0, 0.45)
			_sound(880.0, 0.1, "sine", 0.025, 1100.0)


func in_pool() -> bool:
	if pool.is_empty():
		return false
	var p := player
	return p.x + p.w > float(pool["x"]) and p.x < float(pool["x"]) + float(pool["w"]) and p.y + p.h > float(pool["y"]) - 40.0


## The beanstalk: standing in the Spring Pool with all 3 sky beans plants it (no input); then it grows leaf by leaf.
func _stalk(dt: float) -> void:
	if leaf_count == 0:
		return
	if not stalk_planted:
		if beans_collected >= BEANS_NEEDED and in_pool():
			stalk_planted = true
			stalk_grow_t = 0.0
			var cx := float(pool["x"]) + float(pool["w"]) / 2.0
			var py := float(pool["y"])
			_burst(cx, py - 8.0, "#8fd8ff", 22)
			_ring(cx, py - 4.0, "#c9f1ff", 120.0, 0.7)
			_ring(cx, py - 4.0, "#ffffff", 70.0, 0.45)
			_spiral(cx, py - 20.0, "#d7f7ff", 10, 110.0)
			_sound(220.0, 0.25, "sawtooth", 0.04, 90.0)   # splash
			_sound(330.0, 0.3, "sine", 0.04, 660.0)       # sprout
		return
	stalk_grow_t = minf(GROW_TIME, stalk_grow_t + dt)
	for l in lplats:
		var lf: LPlat = l
		if lf.kind == "leaf" and not lf.in_world and _leaf_grown(lf):
			_set_in_world(lf, true)
			_ring(lf.x + lf.w / 2.0, lf.y, "#b8f08a", 40.0, 0.4)
			_spiral(lf.x + lf.w / 2.0, lf.y, "#d9ffb0", 5, 60.0)
			_sound(392.0 * pow(1.122, float(lf.idx)), 0.14, "triangle", 0.035, 560.0 * pow(1.122, float(lf.idx)))  # growth chime, rising per leaf


## The Keeper's line for the current state (derived only from state, never from input).
func keeper_text() -> String:
	if stalk_planted:
		if stalk_done():
			return "Climb the leaves. The skyway has treasures above the canopy."
		return "Stand back... it's growing!"
	if beans_collected >= BEANS_NEEDED:
		return "That's all three! Drop them in the water."
	return "Sky beans grow where the spring runs. Find 3, bring them to my pool. (%d/%d)" % [beans_collected, BEANS_NEEDED]


func keeper_distance() -> float:
	if npc.is_empty():
		return 1e9
	return absf(player.x + player.w / 2.0 - float(npc["x"]))


## Non-empty only while the hero is within KEEPER_RANGE of the Keeper.
func keeper_line() -> String:
	if npc.is_empty() or keeper_distance() > KEEPER_RANGE:
		return ""
	return keeper_text()


func _player_hit_extra(e: Extra) -> void:
	var p := player
	var id := e.get_instance_id()
	if p.attack_hits.has(id):
		return
	p.attack_hits[id] = true
	if e.t == "pup" and e.turn_timer <= 0.0 and int(signf(p.x + p.w / 2.0 - (e.x + e.w / 2.0))) == e.dir:
		_sound(300.0, 0.05, "square", 0.04, 420.0)  # blocked by the guard
		_burst(e.x + e.w / 2.0 + e.dir * 22.0, e.y + 24.0, "#c8d6b3", 4)
		return
	e.health -= 2 if p.has_spark else 1
	e.hurt = 0.18
	e.x += p.dir * 18.0
	_burst(e.x + e.w / 2.0, e.y + e.h / 2.0, "#e8bd55", 7)
	_sound(155.0, 0.07, "square", 0.035, 95.0)
	if e.health <= 0:
		e.alive = false
		p.defeated += 1
		_sound(180.0, 0.13, "triangle", 0.04, 70.0)
		_ring(e.x + e.w / 2.0, e.y + e.h / 2.0, "#fff0c2", 50.0, 0.4)
		_spiral(e.x + e.w / 2.0, e.y + e.h / 2.0, "#c9f0a0", 8, 100.0)


func _extras(dt: float) -> void:
	var p := player
	var hb: GameSim.Box = null
	var age := ATTACK_DURATION - p.attack_timer
	if p.attack_timer > 0.0 and age >= ATTACK_ACTIVE_START and age < ATTACK_ACTIVE_END:
		hb = attack_hitbox()
	for ee in extras:
		var e: Extra = ee
		if not e.alive:
			e.death_time += dt
			continue
		e.hurt = maxf(0.0, e.hurt - dt)
		match e.t:
			"spitter":
				e.dir = 1 if p.x > e.x else -1
				e.telegraph = false
				if absf(p.x - e.x) < 760.0 and absf(p.y - e.y) < 420.0:
					e.timer += dt
					var cyc := fmod(e.timer, 2.2)
					e.telegraph = cyc > 1.7
					if cyc < dt and e.timer > 1.0:
						var sh := Shot.new()
						sh.w = 16.0
						sh.h = 16.0
						sh.x = e.x + (e.w if e.dir > 0 else -sh.w)
						sh.y = e.y + 18.0
						sh.vx = e.dir * 230.0
						sh.life = 3.2
						shots.append(sh)
						_sound(330.0, 0.08, "square", 0.03, 200.0)
			"diver":
				match e.state:
					"hang":
						if absf(p.x + p.w / 2.0 - (e.x + e.w / 2.0)) < 80.0 and p.y > e.y:
							e.state = "tell"
							e.timer = 0.4
					"tell":
						e.timer -= dt
						if e.timer <= 0.0:
							e.state = "drop"
							e.vy = 120.0
					"drop":
						e.vy = minf(900.0, e.vy + 2600.0 * dt)
						e.y += e.vy * dt
						var landed := false
						for pf in platforms:
							if e.overlaps(pf) and not (pf is LPlat and pf.oneway):
								e.y = pf.y - e.h
								landed = true
						if landed:
							e.state = "rest"
							e.timer = 0.8
							e.vy = 0.0
							shake = maxf(shake, 0.12)
					"rest":
						e.timer -= dt
						if e.timer <= 0.0:
							e.state = "rise"
					"rise":
						e.y -= 200.0 * dt
						if e.y <= e.home_y:
							e.y = e.home_y
							e.state = "hang"
			"pup":
				e.turn_timer = maxf(0.0, e.turn_timer - dt)
				e.x += e.vx * dt
				if e.x < e.min_x or e.x + e.w > e.max_x:
					e.vx *= -1.0
					e.x = maxf(e.min_x, minf(e.max_x - e.w, e.x))
					e.dir = 1 if e.vx > 0.0 else -1
					e.turn_timer = 0.6
		if hb != null and hb.overlaps(e):
			_player_hit_extra(e)
		if e.alive and p.overlaps(e):
			hurt_player(e.x + e.w / 2.0)


func _shots(dt: float) -> void:
	var keep: Array = []
	for ss in shots:
		var sh: Shot = ss
		sh.x += sh.vx * dt
		sh.life -= dt
		var dead := sh.life <= 0.0
		for pf in platforms:
			if sh.overlaps(pf) and not (pf is LPlat and pf.oneway):
				dead = true
		if not dead and player.overlaps(sh):
			hurt_player(sh.x)
			dead = true
		if not dead:
			keep.append(sh)
	shots = keep


func _update_boss(dt: float) -> void:
	if not _loaded:
		super._update_boss(dt)
		return
	var b := boss
	if not b.alive:
		b.death_time += dt
		return
	b.hurt = maxf(0.0, b.hurt - dt)
	if not boss_awake and player.x > boss_wake_x:
		boss_awake = true
		b.state = "telegraph"
		b.timer = 1.4
		gate = GameSim.Box.new(arena_min - 40.0, 0.0, 40.0, 620.0)
		platforms.append(gate)
		_sound(85.0, 0.5, "sawtooth", 0.055, 55.0)
	if not boss_awake:
		return
	if b.state != "charge":
		b.dir = -1 if player.x < b.x else 1
	b.timer -= dt
	if b.state == "telegraph":
		if b.timer <= 0.0:
			b.state = "charge"
			b.timer = 0.7
			b.vx = b.dir * 430.0
			shake = 0.25
	elif b.state == "charge":
		b.x += b.vx * dt
		if b.x < arena_min or b.x + b.w > arena_max or b.timer <= 0.0:
			b.x = maxf(arena_min, minf(arena_max - b.w, b.x))
			b.state = "rest"
			b.timer = 0.8
			b.vx = 0.0
			shake = 0.2
			_burst(b.x + b.w / 2.0, 610.0, "#c5e36b", 14)
	elif b.state == "rest" and b.timer <= 0.0:
		b.state = "telegraph"
		b.timer = 0.65 if b.health <= 5 else 0.95
	if player.overlaps(b):
		hurt_player(b.x + b.w / 2.0)


func defeat_boss() -> void:
	if gate != null:
		platforms.erase(gate)
		gate = null
	super.defeat_boss()


# ---- state save / restore, used by the playtest bot to try moves and take them back ----

func save_state() -> Dictionary:
	var p := player
	var d := {
		"p": [p.x, p.y, p.vx, p.vy, p.grounded, p.dir, p.coyote, p.jump_buffer, p.health, p.invulnerable, p.attack_timer,
			p.attack_cooldown, p.attack_hits.duplicate(), p.dash_timer, p.dash_cooldown, p.has_spark, p.checkpoint_x,
			p.checkpoint_y, p.defeated, p.hurt_timer, p.land_timer],
		"e": [], "x": [], "pl": [], "sh": [], "sd": [], "cp": cp_index, "bt": bridge_t0.duplicate(),
		"s": [state, elapsed, level_time, boss_awake, victory_delay, spark_collected, deaths, seeds_collected, shake, flash, spring_hold],
		"b": [boss.x, boss.y, boss.vx, boss.health, boss.alive, boss.hurt, boss.state, boss.timer, boss.dir, boss.death_time],
		"g": gate != null, "cps": [], "ob": [], "bn": [], "ht": [],
		"sk": [stalk_planted, stalk_grow_t, beans_collected, hearts_collected]}
	for e in enemies:
		d["e"].append([e.x, e.vx, e.health, e.alive, e.hurt, e.contact_timer, e.death_time])
	for e in extras:
		d["x"].append([e.x, e.y, e.vx, e.vy, e.health, e.alive, e.hurt, e.timer, e.state, e.dir, e.turn_timer, e.death_time, e.telegraph])
	for pp in lplats:
		d["pl"].append([pp.x, pp.y, pp.state, pp.timer, pp.in_world])
	for sh in shots:
		d["sh"].append([sh.x, sh.y, sh.vx, sh.life])
	for s in seeds:
		d["sd"].append(s.taken)
	for c in checkpoints:
		d["cps"].append(c["lit"])
		d["ob"].append(c["orb_burst_t"])
	for b in beans:
		d["bn"].append(b.taken)
	for h in hearts:
		d["ht"].append(h.taken)
	return d


func load_state(d: Dictionary) -> void:
	var p := player
	var a: Array = d["p"]
	p.x = a[0]; p.y = a[1]; p.vx = a[2]; p.vy = a[3]; p.grounded = a[4]; p.dir = a[5]; p.coyote = a[6]
	p.jump_buffer = a[7]; p.health = a[8]; p.invulnerable = a[9]; p.attack_timer = a[10]; p.attack_cooldown = a[11]
	p.attack_hits = (a[12] as Dictionary).duplicate(); p.dash_timer = a[13]; p.dash_cooldown = a[14]; p.has_spark = a[15]
	p.checkpoint_x = a[16]; p.checkpoint_y = a[17]; p.defeated = a[18]; p.hurt_timer = a[19]; p.land_timer = a[20]
	var s: Array = d["s"]
	state = s[0]; elapsed = s[1]; level_time = s[2]; boss_awake = s[3]; victory_delay = s[4]; spark_collected = s[5]
	deaths = s[6]; seeds_collected = s[7]; shake = s[8]; flash = s[9]; spring_hold = s[10]
	cp_index = d["cp"]
	bridge_t0 = (d["bt"] as Dictionary).duplicate()
	var b: Array = d["b"]
	boss.x = b[0]; boss.y = b[1]; boss.vx = b[2]; boss.health = b[3]; boss.alive = b[4]; boss.hurt = b[5]
	boss.state = b[6]; boss.timer = b[7]; boss.dir = b[8]; boss.death_time = b[9]
	for i in enemies.size():
		var r: Array = d["e"][i]
		var e: Enemy = enemies[i]
		e.x = r[0]; e.vx = r[1]; e.health = r[2]; e.alive = r[3]; e.hurt = r[4]; e.contact_timer = r[5]; e.death_time = r[6]
	for i in extras.size():
		var r2: Array = d["x"][i]
		var x: Extra = extras[i]
		x.x = r2[0]; x.y = r2[1]; x.vx = r2[2]; x.vy = r2[3]; x.health = r2[4]; x.alive = r2[5]; x.hurt = r2[6]
		x.timer = r2[7]; x.state = r2[8]; x.dir = r2[9]; x.turn_timer = r2[10]; x.death_time = r2[11]; x.telegraph = r2[12]
	var sk: Array = d["sk"]
	stalk_planted = sk[0]; stalk_grow_t = sk[1]; beans_collected = sk[2]; hearts_collected = sk[3]
	platforms.clear()
	for i in lplats.size():
		var r3: Array = d["pl"][i]
		var lp: LPlat = lplats[i]
		lp.x = r3[0]; lp.y = r3[1]; lp.state = r3[2]; lp.timer = r3[3]; lp.in_world = r3[4]
		if lp.in_world:
			platforms.append(lp)
	if d["g"]:
		if gate == null:
			gate = GameSim.Box.new(arena_min - 40.0, 0.0, 40.0, 620.0)
		platforms.append(gate)
	else:
		gate = null
	shots.clear()
	for r4 in d["sh"]:
		var sh := Shot.new()
		sh.w = 16.0
		sh.h = 16.0
		sh.x = r4[0]; sh.y = r4[1]; sh.vx = r4[2]; sh.life = r4[3]
		shots.append(sh)
	for i in seeds.size():
		seeds[i].taken = d["sd"][i]
	for i in checkpoints.size():
		checkpoints[i]["lit"] = d["cps"][i]
		checkpoints[i]["orb_burst_t"] = d["ob"][i]
	for i in beans.size():
		beans[i].taken = d["bn"][i]
	for i in hearts.size():
		hearts[i].taken = d["ht"][i]
		hearts[i].collect_t = 99.0 if hearts[i].taken else 0.0
