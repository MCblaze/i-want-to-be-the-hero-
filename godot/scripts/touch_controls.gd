class_name TouchControls
extends Node2D
## On-screen controls ported from web/index.html + styles.css (#touch-controls, #pause-button).
## Layout is in the 1280x720 virtual viewport. Touches and mouse clicks both work (the project turns
## off touch->mouse emulation so one tap is never counted twice). A button keeps its touch until release
## (like the web build's pointer capture). Gameplay buttons drive the same InputMap actions as the keyboard.

signal start_requested
signal pause_requested
signal viewer_requested

const W := 1280.0
const H := 720.0
const SLOP := 8.0  # forgiving hit radius around each circle

# control id -> [InputMap action, centre, radius, label]. Numbers follow the web CSS at 1280 wide:
# round buttons 92px (jump 112px), 10px gaps, 18px side padding, 14px bottom padding.
const BUTTONS := {
	"left": ["move_left", Vector2(64, 660), 46.0, ""],
	"right": ["move_right", Vector2(166, 660), 46.0, ""],
	"dash": ["dash", Vector2(992, 660), 46.0, "Dash"],
	"attack": ["attack", Vector2(1094, 660), 46.0, "Hit"],
	"jump": ["jump", Vector2(1206, 650), 56.0, "Jump"],
}
const PAUSE_RECT := Rect2(1224, 12, 44, 40)
const START_RECT := Rect2(480, 440, 320, 56)  # the title / result panel button drawn by main.gd
const VIEWER_RECT := Rect2(540, 580, 200, 40)  # touch-only way into the animation viewer (title screen)

var sim: GameSim
var force_visible := false  # set by `-- --touch` so the layout can be checked on a desktop
var touch_seen := false
var held: Dictionary = {}  # pointer id -> control id (or "pause"/"start" handled on press only)


func _ready() -> void:
	z_index = 100


func is_active() -> bool:
	return force_visible or touch_seen or DisplayServer.is_touchscreen_available()


func _process(_delta: float) -> void:
	if sim != null and sim.state != "playing" and not held.is_empty():
		release_all()
	queue_redraw()


func release_all() -> void:
	for id in held.keys():
		_release(id)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch_seen = true
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(-1, event.position)
		else:
			_release(-1)


func hit_control(p: Vector2) -> String:
	for id in BUTTONS:
		var b: Array = BUTTONS[id]
		if p.distance_to(b[1]) <= float(b[2]) + SLOP:
			return id
	return ""


func _press(pointer: int, raw_pos: Vector2) -> void:
	if sim == null:
		return
	var p := raw_pos  # events reach _input already mapped to the 1280x720 viewport (canvas_items stretch)
	if sim.state != "playing":
		if START_RECT.grow(8.0).has_point(p) and (sim.state == "title" or sim.result_ready):
			start_requested.emit()
		elif sim.state == "title" and is_active() and VIEWER_RECT.grow(8.0).has_point(p):
			viewer_requested.emit()
		return
	if not is_active():
		return
	if PAUSE_RECT.grow(8.0).has_point(p):
		pause_requested.emit()
		return
	if sim.paused:
		return
	var id := hit_control(p)
	if id != "":
		held[pointer] = id
		Input.action_press(BUTTONS[id][0])


func _release(pointer: int) -> void:
	if held.has(pointer):
		Input.action_release(BUTTONS[held[pointer]][0])
		held.erase(pointer)


func _draw() -> void:
	if sim == null or not is_active():
		return
	if sim.state == "playing":
		_draw_controls()
	elif sim.state == "title":
		draw_rect(VIEWER_RECT, Color(8 / 255.0, 38 / 255.0, 36 / 255.0, 0.7))
		draw_rect(VIEWER_RECT, Color(1, 1, 1, 0.5), false, 2.0)
		draw_string(ThemeDB.fallback_font, VIEWER_RECT.position + Vector2(0, 27), "Animation viewer", HORIZONTAL_ALIGNMENT_CENTER,
			VIEWER_RECT.size.x, 20, Color("fff0c2"))
	var win := get_window().size
	if win.y > win.x and win.x <= 900:
		draw_rect(Rect2(0, 0, W, H), Color("0b2825"))
		var f: Font = ThemeDB.fallback_font
		draw_string(f, Vector2(0, H / 2.0), "For the best adventure, turn your tablet sideways.",
			HORIZONTAL_ALIGNMENT_CENTER, W, 30, Color("fff0c2"))


func _draw_controls() -> void:
	var f: Font = ThemeDB.fallback_font
	var down: Array = held.values()
	for id in BUTTONS:
		var b: Array = BUTTONS[id]
		var pressed := down.has(id)
		var c: Vector2 = b[1] + (Vector2(0, 3) if pressed else Vector2.ZERO)
		var r: float = b[2] * (0.96 if pressed else 1.0)
		var base := Color(8 / 255.0, 38 / 255.0, 36 / 255.0, 0.62)
		match id:
			"jump": base = Color(232 / 255.0, 93 / 255.0, 63 / 255.0, 0.7)
			"attack": base = Color(200 / 255.0, 128 / 255.0, 38 / 255.0, 0.72)
			"dash": base = Color(29 / 255.0, 119 / 255.0, 116 / 255.0, 0.72)
		if pressed:
			base = Color(232 / 255.0, 93 / 255.0, 63 / 255.0, 0.82)
		draw_circle(c + Vector2(0, 4), r, Color(0, 0, 0, 0.35))
		draw_circle(c, r, base)
		draw_circle(c + Vector2(0, -r * 0.28), r * 0.62, Color(1, 1, 1, 0.09))  # top highlight, so the button looks domed
		draw_arc(c, r - 1.5, 0.0, TAU, 48, Color(1.0, 0.82, 0.36, 0.9), 3.0, true)  # gold rim to match the HUD frame
		draw_arc(c, r - 7.0, 0.0, TAU, 48, Color(1, 1, 1, 0.25), 1.5, true)
		if id == "left" or id == "right":
			var s := 1.0 if id == "left" else -1.0  # arrow tip points the way the hero moves
			draw_colored_polygon(PackedVector2Array([c + Vector2(-12 * s, 0), c + Vector2(10 * s, -16), c + Vector2(10 * s, 16)]), Color.WHITE)
		else:
			draw_string(f, c + Vector2(-r, 8), b[3], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 22, Color.WHITE)
	draw_rect(PAUSE_RECT, Color(8 / 255.0, 38 / 255.0, 36 / 255.0, 0.6))
	draw_rect(PAUSE_RECT, Color(1, 1, 1, 0.5), false, 2.0)
	if sim.paused:
		draw_colored_polygon(PackedVector2Array([PAUSE_RECT.position + Vector2(16, 10), PAUSE_RECT.position + Vector2(16, 30), PAUSE_RECT.position + Vector2(32, 20)]), Color.WHITE)
	else:
		draw_rect(Rect2(PAUSE_RECT.position + Vector2(14, 10), Vector2(6, 20)), Color.WHITE)
		draw_rect(Rect2(PAUSE_RECT.position + Vector2(25, 10), Vector2(6, 20)), Color.WHITE)
