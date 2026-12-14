extends SceneTree
## Measures movement numbers from the real GameSim (flat ground, no enemies in the way).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path godot --script res://tools/measure_sim.gd

func _init() -> void:
	var f := FileAccess.open("res://assets/animations/manifest.json", FileAccess.READ)
	var manifest: Dictionary = JSON.parse_string(f.get_as_text())
	var dt := 1.0 / 60.0
	var s := GameSim.new(manifest)
	s.start_game()
	s.enemies.clear()
	for i in 60:
		s.update(dt, {})
	s.player.x = 20.0
	var x0 := s.player.x
	for i in 60:
		s.update(dt, {"right": true})
	print("run: %.1f px in 1.0 s after a standing start (steady speed 285 px/s)" % (s.player.x - x0))
	# standing jump, hold
	s = GameSim.new(manifest)
	s.start_game()
	s.enemies.clear()
	for i in 60:
		s.update(dt, {})
	var y0 := s.player.y
	var top := y0
	var frames := 0
	s.update(dt, {"jump": true, "jump_pressed": true})
	frames += 1
	while not s.player.grounded and frames < 200:
		s.update(dt, {"jump": true})
		top = minf(top, s.player.y)
		frames += 1
	print("standing full jump: rise %.1f px, air time %.2f s" % [y0 - top, frames * dt])
	# running jump distance
	s = GameSim.new(manifest)
	s.start_game()
	s.enemies.clear()
	s.player.x = 20.0
	for i in 30:
		s.update(dt, {"right": true})
	var xj := s.player.x
	frames = 0
	s.update(dt, {"right": true, "jump": true, "jump_pressed": true})
	frames += 1
	while not s.player.grounded and frames < 200:
		s.update(dt, {"right": true, "jump": true})
		frames += 1
	print("running full jump: %.1f px far, air time %.2f s" % [s.player.x - xj, frames * dt])
	# short hop
	s = GameSim.new(manifest)
	s.start_game()
	s.enemies.clear()
	for i in 60:
		s.update(dt, {})
	y0 = s.player.y
	top = y0
	s.update(dt, {"jump": true, "jump_pressed": true})
	for i in 200:
		s.update(dt, {})
		top = minf(top, s.player.y)
		if s.player.grounded:
			break
	print("short hop rise: %.1f px" % (y0 - top))
	# dash (needs Spark), ground and air
	s = GameSim.new(manifest)
	s.start_game()
	s.enemies.clear()
	s.collect_spark()
	for i in 60:
		s.update(dt, {})
	s.player.x = 20.0
	var xd := s.player.x
	s.update(dt, {"right": true, "dash_pressed": true})
	for i in 20:
		s.update(dt, {"right": true})
	print("dash: %.1f px in 20 frames (dash lasts 0.17 s, cooldown 0.65 s)" % (s.player.x - xd))
	# running jump plus air dash
	s = GameSim.new(manifest)
	s.start_game()
	s.enemies.clear()
	s.collect_spark()
	s.player.x = 20.0
	for i in 30:
		s.update(dt, {"right": true})
	xj = s.player.x
	frames = 0
	s.update(dt, {"right": true, "jump": true, "jump_pressed": true})
	frames += 1
	var dashed := false
	while not s.player.grounded and frames < 300:
		var inp := {"right": true, "jump": true}
		if not dashed and frames == 12:
			inp["dash_pressed"] = true
			dashed = true
		s.update(dt, inp)
		frames += 1
	print("running jump + air dash at frame 12: %.1f px far, air time %.2f s" % [s.player.x - xj, frames * dt])
	# whole current level, pure run right with jumps at gaps is not measured here
	print("world width %.0f px, ground y %.0f, screen %dx%d" % [GameSim.WORLD_WIDTH, 620.0, 1280, 720])
	quit(0)
