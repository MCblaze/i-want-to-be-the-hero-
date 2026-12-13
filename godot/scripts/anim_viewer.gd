class_name AnimViewer
extends Control
## Port of web/animation-preview.html + animation-preview.js: every clip of a character playing in its own card,
## with pause, flip and speed controls. Opened from the title screen with V; Esc or the Back button returns.
## Dev hook: `-- --character=<id> --screenshot=<path>` renders one frame and quits.

const NAMES := {"idle": "Idle", "run": "Run / walk", "rise": "Jump — rise", "apex": "Jump — apex", "fall": "Jump — fall",
	"land": "Landing", "attack": "Attack", "dash": "Hero dash", "hurt": "Hit reaction", "victory": "Victory",
	"telegraph": "Charge warning", "charge": "Charge", "defeat": "Defeat"}
const NOTES := {"attack": "Wind-up → impact → follow-through → recovery", "telegraph": "A clear warning before the charge.",
	"defeat": "A gentle defeat, with time to read the pose.", "victory": "Logan celebrates his first quest.",
	"rise": "Selected while moving upward.", "apex": "Selected at the top of the jump.", "fall": "Selected while falling.",
	"land": "Brief crouch when Logan touches down.", "dash": "Launch → burst → braking."}
const CHARACTERS := {"logan": "Logan", "thornling": "Thornling", "mossback-guardian": "Mossback Guardian"}
const CARD_W := 480.0  # each card draws in a 480x320 space like the web canvases
const CARD_H := 320.0
const REST_AFTER_ACTION := 0.55

var manifest: Dictionary
var defs: Dictionary = {}
var sheets: Dictionary = {}
var current := ""
var paused := false
var direction := 1
var speed := 1.0
var cards: Array = []  # {anim: HeroAnim, view: ClipView, rest: float}
var summary: Label
var error_label: Label
var grid: GridContainer
var pause_btn: Button
var _char_buttons: Dictionary = {}
var _shot_path := ""
var _shot_wait := 4


class ClipView extends Control:
	var viewer: AnimViewer
	var card: Dictionary

	func _init() -> void:
		custom_minimum_size = Vector2(360, 240)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		if viewer == null or card.is_empty():
			return
		var k := size.x / AnimViewer.CARD_W
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_rect(Rect2(0, 0, AnimViewer.CARD_W, AnimViewer.CARD_H), Color("102c28"))
		for x in range(0, int(AnimViewer.CARD_W), 32):
			for y in range(0, int(AnimViewer.CARD_H), 32):
				draw_rect(Rect2(x, y, 1, 1), Color("18392f"))
		draw_rect(Rect2(40, 282, 400, 2), Color("4f7050"))
		viewer.draw_sprite(self, card["anim"], 240.0, 282.0, viewer.direction, 260.0, k)


func _ready() -> void:
	var f := FileAccess.open("res://assets/animations/manifest.json", FileAccess.READ)
	manifest = JSON.parse_string(f.get_as_text())
	for d in manifest["characters"]:
		var path: String = "res://assets/animations/" + d["image"]
		if CHARACTERS.has(d["id"]):
			defs[d["id"]] = d
			if ResourceLoader.exists(path):
				sheets[d["id"]] = load(path)
	_build_ui()
	var start := "logan"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--character="):
			start = a.substr(12)
		elif a.begins_with("--screenshot="):
			_shot_path = a.substr(13)
	select_character(start if defs.has(start) else "logan")


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("091c1c")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # after add_child so it fills the parent
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var eyebrow := Label.new()
	eyebrow.text = "I WANT TO BE THE HERO"
	eyebrow.add_theme_color_override("font_color", Color("efbd51"))
	eyebrow.add_theme_font_size_override("font_size", 13)
	title.add_child(eyebrow)
	var h1 := Label.new()
	h1.text = "Logan & friends, in motion."
	h1.add_theme_font_size_override("font_size", 32)
	h1.add_theme_color_override("font_color", Color("f9edc9"))
	title.add_child(h1)
	var back := Button.new()
	back.text = "Back to the game (Esc)"
	back.pressed.connect(go_back)
	top.add_child(back)
	var hint := Label.new()
	hint.text = "Watch each action. Slow it down, pause, or flip the character."
	hint.add_theme_color_override("font_color", Color("aac5b9"))
	col.add_child(hint)
	var nav := HBoxContainer.new()
	col.add_child(nav)
	var grp := ButtonGroup.new()
	for id in CHARACTERS:
		var b := Button.new()
		b.text = CHARACTERS[id]
		b.toggle_mode = true
		b.button_group = grp
		b.pressed.connect(select_character.bind(id))
		nav.add_child(b)
		_char_buttons[id] = b
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	col.add_child(bar)
	summary = Label.new()
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(summary)
	pause_btn = Button.new()
	pause_btn.text = "Pause"
	pause_btn.toggle_mode = true
	pause_btn.toggled.connect(set_paused)
	bar.add_child(pause_btn)
	var flip := Button.new()
	flip.text = "Flip"
	flip.toggle_mode = true
	flip.toggled.connect(func(on: bool) -> void: direction = -1 if on else 1)
	bar.add_child(flip)
	var sp_label := Label.new()
	sp_label.text = "Speed"
	bar.add_child(sp_label)
	var opt := OptionButton.new()
	for pair in [["¼×", 0.25], ["½×", 0.5], ["1×", 1.0], ["2×", 2.0]]:
		opt.add_item(pair[0])
		opt.set_item_metadata(opt.item_count - 1, pair[1])
	opt.select(2)
	opt.item_selected.connect(func(i: int) -> void: speed = float(opt.get_item_metadata(i)))
	bar.add_child(opt)
	error_label = Label.new()
	error_label.add_theme_color_override("font_color", Color("ffae8e"))
	error_label.visible = false
	col.add_child(error_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)


func select_character(id: String) -> void:
	current = id
	if _char_buttons.has(id):
		_char_buttons[id].set_pressed_no_signal(true)
	for c in grid.get_children():
		c.queue_free()
		grid.remove_child(c)
	cards.clear()
	var def: Dictionary = defs[id]
	if not sheets.has(id):
		error_label.text = "The animation image could not load."
		error_label.visible = true
		summary.text = ""
		return
	error_label.visible = false
	summary.text = "%d frames · %d clips" % [int(def["columns"]) * int(def["rows"]), def["clips"].size()]
	for clip in def["clips"]:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := VBoxContainer.new()
		panel.add_child(box)
		var head := HBoxContainer.new()
		var t := Label.new()
		t.text = NAMES.get(clip["name"], clip["name"])
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var badge := Label.new()
		badge.text = "LOOP" if clip["loop"] else "ACTION"
		badge.add_theme_color_override("font_color", Color("83b5a2"))
		badge.add_theme_font_size_override("font_size", 11)
		head.add_child(t)
		head.add_child(badge)
		box.add_child(head)
		var view := ClipView.new()
		view.viewer = self
		view.custom_minimum_size = Vector2(360, 240)
		box.add_child(view)
		var note := Label.new()
		note.text = NOTES.get(clip["name"], "%d frames · %d fps" % [clip["frames"].size(), clip["fps"]])
		note.add_theme_color_override("font_color", Color("aac5b9"))
		note.add_theme_font_size_override("font_size", 13)
		box.add_child(note)
		grid.add_child(panel)
		var card := {"anim": HeroAnim.new(def).play(clip["name"]), "view": view, "rest": 0.0}
		view.card = card
		cards.append(card)


func set_paused(on: bool) -> void:
	paused = on
	if pause_btn != null:
		pause_btn.text = "Play" if on else "Pause"


## Advance every card by `delta` real seconds (the web loop: dt capped at 0.05, times the speed).
func step(delta: float) -> void:
	var dt := minf(0.05, delta) * speed
	for card in cards:
		var a: HeroAnim = card["anim"]
		if not paused:
			a.update(dt)
			if not a.clip["loop"] and a.time >= a.duration():
				card["rest"] += dt
				if card["rest"] > REST_AFTER_ACTION:
					a.seek(0.0)
					card["rest"] = 0.0
		(card["view"] as Control).queue_redraw()


func draw_sprite(canvas: CanvasItem, anim: HeroAnim, foot_x: float, foot_y: float, dir: int, height: float, k: float) -> void:
	var def: Dictionary = anim.definition
	var tex: Texture2D = sheets[def["id"]]
	var fr := anim.frame()
	var r: Dictionary = def["regions"][fr]
	var scale: float = height / (float(tex.get_height()) / float(def["rows"]))
	var w: float = float(r["w"]) * scale
	var h: float = float(r["h"]) * scale
	var pv: Dictionary = def["pivots"][fr]
	canvas.draw_set_transform_matrix(Transform2D(0.0, Vector2(k * (1.0 if dir == int(def["facing"]) else -1.0), k), 0.0,
		Vector2(roundf(foot_x) * k, roundf(foot_y) * k)))
	canvas.draw_texture_rect_region(tex, Rect2(roundf(-w * float(pv["x"])), roundf(-h * float(pv["y"])), roundf(w), roundf(h)),
		Rect2(r["x"], r["y"], r["w"], r["h"]))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func go_back() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _process(delta: float) -> void:
	step(delta)
	if _shot_path != "":
		_shot_wait -= 1
		if _shot_wait == 0:
			get_viewport().get_texture().get_image().save_png(_shot_path)
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		go_back()
