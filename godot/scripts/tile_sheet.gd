class_name TileSheet
extends RefCounted
## Draft pixel-art sheet loader: slices a PNG by its JSON manifest and draws cells at whole pixels, 1:1.
## Missing or malformed sheets give `ok == false`, and callers keep their vector art, so the sheets are optional.
## Every draw position is rounded; callers pass world-anchored x so tiling never shimmers while scrolling.

var tex: Texture2D
var cell := Vector2i(16, 16)
var cols := 1
var rows := 1
var fps := 0.0
var pivot := Vector2i.ZERO
var names: Array = []
var nine := {}
var ok := false


static func load_sheet(family: String, id: String) -> TileSheet:
	var s := TileSheet.new()
	var base := "res://assets/pixelart/%s/%s" % [family, id]
	if not FileAccess.file_exists(base + ".json"):
		return s
	var j = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if typeof(j) != TYPE_DICTIONARY or not j.has("cell") or not j.has("frames"):
		return s
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(base + ".png")) != OK:
		return s
	s.tex = ImageTexture.create_from_image(img)
	s.cell = Vector2i(int(j["cell"][0]), int(j["cell"][1]))
	s.cols = maxi(1, int(j.get("columns", 1)))
	s.rows = maxi(1, int(j.get("rows", 1)))
	s.fps = float(j.get("fps", 0.0))
	if j.has("pivot"):
		s.pivot = Vector2i(int(j["pivot"][0]), int(j["pivot"][1]))
	for f in j["frames"]:
		s.names.append(String(f["name"]))
	s.nine = j.get("nine_patch", {})
	s.ok = img.get_width() == s.cell.x * s.cols and img.get_height() == s.cell.y * s.rows
	return s


func count() -> int:
	return names.size()


func index_of(n: String) -> int:
	return names.find(n)


func src(i: int) -> Rect2:
	i = clampi(i, 0, maxi(0, names.size() - 1))
	return Rect2((i % cols) * cell.x, (i / cols) * cell.y, cell.x, cell.y)


## Frame for an animation clock: loops `n` frames starting at `first` at the sheet's fps.
func anim_index(t: float, first: int = 0, n: int = -1) -> int:
	var m := names.size() - first if n < 0 else n
	if fps <= 0.0 or m <= 1:
		return first
	return first + int(floor(t * fps)) % m


## Draw frame `i` with its pivot at (x, y), at whole pixels.
func draw_at(c: CanvasItem, i: int, x: float, y: float, mod: Color = Color.WHITE, flip: bool = false) -> void:
	if not ok:
		return
	var dx := roundf(x) - pivot.x
	var dy := roundf(y) - pivot.y
	var r := src(i)
	if flip:
		dx = roundf(x) - (cell.x - pivot.x)
		c.draw_texture_rect_region(tex, Rect2(dx + cell.x, dy, -cell.x, cell.y), r, mod)
	else:
		c.draw_texture_rect_region(tex, Rect2(dx, dy, cell.x, cell.y), r, mod)


## Draw frame `i` with its top-left at (x, y).
func draw_tl(c: CanvasItem, i: int, x: float, y: float, mod: Color = Color.WHITE) -> void:
	if ok:
		c.draw_texture_rect_region(tex, Rect2(roundf(x), roundf(y), cell.x, cell.y), src(i), mod)


## Tile frame `i` across a rectangle at 1:1, clipping the last tile. `origin` shifts the pattern so it is
## anchored to the world, not the screen (pass the world x of the rect's left edge).
func tile_rect(c: CanvasItem, i: int, r: Rect2, origin: float = 0.0, mod: Color = Color.WHITE) -> void:
	if not ok or r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var s := src(i)
	var x0 := roundf(r.position.x)
	var y0 := roundf(r.position.y)
	var x1 := roundf(r.end.x)
	var y1 := roundf(r.end.y)
	var shift := int(floor(fposmod(origin, float(cell.x))))
	var y := y0
	while y < y1:
		var h := minf(float(cell.y), y1 - y)
		var x := x0 - shift
		while x < x1:
			var cx := maxf(x, x0)
			var ex := minf(x + cell.x, x1)
			if ex > cx:
				c.draw_texture_rect_region(tex, Rect2(cx, y, ex - cx, h), Rect2(s.position.x + (cx - x), s.position.y, ex - cx, h), mod)
			x += cell.x
		y += cell.y


## Nine-patch for panels: corners and edges 1:1, centre tiled.
func draw_nine(c: CanvasItem, r: Rect2, mod: Color = Color.WHITE) -> void:
	if not ok or nine.is_empty():
		return
	var L := float(nine["left"])
	var R := float(nine["right"])
	var T := float(nine["top"])
	var B := float(nine["bottom"])
	var cw := float(cell.x)
	var ch := float(cell.y)
	var x := roundf(r.position.x)
	var y := roundf(r.position.y)
	var w := roundf(r.size.x)
	var h := roundf(r.size.y)
	var mw := w - L - R
	var mh := h - T - B
	if mw < 0.0 or mh < 0.0:
		return
	_piece(c, Rect2(0, 0, L, T), Vector2(x, y), mod)
	_piece(c, Rect2(cw - R, 0, R, T), Vector2(x + w - R, y), mod)
	_piece(c, Rect2(0, ch - B, L, B), Vector2(x, y + h - B), mod)
	_piece(c, Rect2(cw - R, ch - B, R, B), Vector2(x + w - R, y + h - B), mod)
	_strip(c, Rect2(L, 0, cw - L - R, T), Rect2(x + L, y, mw, T), mod)
	_strip(c, Rect2(L, ch - B, cw - L - R, B), Rect2(x + L, y + h - B, mw, B), mod)
	_strip(c, Rect2(0, T, L, ch - T - B), Rect2(x, y + T, L, mh), mod)
	_strip(c, Rect2(cw - R, T, R, ch - T - B), Rect2(x + w - R, y + T, R, mh), mod)
	_strip(c, Rect2(L, T, cw - L - R, ch - T - B), Rect2(x + L, y + T, mw, mh), mod)


func _piece(c: CanvasItem, s: Rect2, p: Vector2, mod: Color) -> void:
	c.draw_texture_rect_region(tex, Rect2(p, s.size), s, mod)


func _strip(c: CanvasItem, s: Rect2, d: Rect2, mod: Color) -> void:
	var y := d.position.y
	while y < d.end.y:
		var h := minf(s.size.y, d.end.y - y)
		var x := d.position.x
		while x < d.end.x:
			var w := minf(s.size.x, d.end.x - x)
			c.draw_texture_rect_region(tex, Rect2(x, y, w, h), Rect2(s.position, Vector2(w, h)), mod)
			x += s.size.x
		y += s.size.y
