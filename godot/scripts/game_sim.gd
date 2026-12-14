class_name GameSim
extends RefCounted
## Deterministic fixed-step port of web/game.js (1280x720 world, 60 Hz). No rendering or audio here:
## the sim only records `sound_events` and particle bursts; scripts/main.gd presents them.
## Parity with the web build is checked by tests/run_tests.gd against traces from tools/gen-parity-trace.cjs.

const WIDTH := 1280.0
const HEIGHT := 720.0
const WORLD_WIDTH := 5100.0
const GRAVITY := 2300.0
const ATTACK_DURATION := 0.32
const ATTACK_ACTIVE_START := 0.08
const ATTACK_ACTIVE_END := 0.20

class Box:
	var x: float
	var y: float
	var w: float
	var h: float

	func _init(bx: float = 0.0, by: float = 0.0, bw: float = 0.0, bh: float = 0.0) -> void:
		x = bx
		y = by
		w = bw
		h = bh

	func overlaps(o: Box) -> bool:
		return x < o.x + o.w and x + w > o.x and y < o.y + o.h and y + h > o.y

class Body extends Box:
	var vx: float = 0.0
	var vy: float = 0.0
	var grounded: bool = false
	var animation: HeroAnim

class Player extends Body:
	var dir: int = 1
	var coyote: float = 0.0
	var jump_buffer: float = 0.0
	var health: int = 5
	var max_health: int = 5
	var invulnerable: float = 0.0
	var attack_timer: float = 0.0
	var attack_cooldown: float = 0.0
	var attack_hits: Dictionary = {}
	var dash_timer: float = 0.0
	var dash_cooldown: float = 0.0
	var has_spark: bool = false
	var checkpoint_x: float = 120.0
	var checkpoint_y: float = 540.0
	var defeated: int = 0
	var hurt_timer: float = 0.0
	var land_timer: float = 0.0

class Enemy extends Body:
	var min_x: float = 0.0
	var max_x: float = 0.0
	var health: int = 2
	var alive: bool = true
	var hurt: float = 0.0
	var contact_timer: float = 0.0
	var death_time: float = 0.0

class Boss extends Body:
	var health: int = 10
	var max_health: int = 10
	var alive: bool = true
	var hurt: float = 0.0
	var state: String = "sleep"
	var timer: float = 0.0
	var dir: int = -1
	var death_time: float = 0.0

class Ghost:
	var x: float
	var y: float
	var direction: int
	var life: float
	var animation: HeroAnim

var anim_defs: Dictionary = {}  # character id -> definition Dictionary (from manifest.json)

var state: String = "title"
var paused: bool = false
var elapsed: float = 0.0
var camera_x: float = 0.0
var shake: float = 0.0
var flash: float = 0.0
var boss_awake: bool = false
var victory_delay: float = 0.0
var ghost_timer: float = 0.0
var result_ready: bool = false  # set when the victory delay ends (web: showResult(true))

var world_width: float = WORLD_WIDTH  # LevelSim sets this for longer levels; the parity level keeps 5100
var platforms: Array[Box] = []
var hazards: Array[Box] = []
var spark_x: float = 3090.0
var spark_y: float = 448.0
var spark_collected: bool = false
var spark_phase: float = 0.0
var checkpoint_x: float = 2460.0
var checkpoint_y: float = 540.0
var checkpoint_lit: bool = false

var player: Player
var enemies: Array[Enemy] = []
var boss: Boss
var ghosts: Array = []
var particles: Array = []  # {x,y,vx,vy,life,max,color,size}
var sound_events: Array = []  # [freq, end_freq, duration, type, volume] in call order
var rng := RandomNumberGenerator.new()


func _init(manifest: Dictionary) -> void:
	for d in manifest["characters"]:
		anim_defs[d["id"]] = d
	for r in [[0, 620, 760, 120], [850, 620, 620, 120], [1550, 620, 690, 120], [2340, 620, 850, 120],
			[3280, 620, 700, 120], [4060, 620, 1040, 120], [470, 500, 170, 28], [930, 500, 190, 28],
			[1190, 410, 160, 28], [1650, 500, 170, 28], [1900, 430, 180, 28], [2470, 490, 230, 28],
			[2780, 400, 180, 28], [3020, 505, 160, 28], [3380, 490, 200, 28], [3660, 405, 170, 28]]:
		platforms.append(Box.new(r[0], r[1], r[2], r[3]))
	for r in [[700, 594, 60, 26], [1390, 594, 80, 26], [2170, 594, 70, 26], [3125, 594, 65, 26], [3910, 594, 70, 26]]:
		hazards.append(Box.new(r[0], r[1], r[2], r[3]))
	rng.seed = 1
	reset_game()


func animator(id: String) -> HeroAnim:
	return HeroAnim.new(anim_defs[id])


func _make_enemy(x: float, min_x: float, max_x: float) -> Enemy:
	var e := Enemy.new()
	e.x = x
	e.y = 568
	e.w = 46
	e.h = 52
	e.vx = 55
	e.min_x = min_x
	e.max_x = max_x
	e.animation = animator("thornling")
	return e


func reset_game() -> void:
	player = Player.new()
	player.x = 120
	player.y = 540
	player.w = 38
	player.h = 62
	player.animation = animator("logan")
	enemies.clear()
	for a in [[570, 420, 700], [1050, 880, 1380], [1730, 1570, 2180], [2600, 2370, 3100], [3470, 3300, 3890]]:
		enemies.append(_make_enemy(a[0], a[1], a[2]))
	boss = Boss.new()
	boss.x = 4520
	boss.y = 462
	boss.w = 150
	boss.h = 158
	boss.animation = animator("mossback-guardian")
	spark_collected = false
	checkpoint_lit = false
	boss_awake = false
	camera_x = 0.0
	elapsed = 0.0
	particles.clear()
	flash = 0.0
	shake = 0.0
	victory_delay = 0.0
	result_ready = false
	ghosts.clear()
	ghost_timer = 0.0


func start_game() -> void:
	reset_game()
	state = "playing"
	paused = false


func _sound(freq: float, duration: float = 0.08, type: String = "square", volume: float = 0.035, end_freq: float = -1.0) -> void:
	if end_freq < 0.0:
		end_freq = freq
	sound_events.append([freq, maxf(40.0, end_freq), duration, type, volume])


func _burst(x: float, y: float, color: String, count: int) -> void:
	for i in count:
		var angle := rng.randf() * TAU
		var speed := 60.0 + rng.randf() * 230.0
		particles.append({"x": x, "y": y, "vx": cos(angle) * speed, "vy": sin(angle) * speed,
			"life": 0.35 + rng.randf() * 0.55, "max": 0.9, "color": color, "size": 2.0 + rng.randf() * 5.0})


func _move_and_collide(body: Body, dt: float) -> void:
	var old_x := body.x
	body.x += body.vx * dt
	for p in platforms:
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
		if body.vy >= 0.0 and old_y + body.h <= p.y + 8.0:
			body.y = p.y - body.h
			body.vy = 0.0
			body.grounded = true
		elif body.vy < 0.0 and old_y >= p.y + p.h - 8.0:
			body.y = p.y + p.h
			body.vy = 0.0


func toggle_pause() -> void:
	paused = not paused
	_sound(380.0 if paused else 540.0, 0.06)


## inp keys: left,right,jump,attack,dash (held), jump_pressed,attack_pressed,dash_pressed,
## pad_left,pad_right,pad_jump (held). Missing keys count as false.
func update(dt: float, inp: Dictionary) -> void:
	if paused:
		return
	if state != "playing":
		_update_animations(dt)
		if state == "won":
			boss.death_time += dt
			_update_particles(dt)
			shake = maxf(0.0, shake - dt)
			flash = maxf(0.0, flash - dt)
			if victory_delay > 0.0:
				victory_delay -= dt
				if victory_delay <= 0.0:
					result_ready = true
		return
	spark_phase += dt * 3.0
	_update_player(dt, inp)
	_update_enemies(dt)
	_update_boss(dt)
	_update_animations(dt)
	_update_particles(dt)
	camera_x += ((player.x - WIDTH * 0.38) - camera_x) * minf(1.0, dt * 6.0)
	camera_x = maxf(0.0, minf(world_width - WIDTH, camera_x))
	shake = maxf(0.0, shake - dt)
	flash = maxf(0.0, flash - dt)


func _b(inp: Dictionary, key: String) -> bool:
	return inp.get(key, false)


func _update_player(dt: float, inp: Dictionary) -> void:
	var p := player
	elapsed += dt
	p.invulnerable = maxf(0.0, p.invulnerable - dt)
	p.hurt_timer = maxf(0.0, p.hurt_timer - dt)
	p.land_timer = maxf(0.0, p.land_timer - dt)
	p.attack_timer = maxf(0.0, p.attack_timer - dt)
	p.attack_cooldown = maxf(0.0, p.attack_cooldown - dt)
	p.dash_cooldown = maxf(0.0, p.dash_cooldown - dt)
	p.jump_buffer = maxf(0.0, p.jump_buffer - dt)
	p.coyote = 0.12 if p.grounded else maxf(0.0, p.coyote - dt)

	if _b(inp, "jump_pressed"):
		p.jump_buffer = 0.14

	if _b(inp, "attack_pressed") and p.attack_cooldown <= 0.0 and p.hurt_timer <= 0.0 and p.dash_timer <= 0.0:
		p.attack_timer = ATTACK_DURATION
		p.attack_cooldown = ATTACK_DURATION
		p.attack_hits.clear()
		_sound(240.0, 0.08, "square", 0.035, 520.0)

	if _b(inp, "dash_pressed") and p.has_spark and p.dash_cooldown <= 0.0 and p.hurt_timer <= 0.0:
		p.dash_timer = 0.17
		p.attack_timer = 0.0
		ghost_timer = 0.0
		p.dash_cooldown = 0.65
		p.vx = p.dir * 720.0
		p.vy = 0.0
		_burst(p.x + p.w / 2.0, p.y + p.h / 2.0, "#ffd15c", 12)
		_sound(210.0, 0.14, "sawtooth", 0.04, 720.0)

	if p.dash_timer > 0.0:
		p.dash_timer -= dt
		p.vx = p.dir * 720.0
		p.vy = 0.0
	else:
		var direction := (1 if (_b(inp, "right") or _b(inp, "pad_right")) else 0) - (1 if (_b(inp, "left") or _b(inp, "pad_left")) else 0)
		if direction != 0 and p.attack_timer <= 0.0 and p.hurt_timer <= 0.0:
			p.dir = direction
		var target := direction * 285.0
		p.vx += maxf(-1700.0 * dt, minf(1700.0 * dt, target - p.vx))
		p.vy += GRAVITY * dt

		if p.jump_buffer > 0.0 and p.coyote > 0.0:
			p.jump_buffer = 0.0
			p.coyote = 0.0
			p.vy = -775.0
			p.grounded = false
			_sound(310.0, 0.1, "square", 0.035, 620.0)
		if not _b(inp, "jump") and not _b(inp, "pad_jump") and p.vy < -260.0:
			p.vy += 2400.0 * dt

	var was_grounded := p.grounded
	_move_and_collide(p, dt)
	if not was_grounded and p.grounded:
		p.land_timer = 0.10
		_burst(p.x + p.w / 2.0, p.y + p.h, "#c8d6b3", 5)
	p.x = maxf(0.0, minf(world_width - p.w, p.x))

	var attack_age := ATTACK_DURATION - p.attack_timer
	if p.attack_timer > 0.0 and attack_age >= ATTACK_ACTIVE_START and attack_age < ATTACK_ACTIVE_END:
		_resolve_player_attack()
	for h in hazards:
		if p.overlaps(h):
			hurt_player(h.x + h.w / 2.0)

	if p.y > HEIGHT + 140.0:
		respawn_player()

	if not checkpoint_lit and p.x > checkpoint_x - 35.0:
		checkpoint_lit = true
		p.checkpoint_x = checkpoint_x - 50.0
		p.checkpoint_y = 530.0
		_sound(440.0, 0.12, "sine", 0.04, 880.0)

	var dx := p.x + p.w / 2.0 - spark_x
	var dy := p.y + p.h / 2.0 - spark_y
	if not spark_collected and dx * dx + dy * dy < 65.0 * 65.0:
		collect_spark()


func attack_hitbox() -> Box:
	var p := player
	return Box.new(p.x + p.w - 4.0 if p.dir > 0 else p.x - 66.0, p.y + 8.0, 70.0, 48.0)


func _resolve_player_attack() -> void:
	var p := player
	var hitbox := attack_hitbox()
	for e in enemies:
		var id := e.get_instance_id()
		if not e.alive or p.attack_hits.has(id) or not hitbox.overlaps(e):
			continue
		p.attack_hits[id] = true
		e.health -= 2 if p.has_spark else 1
		e.hurt = 0.18
		e.x += p.dir * 24.0
		_burst(e.x + e.w / 2.0, e.y + e.h / 2.0, "#e8bd55", 7)
		_sound(155.0, 0.07, "square", 0.035, 95.0)
		if e.health <= 0:
			e.alive = false
			p.defeated += 1
			_sound(180.0, 0.13, "triangle", 0.04, 70.0)
	var bid := boss.get_instance_id()
	if boss_awake and boss.alive and not p.attack_hits.has(bid) and hitbox.overlaps(boss):
		p.attack_hits[bid] = true
		boss.health -= 1
		boss.hurt = 0.2
		shake = 0.15
		_burst(hitbox.x + hitbox.w / 2.0, hitbox.y + 20.0, "#ffd15c", 9)
		_sound(115.0, 0.1, "square", 0.05, 80.0)
		if boss.health <= 0:
			defeat_boss()


func _update_enemies(dt: float) -> void:
	for e in enemies:
		if not e.alive:
			e.death_time += dt
			continue
		e.hurt = maxf(0.0, e.hurt - dt)
		e.contact_timer = maxf(0.0, e.contact_timer - dt)
		e.x += e.vx * dt
		if e.x < e.min_x or e.x + e.w > e.max_x:
			e.vx *= -1.0
			e.x = maxf(e.min_x, minf(e.max_x - e.w, e.x))
		if player.overlaps(e):
			if player.invulnerable <= 0.0:
				e.contact_timer = 1.0 / 3.0
			hurt_player(e.x + e.w / 2.0)


func _update_boss(dt: float) -> void:
	var b := boss
	if not b.alive:
		b.death_time += dt
		return
	b.hurt = maxf(0.0, b.hurt - dt)
	if not boss_awake and player.x > 4160.0:
		boss_awake = true
		b.state = "telegraph"
		b.timer = 1.1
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
		if b.x < 4110.0 or b.x + b.w > 5010.0 or b.timer <= 0.0:
			b.x = maxf(4110.0, minf(5010.0 - b.w, b.x))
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


func collect_spark() -> void:
	spark_collected = true
	player.has_spark = true
	player.health = player.max_health
	flash = 0.55
	_burst(spark_x, spark_y, "#ffd15c", 32)
	_sound(440.0, 0.45, "triangle", 0.055, 1100.0)


func hurt_player(source_x: float) -> void:
	var p := player
	if p.invulnerable > 0.0 or p.dash_timer > 0.0 or state != "playing":
		return
	p.health -= 1
	p.hurt_timer = 0.2
	p.attack_timer = 0.0
	p.invulnerable = 1.05
	p.vx = -360.0 if p.x < source_x else 360.0
	p.vy = -420.0
	shake = 0.25
	flash = 0.12
	_burst(p.x + p.w / 2.0, p.y + p.h / 2.0, "#e85d3f", 10)
	_sound(170.0, 0.18, "sawtooth", 0.05, 70.0)
	if p.health <= 0:
		respawn_player()


func respawn_player() -> void:
	var p := player
	p.x = p.checkpoint_x
	p.y = p.checkpoint_y
	p.vx = 0.0
	p.vy = 0.0
	p.health = p.max_health
	p.invulnerable = 1.2
	p.hurt_timer = 0.0
	p.land_timer = 0.0
	p.attack_timer = 0.0
	p.dash_timer = 0.0
	p.animation.play("idle", true)
	p.grounded = false
	ghosts.clear()
	flash = 0.35
	camera_x = maxf(0.0, p.x - 300.0)
	_sound(115.0, 0.25, "triangle", 0.04, 260.0)


func defeat_boss() -> void:
	boss.alive = false
	boss.death_time = 0.0
	boss_awake = false
	state = "won"
	flash = 1.0
	shake = 0.4
	_burst(boss.x + boss.w / 2.0, boss.y + boss.h / 2.0, "#ffd15c", 55)
	_sound(330.0, 0.5, "triangle", 0.06, 1320.0)
	victory_delay = 1.8
	player.attack_timer = 0.0
	player.dash_timer = 0.0
	player.hurt_timer = 0.0
	player.animation.play("victory", true)


func _update_particles(dt: float) -> void:
	var alive: Array = []
	for pt in particles:
		pt["life"] -= dt
		pt["x"] += pt["vx"] * dt
		pt["y"] += pt["vy"] * dt
		pt["vy"] += 700.0 * dt
		if pt["life"] > 0.0:
			alive.append(pt)
	particles = alive


func _update_animations(dt: float) -> void:
	var p := player
	var a := p.animation
	if state == "won":
		a.play("victory").update(dt)
	elif state == "title":
		a.play("idle").update(dt)
	elif p.hurt_timer > 0.0:
		a.play("hurt").seek(0.2 - p.hurt_timer)
	elif p.dash_timer > 0.0:
		a.play("dash").seek(0.17 - p.dash_timer)
	elif p.attack_timer > 0.0:
		a.play("attack").seek(ATTACK_DURATION - p.attack_timer)
	elif not p.grounded:
		var air := "apex" if absf(p.vy) < 90.0 else ("rise" if p.vy < 0.0 else "fall")
		a.play(air).update(dt)
	elif p.land_timer > 0.0:
		a.play("land").update(dt)
	else:
		var moving := absf(p.vx) > 25.0
		a.play("run" if moving else "idle").update(dt, maxf(0.5, absf(p.vx) / 285.0) if moving else 1.0)

	for e in enemies:
		if not e.alive:
			e.animation.play("defeat").seek(e.death_time)
		elif e.hurt > 0.0:
			e.animation.play("hurt").seek(0.18 - e.hurt)
		elif e.contact_timer > 0.0:
			e.animation.play("attack").seek(1.0 / 3.0 - e.contact_timer)
		else:
			e.animation.play("idle" if state == "title" else "run").update(dt)

	var bs := "idle"
	if not boss.alive:
		bs = "defeat"
	elif boss.hurt > 0.0:
		bs = "hurt"
	elif boss.state == "charge":
		bs = "charge"
	elif boss.state == "telegraph":
		bs = "telegraph"
	boss.animation.play(bs).update(dt, 1.25 if (bs == "charge" and boss.health <= 5) else 1.0)
	if not boss.alive:
		boss.animation.seek(boss.death_time)
	if boss.hurt > 0.0 and boss.alive:
		boss.animation.seek(0.2 - boss.hurt)

	for g in ghosts:
		g.life -= dt
	ghosts = ghosts.filter(func(g: Ghost) -> bool: return g.life > 0.0)
	ghost_timer -= dt
	if p.dash_timer > 0.0 and ghost_timer <= 0.0:
		var g := Ghost.new()
		g.animation = animator("logan").play("dash").seek(a.time)
		g.x = p.x + p.w / 2.0
		g.y = p.y + p.h
		g.direction = p.dir
		g.life = 0.16
		ghosts.append(g)
		ghost_timer = 0.04


## Flat array in the same order as the web trace (tools/gen-parity-trace.cjs).
func snapshot() -> Array:
	var p := player
	var row: Array = [state, p.x, p.y, p.vx, p.vy, p.dir, p.grounded, p.health, p.invulnerable, p.attack_timer,
		p.attack_cooldown, p.dash_timer, p.dash_cooldown, p.hurt_timer, p.land_timer, p.coyote, p.jump_buffer,
		p.has_spark, p.defeated, p.checkpoint_x, p.checkpoint_y, p.animation.clip_name, p.animation.frame(),
		p.animation.time, ghosts.size()]
	for e in enemies:
		row.append_array([e.x, e.y, e.vx, e.health, e.alive, e.hurt, e.contact_timer, e.death_time,
			e.animation.clip_name, e.animation.frame()])
	row.append_array([boss.x, boss.y, boss.health, boss.alive, boss.hurt, boss.state, boss.timer, boss.dir,
		boss.vx, boss.death_time, boss.animation.clip_name, boss.animation.frame(), sound_events.size()])
	return row
