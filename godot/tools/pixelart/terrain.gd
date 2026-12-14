extends SceneTree
# Deterministic terrain pixel-art generator (see docs/godot-migration/level1/PIXEL-SPEC.md).
# Run: Godot --headless --path godot --script res://tools/pixelart/terrain.gd
# Provenance: authored procedurally, no external source; rights UNKNOWN.

const OUT := "res://assets/pixelart/terrain/"
const PAL := "0a0f0d 0b1512 14231f 1c2f17 203329 2d4337 3a2f33 4a5d52 6b7d6e 8fa08f b4c2ae 1f4a2c 2f6b3a 3f8a40 52803a 6fa044 86bb52 a6dc6c c9ef8a 8a5a1e c98a2e ffd15c fff0a5 3e2a1a 5e4628 8a6a3e b08a50 b5457a ff5a6e ff9ec4 ffe0ee 1d7774 45c7b3 a8f0e0 4a2f63 7a4f96 c9a8e0 ffffff"
# brick joint layouts per course (period 64). Fixed across variants so mid tiles A/B/C join seamlessly.
const JOINTS := [[0, 27, 45], [14, 37, 54], [7, 31, 50], [20, 41, 60], [3, 24, 47], [16, 35, 56], [10, 30, 52], [22, 43, 61]]
const GLYPHS := [
	["...#...", "#..#..#", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "#..#..#", "...#..."],
	[".#####.", "#.....#", "#..#...", "#..#...", ".#.###.", "...#...", "...#...", "#..#..#", ".######"],
	["..###..", ".#...#.", "#..#..#", "#.###.#", "#..#..#", ".#...#.", "..###..", "...#...", "..###.."],
	["#.....#", "##...##", "#.#.#.#", "#..#..#", "#.....#", "#..#..#", "#.#.#.#", "##...##", "#.....#"],
]
const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
	"Q": "010101101111011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111", "0": "111101101101111", "1": "010110010010111",
	"2": "110001010100111", "3": "110001010001110", "4": "101101111001001", "5": "111100110001110",
	"6": "011100111101111", "7": "111001010010010", "8": "111101111101111", "9": "111101111001110",
	"_": "000000000000111", "X_": "", "-": "000000111000000",
}

var P := {}
var W := 64
var H := 32
var ids := PackedInt32Array()
var gd := PackedInt32Array()
var ga := PackedInt32Array()
var cl := PackedColorArray()
var stn := PackedByteArray()
var ov := {}

var cname := ""
var ccw := 0
var cch := 0
var ccols := 0
var crows := 0
var cimg: Image
var cframes: Array = []
var sheets := {}
var sheet_order: Array = []


func _init() -> void:
	for h in PAL.split(" "):
		P[h] = Color.html(h)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	build_ground_lip()
	build_grass_sway()
	build_earth()
	build_ledge()
	build_crumble()
	build_bridge()
	build_rune()
	build_oneway()
	make_preview()
	print("terrain: done")
	quit()


# ---------------------------------------------------------------- helpers
func c(h: String) -> Color:
	return P[h]


func hh(a: int, b: int = 0, d: int = 0) -> int:
	var x: int = ((a * 73856093) ^ (b * 19349663) ^ (d * 83492791) ^ 0x5bd1e995) & 0x7fffffff
	x = (((x >> 15) ^ x) * 2246822519) & 0x7fffffff
	x = (((x >> 13) ^ x) * 3266489917) & 0x7fffffff
	x = (x >> 16) ^ x
	return x & 0x7fffffff


func pc(a: int, b: int = 0, d: int = 0) -> int:
	return hh(a, b, d) % 100


func new_tile(w: int, h: int) -> void:
	W = w
	H = h
	var n := w * h
	ids.resize(n)
	ids.fill(0)
	gd.resize(n)
	gd.fill(-1)
	ga.resize(n)
	ga.fill(0)
	cl.resize(n)
	cl.fill(Color(0, 0, 0, 0))
	stn.resize(n)
	stn.fill(0)
	ov = {}


func ids_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= W or y >= H:
		return -1
	return ids[y * W + x]


func mirror() -> void:
	for y in range(H):
		for x in range(W / 2):
			var a := y * W + x
			var b := y * W + (W - 1 - x)
			var t := ids[a]; ids[a] = ids[b]; ids[b] = t
			t = gd[a]; gd[a] = gd[b]; gd[b] = t
			t = ga[a]; ga[a] = ga[b]; ga[b] = t


func jag(y: int, variant: int, sd: int) -> int:
	var n := pc(y / 2, variant, sd)
	if n < 45:
		return 0
	if n < 80:
		return 1
	return 2


func make_top(variant: int, w: int, base: int) -> PackedInt32Array:
	var t := PackedInt32Array()
	t.resize(w)
	t.fill(base)
	var x := 3
	while x < w - 3:
		var h0 := pc(x, variant, 21)
		var ln := 2 + hh(x, variant, 22) % 4
		var hv := base
		if h0 < 14:
			hv = base - 3
			ln = 2
		elif h0 < 38:
			hv = base - 1
		elif h0 < 52:
			hv = base - 2
		elif h0 < 66:
			hv = base + 1
		for k in range(ln):
			if x + k < w - 3:
				t[x + k] = hv
		x += ln
	return t


# ---------------------------------------------------------------- stone + grass shading
func joints_for(pat: int, w: int) -> Array:
	var base: Array = JOINTS[pat]
	if w <= 64:
		return base
	var out: Array = []
	for rep in range(w / 64):
		for j in base:
			var s := 0
			if rep > 0:
				s = (j * 7 + pat + rep * 3) % 5 - 2
			out.append(j + rep * 64 + s)
	return out


func stone_px(x: int, y: int, variant: int, deep: bool, cofs: int, w: int) -> Color:
	var ci := y / 8
	var ly := y % 8
	var pat := (ci + cofs) % 8
	var js := joints_for(pat, w)
	var n := js.size()
	var bi := n - 1
	for i in range(n):
		if x >= js[i]:
			bi = i
	var lx: int = x - js[bi]
	if lx < 0:
		lx += w
	var tone := pc(pat, bi, 5 + cofs)
	var ramp: Array
	if deep:
		if tone < 55:
			ramp = ["14231f", "203329", "2d4337"]
		elif tone < 90:
			ramp = ["203329", "2d4337", "4a5d52"]
		else:
			ramp = ["0b1512", "14231f", "203329"]
	else:
		if tone < 55:
			ramp = ["203329", "2d4337", "4a5d52"]
		elif tone < 88:
			ramp = ["2d4337", "4a5d52", "6b7d6e"]
		else:
			ramp = ["14231f", "203329", "2d4337"]
	if ly == 7 or lx == 0:
		return c("0b1512")
	var n2 := pc(x, y, variant)
	if ly == 0:
		return c(ramp[2]) if n2 < 78 else c(ramp[1])
	if lx == 1:
		return c(ramp[2]) if (x + y) % 2 == 0 else c(ramp[1])
	if ly == 6:
		return c(ramp[0]) if (x + y) % 2 == 0 else c(ramp[1])
	if ly == 5:
		return c(ramp[0]) if ((x + y) % 4 == 0 or n2 < 10) else c(ramp[1])
	if n2 < 6:
		return c(ramp[0])
	if n2 > 94:
		return c(ramp[2])
	return c(ramp[1])


func grass_px(g: int, dep: int, x: int, y: int, variant: int) -> Color:
	var n := pc(x, y, variant + 31)
	if g == dep - 1 and dep > 3:
		return c("1f4a2c") if n < 45 else c("2f6b3a")
	if g <= 1:
		if n < 32:
			return c("c9ef8a")
		return c("a6dc6c") if n < 80 else c("86bb52")
	if g == 2:
		if n < 25:
			return c("a6dc6c")
		return c("86bb52") if n < 75 else c("6fa044")
	if g == 3:
		if n < 30:
			return c("86bb52")
		return c("6fa044") if n < 80 else c("52803a")
	if g == 4:
		return c("6fa044") if n < 35 else c("52803a")
	return c("52803a") if n < 55 else c("3f8a40")


func fill(o: Dictionary) -> void:
	var variant: int = o.get("variant", 0)
	var deep: bool = o.get("deep", false)
	var cofs: int = o.get("cofs", 0)
	var wper: int = o.get("wper", 64)
	var under: bool = o.get("under", false)
	var bevel: bool = o.get("bevel", false)
	for y in range(H):
		for x in range(W):
			var i: int = y * W + x
			if ids[i] == 0:
				continue
			var g := gd[i]
			var dep := 5 + (1 if pc(ga[i], variant, 7) < 40 else 0) + (1 if pc(ga[i], variant, 8) < 15 else 0)
			var col: Color
			if g >= 0 and g < dep:
				col = grass_px(g, dep, x, y, variant)
				stn[i] = 0
			else:
				col = stone_px(x, y, variant, deep, cofs, wper)
				stn[i] = 1
				if g >= dep and g < dep + 2:
					var s := g - dep
					if s == 0:
						col = c("0b1512") if (x + y) % 2 == 0 else c("14231f")
					else:
						col = c("14231f") if (x + y) % 2 == 0 else col
				elif bevel and ids_at(x, y - 1) > 0 and ids_at(x, y - 2) == 0:
					col = c("8fa08f") if pc(x, y, variant) < 45 else c("6b7d6e")
			if under and stn[i] == 1:
				if y + 1 < H and ids_at(x, y + 1) > 0 and ids_at(x, y + 2) == 0:
					col = c("14231f") if (x + y) % 2 == 0 else c("203329")
				elif y + 2 < H and ids_at(x, y + 1) > 0 and ids_at(x, y + 2) > 0 and ids_at(x, y + 3) == 0 and (x + y) % 2 == 0:
					col = c("203329") if not deep else c("14231f")
			cl[i] = col
	for k in ov:
		cl[k] = ov[k]


func moss_blob(mx: int, my: int, sd: int) -> void:
	var shape := [
		[0, 0, "6fa044"], [1, 0, "86bb52"], [2, 0, "6fa044"],
		[-1, 1, "3f8a40"], [0, 1, "52803a"], [1, 1, "3f8a40"], [2, 1, "52803a"], [3, 1, "3f8a40"],
		[0, 2, "2f6b3a"], [1, 2, "2f6b3a"], [2, 2, "1f4a2c"],
	]
	if pc(sd, 1, 2) < 55:
		shape.append([1, 3, "1f4a2c"])
	for p in shape:
		var x: int = mx + p[0]
		var y: int = my + p[1]
		if ids_at(x, y) > 0 and stn[y * W + x] == 1:
			cl[y * W + x] = c(p[2])


func crack(cx: int, cy: int, ln: int, sd: int, deep: bool) -> void:
	var x := cx
	var y := cy
	for s in range(ln):
		if x < 3 or x > W - 4 or y >= H - 1:
			break
		var i: int = y * W + x
		if ids[i] > 0 and stn[i] == 1:
			cl[i] = c("0b1512")
			var li := y * W + x - 1
			if ids[li] > 0 and stn[li] == 1 and pc(x, y, sd) < 45:
				cl[li] = c("4a5d52") if deep else c("6b7d6e")
		y += 1
		var d := hh(s, sd, 3) % 5
		if d == 0:
			x -= 1
		elif d == 1:
			x += 1
		if s == 3 and ln > 7:
			crack(x + 1, y, 3, sd + 5, deep)


func root(rx: int, ry: int, ln: int, sd: int) -> void:
	var x := rx
	var y := ry
	for s in range(ln):
		if y >= H - 1:
			break
		if x < 3 or x > W - 4:
			break
		var i: int = y * W + x
		if ids[i] > 0 and stn[i] == 1:
			cl[i] = c("3e2a1a") if s % 3 != 1 else c("5e4628")
			if x + 1 < W and ids[i + 1] > 0 and stn[i + 1] == 1 and s % 2 == 0:
				cl[i + 1] = c("3e2a1a")
		y += 1
		if hh(s, sd, 4) % 3 == 0:
			x += (1 if hh(s, sd, 5) % 2 == 0 else -1)


func deco(o: Dictionary) -> void:
	var variant: int = o.get("variant", 0)
	var deep: bool = o.get("deep", false)
	var moss: int = o.get("moss", 0)
	var cracks: int = o.get("cracks", 0)
	var roots: int = o.get("roots", 0)
	var my0: int = o.get("moss_y0", 12)
	var clen: int = o.get("crack_len", 7)
	for k in range(moss):
		var mx := 6 + hh(k, variant, 41) % (W - 12)
		var my := my0 + hh(k, variant, 42) % maxi(1, H - my0 - 6)
		moss_blob(mx, my, variant * 11 + k)
	for k in range(cracks):
		var cx := 8 + hh(k, variant, 43) % (W - 16)
		var cy := my0 + hh(k, variant, 44) % maxi(1, H - my0 - 12)
		crack(cx, cy, clen + hh(k, variant, 45) % 5, variant * 13 + k, deep)
	for k in range(roots):
		root(8 + hh(k, variant, 46) % (W - 16), 2 + hh(k, variant, 47) % 12, 10 + hh(k, variant, 48) % 9, variant * 17 + k)


func rim(o: Dictionary) -> void:
	var fl: Dictionary = o.get("rim", {})
	var rt: bool = fl.get("t", true)
	var rl: bool = fl.get("l", true)
	var rr: bool = fl.get("r", true)
	var rb: bool = fl.get("b", false)
	var et: bool = fl.get("et", false)
	var el: bool = fl.get("el", false)
	var er: bool = fl.get("er", false)
	var eb: bool = fl.get("eb", false)
	var side_ids: Array = fl.get("side_ids", [])
	var marks: Array = []
	for y in range(H):
		for x in range(W):
			var id := ids[y * W + x]
			if id <= 0:
				continue
			var sides := side_ids.is_empty() or side_ids.has(id)
			var hit := false
			if rt and nb(x, y - 1, id, et) != id:
				hit = true
			if rb and nb(x, y + 1, id, eb) != id:
				hit = true
			if sides and rl and nb(x - 1, y, id, el) != id:
				hit = true
			if sides and rr and nb(x + 1, y, id, er) != id:
				hit = true
			if hit:
				marks.append(y * W + x)
	for m in marks:
		cl[m] = c("0a0f0d")


func nb(x: int, y: int, id: int, edge: bool) -> int:
	if x < 0 or y < 0 or x >= W or y >= H:
		return -1 if edge else id
	return ids[y * W + x]


func finish(o: Dictionary) -> void:
	fill(o)
	deco(o)
	rim(o)


# ---------------------------------------------------------------- sheet plumbing
func start_sheet(nm: String, cw: int, ch: int, cols: int, rows: int) -> void:
	cname = nm
	ccw = cw
	cch = ch
	ccols = cols
	crows = rows
	cimg = Image.create(cols * cw, rows * ch, false, Image.FORMAT_RGBA8)
	cimg.fill(Color(0, 0, 0, 0))
	cframes = []


func put_frame(fname: String, clip: String) -> void:
	var idx := cframes.size()
	var ox := (idx % ccols) * ccw
	var oy := (idx / ccols) * cch
	for y in range(H):
		for x in range(W):
			if ids[y * W + x] > 0:
				cimg.set_pixel(ox + x, oy + y, cl[y * W + x])
	cframes.append({"name": fname, "clip": clip})


func end_sheet(fps: int, looped: bool, pivot: Array) -> void:
	var meta := {"cell": [ccw, cch], "columns": ccols, "rows": crows, "frames": cframes, "fps": fps, "loop": looped, "pivot": pivot}
	cimg.save_png(ProjectSettings.globalize_path(OUT + cname + ".png"))
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT + cname + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  ") + "\n")
	f.close()
	sheets[cname] = {"img": cimg, "cw": ccw, "ch": cch, "frames": cframes}
	sheet_order.append(cname)


# ---------------------------------------------------------------- ground_lip
func lip_opts(v: int) -> Dictionary:
	return {"variant": v, "moss": 3, "cracks": 2, "moss_y0": 14}


func build_mid(v: int) -> void:
	new_tile(64, 32)
	var top := make_top(v, 64, 6)
	for y in range(32):
		for x in range(64):
			if y >= top[x]:
				var i: int = y * 64 + x
				ids[i] = 1
				gd[i] = y - top[x]
				ga[i] = x
	finish(lip_opts(v))


func build_cap(v: int, big: bool, right: bool) -> void:
	new_tile(64, 32)
	var top := make_top(v, 64, 6)
	var prof: Array = [17, 13, 11, 9, 8, 7, 6, 6, 6, 6] if big else [13, 10, 8, 7, 6, 6, 6, 6]
	for x in range(prof.size()):
		top[x] = prof[x]
	var first := PackedInt32Array()
	first.resize(32)
	for y in range(32):
		var xl := jag(y, v, 51) if y >= prof[0] else 0
		first[y] = 99
		for x in range(64):
			if y >= top[x] and x >= xl:
				var i: int = y * 64 + x
				ids[i] = 1
				gd[i] = y - top[x]
				ga[i] = x
				if first[y] == 99:
					first[y] = x
	if big:
		for y in range(32):
			if y > 26 or first[y] == 99:
				continue
			for x in range(64):
				var i: int = y * 64 + x
				var fg := x - first[y]
				if ids[i] > 0 and fg < 6 and (gd[i] < 0 or fg < gd[i]):
					gd[i] = fg
					ga[i] = y + 100
	if right:
		mirror()
	var o := lip_opts(v)
	o["rim"] = {"er": true} if right else {"el": true}
	finish(o)


func build_pit(v: int, right: bool) -> void:
	new_tile(64, 32)
	var top := make_top(v, 64, 6)
	var xr := PackedInt32Array()
	xr.resize(32)
	var over: Array = [48, 50, 52, 52, 52, 51, 50, 48]
	var last := PackedInt32Array()
	last.resize(32)
	for y in range(32):
		if y < 6:
			xr[y] = 48
		elif y < 14:
			xr[y] = over[y - 6]
		else:
			xr[y] = 44 + jag(y, v, 52)
		last[y] = -1
		for x in range(64):
			if y >= top[x] and x <= xr[y]:
				var i: int = y * 64 + x
				ids[i] = 1
				gd[i] = y - top[x]
				ga[i] = x
				last[y] = x
	# the cell's right half above y=6 is empty in the corner: carve the cap rounding
	for y in range(32):
		if last[y] < 0:
			continue
		for x in range(64):
			var i: int = y * 64 + x
			var fg := last[y] - x
			if ids[i] > 0 and y >= 12 and y <= 21 and fg < 3 and (gd[i] < 0 or fg < gd[i]):
				gd[i] = fg
				ga[i] = y + 300
	if right:
		mirror()
	var o := lip_opts(v)
	o["rim"] = {"el": false}
	finish(o)


func build_inner(v: int) -> void:
	new_tile(64, 32)
	var top := make_top(v, 64, 6)
	for y in range(32):
		for x in range(64):
			var i: int = y * 64 + x
			if x <= 20:
				ids[i] = 1
				if y <= 12 + 4:
					var fg := 20 - x
					if fg < 6:
						gd[i] = fg
						ga[i] = y + 200
			elif y >= top[x]:
				ids[i] = 1
				gd[i] = y - top[x]
				ga[i] = x
	var o := lip_opts(v)
	o["rim"] = {"l": true}
	finish(o)


func build_ground_lip() -> void:
	start_sheet("ground_lip", 64, 32, 9, 1)
	build_cap(1, false, false)
	put_frame("left_cap", "static")
	build_mid(11)
	put_frame("mid_a", "static")
	build_mid(22)
	put_frame("mid_b", "static")
	build_mid(33)
	put_frame("mid_c", "static")
	build_cap(2, false, true)
	put_frame("right_cap", "static")
	build_inner(4)
	put_frame("inner_corner", "static")
	build_cap(5, true, false)
	put_frame("outer_corner", "static")
	build_pit(6, false)
	put_frame("pit_edge_l", "static")
	build_pit(7, true)
	put_frame("pit_edge_r", "static")
	end_sheet(0, false, [32, 6])


# ---------------------------------------------------------------- grass_sway
func build_grass_sway() -> void:
	start_sheet("grass_sway", 64, 32, 4, 1)
	for f in range(4):
		new_tile(64, 32)
		var blades: Array = []
		for i in range(17):
			var x0 := (i * 4 + hh(i, 1, 90) % 3) % 64
			var ht := 7 + hh(i, 2, 91) % 9
			var amp := 1.0 + float(hh(i, 3, 92) % 3) * 0.9
			var sgn := 1.0 if hh(i, 4, 93) % 2 == 0 else -1.0
			var ph := float(hh(i, 5, 94) % 4)
			blades.append([x0, ht, amp * sgn, ph, i])
		blades.sort_custom(func(a, b): return a[1] < b[1])
		for b in blades:
			var lean: float = b[2] * sin(TAU * (float(f) + b[3]) / 4.0 + 0.6)
			var ht: int = b[1]
			for k in range(ht):
				var t := float(k) / float(ht)
				var xo := int(round(lean * t * t))
				var px: int = (b[0] + xo + 64) % 64
				var py := 28 - k
				var col: Color
				var light: bool = b[4] % 2 == 0
				if t < 0.3:
					col = c("52803a") if light else c("2f6b3a")
				elif t < 0.65:
					col = c("86bb52") if light else c("6fa044")
				elif k >= ht - 2:
					col = c("c9ef8a") if light else c("a6dc6c")
				else:
					col = c("a6dc6c") if light else c("86bb52")
				_sway_put(px, py, col)
				if t < 0.4 and ht >= 10:
					_sway_put((px + 1) % 64, py, c("2f6b3a") if light else c("1f4a2c"))
		# bases: small shadow clumps so the overlay sits on the lip
		for x in range(64):
			if pc(x, 6, 77) < 55:
				_sway_put(x, 29, c("2f6b3a") if pc(x, 1, 78) < 50 else c("1f4a2c"))
		put_frame("sway_%d" % f, "sway")
	end_sheet(6, true, [32, 28])


func _sway_put(x: int, y: int, col: Color) -> void:
	var i: int = y * W + x
	ids[i] = 1
	cl[i] = col


# ---------------------------------------------------------------- earth
func build_earth() -> void:
	start_sheet("earth", 64, 64, 3, 1)
	for v in range(3):
		new_tile(64, 64)
		for i in range(64 * 64):
			ids[i] = 1
		fill({"variant": v * 9 + 3, "deep": true, "cofs": 4})
		deco({"variant": v * 9 + 3, "deep": true, "moss": 2, "cracks": 3, "roots": 2, "moss_y0": 10, "crack_len": 8})
		# pebbles / ore flecks
		for k in range(5):
			var px := 6 + hh(k, v, 61) % 52
			var py := 4 + hh(k, v, 62) % 54
			var i: int = py * 64 + px
			cl[i] = c("4a5d52")
			cl[i + 1] = c("6b7d6e")
			cl[i + 64] = c("203329")
		put_frame("body_" + "abc"[v], "static")
	end_sheet(0, false, [0, 0])


# ---------------------------------------------------------------- ledge
func build_ledge_tile(kind: int, v: int) -> void:
	new_tile(64, 48)
	var top := make_top(v, 64, 5)
	var bot := PackedInt32Array()
	bot.resize(64)
	for x in range(64):
		bot[x] = 35 + hh(x / 3, v, 61) % 3
		if x < 3 or x > 60:
			bot[x] = 36
	for sx in [13 + v % 3 * 2, 33, 50 - v % 3]:
		for dx in range(-4, 5):
			var xx: int = sx + dx
			if xx >= 3 and xx <= 60:
				bot[xx] = maxi(bot[xx], 36 + maxi(0, 9 - 2 * absi(dx)))
	var prof: Array = [12, 9, 7, 6, 5]
	var bprof: Array = [27, 30, 32, 33, 34, 35, 36, 36]
	if kind == 0:
		for x in range(prof.size()):
			top[x] = prof[x]
		for x in range(bprof.size()):
			bot[x] = bprof[x]
	var first := PackedInt32Array()
	first.resize(48)
	for y in range(48):
		var xl := 0
		if kind == 0 and y >= 10:
			xl = jag(y, v, 53)
		first[y] = 99
		for x in range(64):
			if y >= top[x] and y < bot[x] and x >= xl:
				var i: int = y * 64 + x
				ids[i] = 1
				gd[i] = y - top[x]
				ga[i] = x
				if first[y] == 99:
					first[y] = x
	if kind == 0:
		for y in range(20):
			if first[y] == 99:
				continue
			for x in range(64):
				var i: int = y * 64 + x
				var fg := x - first[y]
				if ids[i] > 0 and fg < 4 and (gd[i] < 0 or fg < gd[i]):
					gd[i] = fg
					ga[i] = y + 100
	if kind == 2:
		mirror()
	var o := {"variant": v, "moss": 3, "cracks": 2, "moss_y0": 12, "under": true}
	var rm := {"b": true}
	if kind == 0:
		rm["el"] = true
	elif kind == 2:
		rm["er"] = true
	o["rim"] = rm
	finish(o)


func build_ledge() -> void:
	start_sheet("ledge", 64, 48, 3, 1)
	build_ledge_tile(0, 3)
	put_frame("left", "static")
	build_ledge_tile(1, 5)
	put_frame("mid", "static")
	build_ledge_tile(2, 7)
	put_frame("right", "static")
	end_sheet(0, false, [32, 5])


# ---------------------------------------------------------------- crumble
func crumble_slab(stage: int) -> void:
	new_tile(128, 32)
	var top := PackedInt32Array()
	top.resize(128)
	var bot := PackedInt32Array()
	bot.resize(128)
	var tprof: Array = [9, 7, 5, 4, 3]
	for x in range(128):
		top[x] = 3 + (1 if pc(x / 5, 2, 81) < 25 else 0)
		bot[x] = 22 + hh(x / 4, 3, 82) % 4
	for k in range(5):
		top[3 + k] = tprof[k]
		top[124 - k] = tprof[k]
		bot[3 + k] = 22 - (4 - k)
		bot[124 - k] = 22 - (4 - k)
	var seg_on := false
	var seg_end := 0
	for x in range(3, 125):
		if x >= seg_end:
			seg_end = x + 6 + hh(x, 4, 83) % 9
			seg_on = pc(x, 5, 84) < 42
		for y in range(32):
			if y >= top[x] and y < bot[x]:
				var i: int = y * 128 + x
				ids[i] = 1
				ga[i] = x
				gd[i] = (y - top[x]) if seg_on else -1
	fill({"variant": 71, "cofs": 1, "wper": 128, "under": true, "bevel": true})
	deco({"variant": 71, "moss": 5, "moss_y0": 9, "cracks": 2 if stage == 0 else 9, "crack_len": 6 if stage == 0 else 12})
	if stage >= 1:
		for k in range(6):
			var cx := 10 + hh(k, 9, 85) % 108
			var cy := 5 + hh(k, 9, 86) % 6
			crack(cx, cy, 9 + hh(k, 9, 87) % 5, 200 + k, false)


func chunkify(n: int) -> void:
	var seeds: Array = []
	var disp: Array = []
	for i in range(n):
		seeds.append(Vector2(10.0 + float(i) * (108.0 / float(n - 1)) + float(hh(i, 7, 1) % 7 - 3), 8.0 + float(hh(i, 7, 2) % 8)))
		var dxv := int(round((float(i) - float(n - 1) / 2.0) * 1.3))
		disp.append(Vector2i(dxv, 1 + (hh(i, 7, 3) % 5) + (1 if i % 2 == 0 else 0)))
	var nids := PackedInt32Array()
	nids.resize(W * H)
	nids.fill(0)
	var ncl := PackedColorArray()
	ncl.resize(W * H)
	ncl.fill(Color(0, 0, 0, 0))
	for y in range(H):
		for x in range(W):
			var i: int = y * W + x
			if ids[i] <= 0:
				continue
			var best := 0
			var bd := 1.0e9
			for s in range(n):
				var dx: float = float(x) - seeds[s].x
				var dy: float = float(y) - seeds[s].y
				var d := dx * dx + dy * dy * 2.0 + float(hh(x, y, 9) % 60)
				if d < bd:
					bd = d
					best = s
			var nx: int = x + disp[best].x
			var ny: int = y + disp[best].y
			if nx >= 0 and ny >= 0 and nx < W and ny < H:
				nids[ny * W + nx] = best + 1
				ncl[ny * W + nx] = cl[i]
	ids = nids
	cl = ncl
	# loose pebbles
	for k in range(4):
		var px := 14 + hh(k, 8, 1) % 100
		var py := 27 + hh(k, 8, 2) % 2
		for dy in range(3):
			for dx in range(4):
				var j: int = (py + dy) * W + px + dx
				if py + dy < H and ids[j] == 0:
					ids[j] = 50 + k
					cl[j] = c("6b7d6e") if (dx + dy) % 2 == 0 else c("4a5d52")


func build_crumble() -> void:
	start_sheet("crumble", 128, 32, 3, 1)
	crumble_slab(0)
	rim({"rim": {"b": true, "el": false}})
	put_frame("whole", "static")
	crumble_slab(1)
	rim({"rim": {"b": true}})
	put_frame("cracked", "static")
	crumble_slab(2)
	chunkify(7)
	rim({"rim": {"b": true}})
	put_frame("falling_chunks", "static")
	end_sheet(0, false, [64, 3])


# ---------------------------------------------------------------- bridge
func build_bridge() -> void:
	start_sheet("bridge", 64, 48, 2, 1)
	# plank deck: rows 26..35 planks, 36..39 beam
	new_tile(64, 48)
	for y in range(26, 40):
		for x in range(64):
			var i: int = y * 64 + x
			ids[i] = 1
			var lx := x % 16
			var p := x / 16
			var ly := y - 26
			var tone := pc(p, 0, 71)
			var hi := "b08a50"
			var md := "8a6a3e"
			var lo := "5e4628"
			if tone < 30:
				hi = "8a6a3e"
				md = "5e4628"
				lo = "3e2a1a"
			var col: Color
			if y >= 36:
				col = c("3e2a1a") if y == 36 else c("5e4628")
				if y >= 37 and pc(x / 3, y, 72) < 28:
					col = c("3e2a1a")
				if (x >= 6 and x <= 8) or (x >= 38 and x <= 40):
					col = c("b08a50") if (x + y) % 2 == 0 else c("8a6a3e")
			elif lx == 0:
				col = c("3e2a1a")
			elif ly == 1:
				col = c(hi)
			elif ly >= 8:
				col = c(lo) if ly == 8 else c("3e2a1a")
			elif lx == 1:
				col = c(hi) if ly % 2 == 0 else c(md)
			else:
				col = c(md)
				var gr := pc(x / 6, ly, 73 + p)
				if gr < 22:
					col = c(lo)
				elif gr > 90:
					col = c(hi)
				if ly == 7:
					col = c(lo) if (x + ly) % 2 == 0 else c(md)
			if (lx == 4 or lx == 12) and ly == 2:
				col = c("8fa08f")
			if (lx == 4 or lx == 12) and ly == 3:
				col = c("4a5d52")
			cl[i] = col
	rim({"rim": {"t": true, "b": true, "l": false, "r": false, "eb": true}})
	put_frame("plank", "static")
	# rope rail: posts every 64 px + two ropes
	new_tile(64, 48)
	for y in range(3, 28):
		var xs := range(0, 5) if y > 5 else range(1, 4)
		for x in xs:
			var i: int = y * 64 + x
			ids[i] = 1
			var col := c("8a6a3e")
			if x == 1:
				col = c("b08a50")
			elif x == 3:
				col = c("5e4628")
			if y <= 5:
				col = c("b08a50") if x < 3 else c("8a6a3e")
			elif pc(x, y / 3, 74) < 15:
				col = c("5e4628")
			cl[i] = col
	for rope in range(2):
		var base := 9 if rope == 0 else 19
		var sag := 5.0 if rope == 0 else 3.0
		for x in range(5, 64):
			var yy: int = base + int(round(sag * sin(PI * (float(x) - 4.5) / 60.0)))
			for k in range(-1, 3):
				var i: int = (yy + k) * 64 + x
				ids[i] = 2
				if k == 0:
					cl[i] = c("b08a50") if (x + rope) % 4 != 0 else c("8a6a3e")
				elif k == 1:
					cl[i] = c("8a6a3e") if (x + rope) % 4 != 2 else c("5e4628")
				else:
					cl[i] = c("5e4628")
	for vx in [22, 40]:
		for y in range(12, 25):
			for dx in range(3):
				var i: int = y * 64 + vx + dx
				if ids[i] == 0:
					ids[i] = 2
					cl[i] = c("8a6a3e") if dx == 1 else c("5e4628")
	rim({"rim": {"t": true, "b": true, "l": true, "r": true, "side_ids": [1, 2]}})
	put_frame("rope_rail", "static")
	end_sheet(0, false, [32, 26])


# ---------------------------------------------------------------- rune platform
func build_rune_frame(level: int, f: int) -> void:
	new_tile(128, 32)
	var sw := 124
	var sh := 22
	var glyph := {}
	var gk := 0
	for gx in range(8):
		var gl := clampi(level + (hh(gx, f, 5) % 3 - 1), 1, 3)
		var gp: Array = GLYPHS[[0, 1, 2, 3, 2, 0, 3, 1][gx]]
		var ox := 15 + 14 * gx
		for yy in range(9):
			for xx in range(7):
				if gp[yy][xx] == "#":
					glyph[Vector2i(ox + xx, 13 + yy)] = gl
	var halo := {}
	for k in glyph:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = k + d
			if not glyph.has(q):
				halo[q] = maxi(halo.get(q, 0), glyph[k])
	for y in range(6, 28):
		for x in range(2, 126):
			var lx := x - 2
			var ly := y - 6
			var dxm := mini(lx, sw - 1 - lx)
			var dym := mini(ly, sh - 1 - ly)
			if dxm + dym < 2:
				continue
			var i: int = y * 128 + x
			ids[i] = 1
			var n := pc(x, y, 91)
			var col: Color
			if ly == 1:
				col = c("8fa08f") if n < 55 else c("6b7d6e")
			elif ly == 2:
				col = c("6b7d6e") if n < 60 else c("4a5d52")
			elif lx == 1:
				col = c("6b7d6e")
			elif sw - 1 - lx == 1:
				col = c("203329")
			elif ly >= sh - 2:
				col = c("14231f") if (x + y) % 2 == 0 else c("0b1512")
			elif ly == sh - 3:
				col = c("203329")
			elif lx >= 3 and lx <= sw - 4 and ly >= 3 and ly <= sh - 4:
				if ly == 3 or lx == 3:
					col = c("14231f")
				elif ly == sh - 4 or lx == sw - 4:
					col = c("4a5d52")
				elif ly >= 6 and ly <= 16:
					col = c("203329") if n >= 18 else c("14231f")
				else:
					col = c("2d4337")
					if n < 8:
						col = c("203329")
					elif n > 95:
						col = c("4a5d52")
			else:
				col = c("2d4337") if (x + y) % 3 != 0 else c("4a5d52")
			# inlay line along the panel top (y = 10)
			if ly == 4 and lx >= 8 and lx <= sw - 9:
				var seg := lx / 8
				var lit := pc(seg, f, 92) < 70
				if lit:
					col = c("45c7b3") if level >= 2 else c("1d7774")
					if level == 3 and lx % 8 == 3:
						col = c("a8f0e0")
				else:
					col = c("14231f")
			cl[i] = col
	# corner studs
	for sp in [Vector2i(7, 11), Vector2i(119, 11), Vector2i(7, 22), Vector2i(119, 22)]:
		cl[sp.y * 128 + sp.x] = c("8fa08f")
		cl[sp.y * 128 + sp.x + 1] = c("6b7d6e")
		cl[(sp.y + 1) * 128 + sp.x] = c("6b7d6e")
		cl[(sp.y + 1) * 128 + sp.x + 1] = c("4a5d52")
	rim({"rim": {"b": true}})
	# runes (drawn after the rim so glow stays inside the slab)
	for q in halo:
		var lv: int = halo[q]
		var j: int = q.y * 128 + q.x
		if ids[j] > 0 and not glyph.has(q):
			if lv == 1:
				if q.x > 0 and glyph.has(Vector2i(q.x - 1, q.y)) or glyph.has(Vector2i(q.x, q.y - 1)):
					cl[j] = c("1d7774")
			elif lv == 2:
				cl[j] = c("1d7774")
			else:
				cl[j] = c("45c7b3") if (q.x + q.y) % 2 == 0 else c("1d7774")
	for k in glyph:
		var lv: int = glyph[k]
		var j: int = k.y * 128 + k.x
		if lv == 1:
			cl[j] = c("45c7b3")
		elif lv == 2:
			cl[j] = c("a8f0e0") if (k.x + k.y) % 2 == 0 else c("45c7b3")
		else:
			cl[j] = c("a8f0e0")
	# motes above the slab
	for m in range(4):
		var mx := 8 + hh(m, f, 9) % 110
		var my := hh(m, f, 10) % 5
		var j: int = my * 128 + mx
		ids[j] = 1
		cl[j] = c("a8f0e0") if (level >= 2 and m % 2 == 0) else c("45c7b3")


func build_rune() -> void:
	start_sheet("rune_platform", 128, 32, 4, 1)
	var levels := [1, 2, 3, 2]
	for f in range(4):
		build_rune_frame(levels[f], f)
		put_frame("glow_%d" % f, "glow")
	end_sheet(5, true, [64, 6])


# ---------------------------------------------------------------- oneway
func build_oneway() -> void:
	start_sheet("oneway", 64, 16, 1, 1)
	new_tile(64, 16)
	for y in range(3, 11):
		for x in range(64):
			var i: int = y * 64 + x
			ids[i] = 1
			var lx := x % 32
			var ly := y - 3
			var col: Color
			if lx == 0:
				col = c("3e2a1a")
			elif ly == 1:
				col = c("b08a50")
			elif ly == 6:
				col = c("5e4628")
			elif ly == 7 or ly == 0:
				col = c("3e2a1a")
			elif lx == 1:
				col = c("b08a50") if ly % 2 == 0 else c("8a6a3e")
			else:
				col = c("8a6a3e")
				var gr := pc(x / 5, ly, 75)
				if gr < 24:
					col = c("5e4628")
				elif gr > 88:
					col = c("b08a50")
			if (lx == 4 or lx == 27) and ly == 3:
				col = c("8fa08f")
			cl[i] = col
	for bx in [14, 46]:
		for y in range(11, 15):
			for dx in range(3):
				var i: int = y * 64 + bx + dx
				ids[i] = 1
				cl[i] = c("6b7d6e") if dx == 1 else c("4a5d52")
	rim({"rim": {"t": true, "b": true, "l": true, "r": true}})
	put_frame("plank", "static")
	end_sheet(0, false, [32, 3])


# ---------------------------------------------------------------- preview
func text(im: Image, x: int, y: int, s: String, sc: int, col: Color) -> void:
	var cx := x
	for ch in s.to_upper():
		var g: String = FONT.get(ch, "")
		if g != "":
			for i in range(15):
				if g[i] == "1":
					for dy in range(sc):
						for dx in range(sc):
							im.set_pixel(cx + (i % 3) * sc + dx, y + (i / 3) * sc + dy, col)
		cx += 4 * sc


func blit_scaled(im: Image, src: Image, sx: int, sy: int, sw: int, sh: int, dx: int, dy: int, sc: int) -> void:
	for y in range(sh):
		for x in range(sw):
			var px := src.get_pixel(sx + x, sy + y)
			if px.a > 0.5:
				for j in range(sc):
					for i in range(sc):
						im.set_pixel(dx + x * sc + i, dy + y * sc + j, px)


func frame_img(nm: String, idx: int) -> Array:
	var s: Dictionary = sheets[nm]
	var cols: int = s["img"].get_width() / s["cw"]
	return [s["img"], (idx % cols) * s["cw"], (idx / cols) * s["ch"], s["cw"], s["ch"]]


func rect_outline(im: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for i in range(w):
		im.set_pixel(x + i, y, col)
		im.set_pixel(x + i, y + h - 1, col)
	for j in range(h):
		im.set_pixel(x, y + j, col)
		im.set_pixel(x + w - 1, y + j, col)


func make_preview() -> void:
	var S := 3
	var im := Image.create(1900, 2300, false, Image.FORMAT_RGBA8)
	im.fill(c("1c2f17"))
	var y := 10
	for nm in sheet_order:
		var s: Dictionary = sheets[nm]
		text(im, 12, y, "%s  CELL %dX%d  FRAMES %d" % [nm, s["cw"], s["ch"], s["frames"].size()], 2, c("c9ef8a"))
		y += 16
		for i in range(s["frames"].size()):
			var fx: int = 12 + i * (s["cw"] * S + 10)
			rect_outline(im, fx - 1, y - 1, s["cw"] * S + 2, s["ch"] * S + 2, c("4a5d52"))
			var fi := frame_img(nm, i)
			blit_scaled(im, fi[0], fi[1], fi[2], fi[3], fi[4], fx, y, S)
			text(im, fx, y + s["ch"] * S + 4, "%d %s" % [i, s["frames"][i]["name"]], 2, c("b4c2ae"))
		y += s["ch"] * S + 26
	# seam test row: caps and mids in a mixed order
	text(im, 12, y, "SEAM TEST  LIP", 2, c("ffd15c"))
	y += 16
	var order := [[0, "ground_lip"], [1, "ground_lip"], [3, "ground_lip"], [2, "ground_lip"], [1, "ground_lip"], [2, "ground_lip"], [3, "ground_lip"], [4, "ground_lip"]]
	for i in range(order.size()):
		var fi := frame_img(order[i][1], order[i][0])
		blit_scaled(im, fi[0], fi[1], fi[2], fi[3], fi[4], 12 + i * 192, y, S)
	y += 32 * S + 6
	var order2 := [[5, "ground_lip"], [1, "ground_lip"], [2, "ground_lip"], [3, "ground_lip"], [7, "ground_lip"], [8, "ground_lip"], [6, "ground_lip"]]
	for i in range(order2.size()):
		var fi := frame_img(order2[i][1], order2[i][0])
		blit_scaled(im, fi[0], fi[1], fi[2], fi[3], fi[4], 12 + i * 192, y, S)
	y += 32 * S + 6
	# earth tiled 6 x 2, directly under lip mids
	text(im, 12, y, "SEAM TEST  EARTH 6X2", 2, c("ffd15c"))
	y += 16
	for r in range(2):
		for i in range(6):
			var fi := frame_img("earth", [0, 1, 2, 1, 2, 0][(i + r * 2) % 6])
			blit_scaled(im, fi[0], fi[1], fi[2], fi[3], fi[4], 12 + i * 192, y + r * 192, S)
	y += 192 * 2 + 6
	text(im, 12, y, "SEAM TEST  LEDGE  BRIDGE  ONEWAY", 2, c("ffd15c"))
	y += 16
	for i in range(5):
		var k: int = [0, 1, 1, 1, 2][i]
		var fi := frame_img("ledge", k)
		blit_scaled(im, fi[0], fi[1], fi[2], fi[3], fi[4], 12 + i * 192, y, S)
	var bx := 12 + 5 * 192 + 20
	for i in range(3):
		var fp := frame_img("bridge", 0)
		blit_scaled(im, fp[0], fp[1], fp[2], fp[3], fp[4], bx + i * 192, y, S)
		var fr := frame_img("bridge", 1)
		blit_scaled(im, fr[0], fr[1], fr[2], fr[3], fr[4], bx + i * 192, y, S)
	y += 48 * S + 6
	for i in range(4):
		var fo := frame_img("oneway", 0)
		blit_scaled(im, fo[0], fo[1], fo[2], fo[3], fo[4], 12 + i * 192, y, S)
	y += 16 * S + 12
	im.get_region(Rect2i(0, 0, 1900, mini(y, 2300))).save_png(ProjectSettings.globalize_path(OUT + "_preview.png"))
