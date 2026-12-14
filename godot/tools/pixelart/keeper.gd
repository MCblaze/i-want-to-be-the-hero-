extends SceneTree
# Deterministic concept generator: the Keeper (friendly guide NPC by the spring pool), three options.
#   keeper_a_tortoise (round mossy tortoise gardener, leaf hat, tiny watering can)
#   keeper_b_frog     (wise old frog, big leaf hat, walking stick)
#   keeper_c_sprite   (tiny leaf-winged garden sprite hovering with a lantern-bud)
# Each sheet: cell 64x64, 4 columns x 2 rows: idle x4 (breathing / blink) then talk x4 (mouth / hands). Facing right (engine flips).
# Pivot [32,62] (feet / ground contact). Run: Godot --headless --path godot --script res://tools/pixelart/keeper.gd
# Output: res://assets/pixelart/concepts2/keeper_{a_tortoise,b_frog,c_sprite}.png + .json and _preview_keepers.png
# When ONE option is chosen it is copied to res://assets/pixelart/props/keeper.png + keeper.json (same layout, clips idle/talk).
# Provenance: authored procedurally, no external source; rights UNKNOWN. Palette only, hard alpha, 1 px 0a0f0d outline, light upper left.

const Kit := preload("res://tools/pixelart/pxkit.gd")
const DIR := "res://assets/pixelart/concepts2/"
const GRN := ["1f4a2c", "2f6b3a", "3f8a40", "6fa044"]
const GT := [0.30, 0.50, 0.72]
const SKIN := ["5e4628", "8a6a3e", "b08a50"]
const SKT := [0.34, 0.62]
const HAT := ["2f6b3a", "52803a", "6fa044", "a6dc6c"]
const STONE := ["4a5d52", "6b7d6e", "8fa08f", "b4c2ae"]

var K = Kit.new()
var sheets: Array = []

func part(i: int, fn: Callable, outline: bool = true) -> void:
	var L := {}
	fn.call(L)
	K.stamp(L, i, outline)

func vein(L: Dictionary, a: Vector2, b: Vector2, col: String) -> void:
	for t in range(0, 21):
		var p := a.lerp(b, float(t) / 20.0)
		var key := Vector2i(roundi(p.x), roundi(p.y))
		if L.has(key):
			L[key] = K.c(col)

# keep only pixels of `m` that are in `L`'s set (clip helper)
func clip_y(L: Dictionary, ymax: int) -> void:
	for k in L.keys():
		if k.y > ymax:
			L.erase(k)

# ======================================================================= A: tortoise
func tortoise(i: int, k: int) -> void:
	var talk := k >= 4
	var kk := k % 4
	var dy: int = [0, -1, -1, 0][kk] if not talk else [0, -1, 0, -1][kk]
	var blink := (not talk and kk == 3) or (talk and kk == 2)
	var mouth: int = 0 if not talk else [1, 2, 1, 0][kk]
	var can: int = 0 if not talk else [0, 1, 1, 0][kk]
	var hatd: int = 0 if not talk else [0, 0, 1, 0][kk]
	if not talk and kk == 2:
		hatd = 1
	# tail and back leg
	part(i, func(L):
		K.ell(L, 15.0, 57.0, 5.5, 4.8, SKIN, SKT)
		K.rect(L, 10, 59, 10, 3, "8a6a3e")
		K.rect(L, 10, 59, 10, 1, "b08a50")
		for x in [11, 14, 17]:
			K.put(L, x, 61, "5e4628")
		K.rect(L, 7, 54, 4, 3, "8a6a3e")
		K.put(L, 7, 54, "b08a50"))
	# shell
	part(i, func(L):
		K.ell(L, 27.0, 53.0 + dy, 19.0, 18.0, GRN, GT, 0.04)
		clip_y(L, 52 + dy)
		var ox := 27
		var oy := 43 + dy
		# scutes: central hexagon and seams to the rim
		var hv := [Vector2(21, 43), Vector2(24, 37.5), Vector2(30, 37.5), Vector2(33, 43), Vector2(30, 48.5), Vector2(24, 48.5)]
		for q in range(6):
			var a: Vector2 = hv[q]
			var b: Vector2 = hv[(q + 1) % 6]
			K.line(L, roundi(a.x), roundi(a.y) + dy, roundi(b.x), roundi(b.y) + dy, "1f4a2c")
		K.line(L, 21, 43 + dy, 11, 46 + dy, "1f4a2c")
		K.line(L, 24, 38 + dy, 19, 33 + dy, "1f4a2c")
		K.line(L, 30, 38 + dy, 35, 34 + dy, "1f4a2c")
		K.line(L, 33, 43 + dy, 43, 46 + dy, "1f4a2c")
		K.line(L, 24, 48 + dy, 19, 52 + dy, "1f4a2c")
		K.line(L, 30, 48 + dy, 35, 52 + dy, "1f4a2c")
		# scute highlights (upper-left rim of the hexagon plates)
		K.line(L, 22, 42 + dy, 24, 39 + dy, "86bb52")
		K.line(L, 25, 38 + dy, 29, 38 + dy, "86bb52")
		# moss tufts
		for p in [[17, 37], [18, 36], [19, 36], [20, 37], [18, 37], [19, 37], [31, 35], [32, 35], [33, 36], [32, 36], [37, 40], [38, 41], [14, 44], [15, 43]]:
			K.put(L, p[0], p[1] + dy, "a6dc6c" if (p[0] + p[1]) % 3 == 0 else "86bb52")
		K.put(L, 19, 35 + dy, "c9ef8a")
		K.put(L, 32, 34 + dy, "c9ef8a")
		# sprout on the shell
		K.line(L, 27, 36 + dy, 27, 31 + dy, "2f6b3a")
		K.rect(L, 28, 29 + dy, 4, 3, "6fa044")
		K.rect(L, 23, 30 + dy, 4, 3, "86bb52")
		K.put(L, 28, 29 + dy, "c9ef8a")
		K.put(L, 23, 30 + dy, "c9ef8a"))
	# plastron strip
	part(i, func(L):
		K.rect(L, 9, 52 + dy, 37, 1, "b08a50")
		K.rect(L, 9, 53 + dy, 37, 2, "8a6a3e")
		K.rect(L, 10, 55 + dy, 35, 1, "5e4628"), false)
	# front leg
	part(i, func(L):
		K.ell(L, 40.0, 57.0, 5.2, 4.8, SKIN, SKT)
		K.rect(L, 35, 59, 10, 3, "8a6a3e")
		K.rect(L, 35, 59, 10, 1, "b08a50")
		for x in [37, 40, 43]:
			K.put(L, x, 61, "5e4628"))
	# neck, head
	part(i, func(L):
		K.rect(L, 41, 44 + dy, 6, 8, "8a6a3e")
		K.ell(L, 49.0, 44.0 + dy, 8.0, 7.2, SKIN, SKT, 0.06)
		K.ell(L, 56.0, 47.0 + dy, 4.4, 3.4, SKIN, SKT, 0.04)
		K.put(L, 59, 46 + dy, "5e4628")
		# cheek blush
		K.put(L, 52, 47 + dy, "b08a50")
		# deadpan googly eye
		var lid := 1
		if blink:
			lid = 5
		K.eye(L, 50, 40 + dy, 5, 1, 0, lid, "8a6a3e")
		# eyebrow
		if not blink:
			K.rect(L, 50, 38 + dy - (1 if (mouth == 2) else 0), 5, 1, "5e4628")
		# mouth
		if mouth == 0:
			K.line(L, 53, 49 + dy, 58, 49 + dy, "5e4628")
			K.put(L, 59, 48 + dy, "5e4628")
		elif mouth == 1:
			K.rect(L, 54, 49 + dy, 5, 2, "3a2f33")
			K.put(L, 55, 50 + dy, "ff5a6e")
		else:
			K.rect(L, 54, 49 + dy, 5, 3, "3a2f33")
			K.rect(L, 55, 51 + dy, 3, 1, "ff5a6e"))
	# leaf hat: big leaf lying across the head, tip drooping right
	part(i, func(L):
		var cov := K.leaf(L, Vector2(38.0, 34.0 + dy + hatd), 82.0, 25.0, 5.0, HAT, [0.30, 0.52, 0.74])
		vein(L, Vector2(39, 33.5 + dy + hatd), Vector2(62, 30.0 + dy + hatd), "2f6b3a")
		K.put(L, 37, 35 + dy + hatd, "52803a")
		K.put(L, 36, 36 + dy + hatd, "2f6b3a"))
	# arm and watering can
	part(i, func(L):
		var tilt := can
		K.line2(L, 44, 54, 51, 56 - tilt, "8a6a3e")
		K.rect(L, 44, 53, 2, 3, "b08a50")
		# can body 8x7
		var by := 54 - tilt
		for y in range(7):
			for x in range(8):
				var col := "6b7d6e"
				if x == 0 or y == 0:
					col = "b4c2ae"
				elif x == 1:
					col = "8fa08f"
				elif x >= 6 or y >= 5:
					col = "4a5d52"
				K.put(L, 53 + x, by + y, col)
		# handle (left) and spout (right, up; tipped when pouring)
		K.line(L, 51, by + 1, 51, by + 5, "6b7d6e")
		K.put(L, 52, by + 1, "8fa08f")
		if tilt == 0:
			K.line2(L, 61, by + 4, 63, by + 1, "8fa08f")
		else:
			K.line2(L, 61, by + 3, 63, by + 5, "8fa08f"))
	if can == 1:
		var D := {}
		for p in [[62, 59], [63, 60], [61, 61], [63, 61]]:
			K.put(D, p[0], p[1], "45c7b3")
		K.put(D, 62, 58, "a8f0e0")
		K.stamp(D, i, false)

# ======================================================================= B: frog
func frog(i: int, k: int) -> void:
	var talk := k >= 4
	var kk := k % 4
	var dy: int = [0, -1, -1, 0][kk] if not talk else [0, 0, -1, 0][kk]
	var blink := (not talk and kk == 3) or (talk and kk == 1)
	var mouth: int = 0 if not talk else [1, 2, 1, 0][kk]
	var wave: int = 0 if not talk else [0, 1, 2, 1][kk]
	var brow: int = 1 if (talk and (kk == 1 or kk == 2)) else 0
	# hind leg and foot
	part(i, func(L):
		K.ell(L, 21.0, 55.0, 8.0, 5.8, GRN, GT)
		K.rect(L, 9, 59, 17, 3, "3f8a40")
		K.rect(L, 9, 59, 17, 1, "6fa044")
		for x in [9, 13, 17, 21]:
			K.rect(L, x, 61, 2, 1, "2f6b3a"))
	# body
	part(i, func(L):
		K.ell(L, 31.0, 46.0 + dy, 13.5, 14.0, GRN, GT, 0.03)
		clip_y(L, 59)
		K.ell(L, 35.0, 49.0 + dy, 7.4, 9.5, ["6fa044", "86bb52", "a6dc6c", "c9ef8a"], [0.34, 0.58, 0.80], 0.05)
		# belly seams
		for y in [47, 51, 55]:
			K.line(L, 31, y + dy, 38, y + dy, "86bb52"), true)
	# far arm (raised in talk), in front of the body on the left
	part(i, func(L):
		if wave > 0:
			K.line2(L, 21, 47 + dy, 16, 42 - wave, "3f8a40")
			K.ell(L, 14.5, 41.0 - wave, 3.2, 3.0, GRN, GT)
			for p in [[12, 38], [14, 37], [16, 38]]:
				K.put(L, p[0], p[1] - wave, "3f8a40"))
	# front foot at the stick
	part(i, func(L):
		K.ell(L, 44.0, 58.5, 4.0, 3.0, GRN, GT)
		K.rect(L, 40, 59, 9, 3, "3f8a40")
		K.rect(L, 40, 59, 9, 1, "6fa044")
		for x in [41, 44, 47]:
			K.rect(L, x, 61, 2, 1, "2f6b3a"))
	# head
	part(i, func(L):
		K.ell(L, 35.0, 31.0 + dy, 11.5, 8.0, GRN, GT, 0.05)
		# eye bumps
		K.ell(L, 29.5, 27.5 + dy, 5.0, 4.8, GRN, GT, 0.05)
		K.ell(L, 41.0, 27.5 + dy, 5.0, 4.8, GRN, GT, 0.05)
		K.ell(L, 35.0, 33.0 + dy, 10.0, 4.5, ["6fa044", "86bb52", "a6dc6c"], [0.4, 0.7], 0.1)
		var lid := 1
		if blink:
			lid = 5
		K.eye(L, 27, 25 + dy, 5, 1, 0, lid, "2f6b3a")
		K.eye(L, 38, 25 + dy, 5, 1, 0, lid, "2f6b3a")
		# bushy white brows
		var by := 23 + dy - brow
		for q in range(5):
			K.put(L, 26 + q, by + (1 if q == 0 else 0), "ffffff" if q % 2 == 0 else "b4c2ae")
			K.put(L, 37 + q, by + (1 if q == 0 else 0), "ffffff" if q % 2 == 0 else "b4c2ae")
		K.put(L, 25, by + 2, "b4c2ae")
		K.put(L, 43, by + 2, "b4c2ae")
		# nostrils
		K.put(L, 44, 29 + dy, "2f6b3a")
		# wide mouth
		if mouth == 0:
			K.line(L, 27, 35 + dy, 43, 35 + dy, "1f4a2c")
			K.put(L, 44, 34 + dy, "1f4a2c")
			K.put(L, 26, 34 + dy, "1f4a2c")
		else:
			var h := 1 if mouth == 1 else 3
			K.line(L, 27, 34 + dy, 44, 34 + dy, "1f4a2c")
			K.rect(L, 28, 35 + dy, 16, h, "3a2f33")
			K.rect(L, 31, 35 + dy + h - 1, 8, 1, "ff5a6e")
			K.line(L, 28, 35 + dy + h, 43, 35 + dy + h, "1f4a2c")
		# long white whiskers drooping from the cheek
		K.line(L, 45, 36 + dy, 47, 39 + dy, "b4c2ae")
		K.line(L, 47, 39 + dy, 47, 43 + dy, "b4c2ae"))
	# near arm and walking stick
	part(i, func(L):
		K.rect(L, 53, 28, 2, 34, "8a6a3e")
		K.rect(L, 53, 28, 1, 34, "b08a50")
		K.ell(L, 54.0, 27.0, 3.2, 3.0, ["5e4628", "8a6a3e", "b08a50", "b08a50"], [0.3, 0.55, 0.8])
		K.rect(L, 53, 56, 3, 1, "5e4628")
		K.line2(L, 40, 45 + dy, 51, 44, "3f8a40")
		K.ell(L, 53.0, 44.0, 3.4, 3.0, GRN, GT)
		K.rect(L, 52, 43, 2, 4, "6fa044"))
	# leaf hat (broad, drooping)
	part(i, func(L):
		K.leaf(L, Vector2(13.0, 21.0 + dy), 80.0, 42.0, 6.0, HAT, [0.28, 0.5, 0.72], 0.0, 0.85)
		vein(L, Vector2(14, 20.5 + dy), Vector2(54, 14.5 + dy), "2f6b3a")
		K.put(L, 12, 22 + dy, "2f6b3a"))

# ======================================================================= C: sprite
func sprite(i: int, k: int) -> void:
	var talk := k >= 4
	var kk := k % 4
	var dy: int = [0, -1, -2, -1][kk] if not talk else [-1, -2, -1, 0][kk]
	var flap: float = [0.0, 10.0, 0.0, -10.0][kk] if not talk else [0.0, 14.0, 0.0, -14.0][kk]
	var blink := (not talk and kk == 3) or (talk and kk == 0)
	var mouth: int = 0 if not talk else [1, 2, 1, 0][kk]
	var armlift: int = 0 if not talk else [0, 1, 2, 1][kk]
	var sway: int = [0, 0, 1, 1][kk] if not talk else [0, 1, 0, -1][kk]
	# ground shadow
	var sh := {}
	K.ell(sh, 31.0, 60.0, 8.0 + float(-dy), 2.0, ["14231f", "14231f", "14231f"], [0.4, 0.7])
	K.stamp(sh, i, false)
	# wings (behind)
	part(i, func(L):
		var up := K.leaf(L, Vector2(28.0, 34.0 + dy), -58.0 - flap, 25.0, 7.5, ["52803a", "86bb52", "a6dc6c", "c9ef8a"], [0.32, 0.54, 0.76], 0.05)
		vein(L, Vector2(28, 33.5 + dy), Vector2(28.0 - 21.0 * sin(deg_to_rad(58.0 + flap)), 33.5 + dy - 21.0 * cos(deg_to_rad(58.0 + flap))), "52803a")
		var lo := K.leaf(L, Vector2(28.0, 37.0 + dy), -118.0 - flap * 0.6, 17.0, 5.0, ["52803a", "86bb52", "a6dc6c", "c9ef8a"], [0.32, 0.54, 0.76], -0.04))
	# legs
	part(i, func(L):
		K.rect(L, 29, 46 + dy, 2, 7, "45c7b3")
		K.rect(L, 33, 46 + dy, 2, 6, "1d7774")
		K.rect(L, 28, 52 + dy, 4, 2, "6fa044")
		K.rect(L, 33, 51 + dy, 4, 2, "3f8a40"))
	# body: leaf dress
	part(i, func(L):
		K.leaf(L, Vector2(32.0, 47.0 + dy), 0.0, 14.0, 6.2, GRN, GT, 0.04, 0.7)
		K.line(L, 28, 45 + dy, 36, 45 + dy, "1f4a2c")
		vein(L, Vector2(32, 46.5 + dy), Vector2(32, 34.5 + dy), "2f6b3a")
		# arm toward the lantern
		K.line2(L, 36, 40 + dy, 41, 38 + dy - armlift, "45c7b3")
		K.rect(L, 41, 36 + dy - armlift, 3, 3, "a8f0e0"))
	# head
	part(i, func(L):
		K.ell(L, 33.0, 27.0 + dy, 9.0, 8.4, ["1d7774", "45c7b3", "a8f0e0"], [0.36, 0.64], 0.08)
		var lid := 1
		if blink:
			lid = 4
		K.eye(L, 31, 24 + dy, 4, 1, 0, lid, "45c7b3")
		K.eye(L, 37, 24 + dy, 4, 1, 0, lid, "45c7b3")
		if mouth == 0:
			K.put(L, 37, 31 + dy, "1d7774")
			K.put(L, 38, 31 + dy, "1d7774")
		elif mouth == 1:
			K.rect(L, 37, 30 + dy, 2, 2, "3a2f33")
		else:
			K.rect(L, 36, 30 + dy, 3, 3, "3a2f33")
			K.put(L, 37, 32 + dy, "ff5a6e")
		# cheek
		K.put(L, 35, 30 + dy, "ff9ec4")
		# leaf hair tuft
		K.leaf(L, Vector2(30.0, 21.0 + dy), -28.0, 9.0, 2.6, HAT, [0.3, 0.52, 0.74])
		K.leaf(L, Vector2(33.0, 20.0 + dy), 8.0, 10.0, 2.8, HAT, [0.3, 0.52, 0.74])
		K.leaf(L, Vector2(35.0, 21.0 + dy), 48.0, 8.0, 2.4, HAT, [0.3, 0.52, 0.74]))
	# lantern-bud on a stalk
	part(i, func(L):
		K.line(L, 43, 36 + dy - armlift, 45 + sway, 24 + dy, "2f6b3a")
		K.line(L, 44, 36 + dy - armlift, 46 + sway, 24 + dy, "3f8a40")
		# cup leaves
		K.leaf(L, Vector2(45.5 + sway, 25.0 + dy), -64.0, 6.0, 2.2, GRN, GT)
		K.leaf(L, Vector2(45.5 + sway, 25.0 + dy), 64.0, 6.0, 2.2, GRN, GT)
		# bud
		K.ell(L, 45.5 + sway, 18.5 + dy, 4.4, 5.6, ["c98a2e", "ffd15c", "fff0a5", "fff0a5"], [0.28, 0.5, 0.74], 0.1)
		K.put(L, 44 + sway, 17 + dy, "ffffff")
		K.put(L, 44 + sway, 18 + dy, "ffffff")
		K.put(L, 45 + sway, 18 + dy, "fff0a5")
		# petal seams of the bud
		K.line(L, 46 + sway, 20 + dy, 46 + sway, 23 + dy, "c98a2e")
		K.put(L, 43 + sway, 21 + dy, "c98a2e")
		K.put(L, 48 + sway, 21 + dy, "c98a2e")
		K.put(L, 46 + sway, 14 + dy, "ff9ec4"))

# ======================================================================= driver
func make(name: String, fn: Callable, label: String) -> void:
	K.setup(64, 64, 4, 2)
	for k in range(8):
		fn.call(k, k)
	K.save_sheet(DIR + name, [["idle", 4, 6, true], ["talk", 4, 8, true]], [32, 62])
	sheets.append(K.S.duplicate())

func _init() -> void:
	make("keeper_a_tortoise", Callable(self, "tortoise_f"), "a")
	make("keeper_b_frog", Callable(self, "frog_f"), "b")
	make("keeper_c_sprite", Callable(self, "sprite_f"), "c")
	var cw := [64, 64, 64]
	K.preview(DIR + "_preview_keepers.png", sheets, cw, cw, [4, 4, 4], [8, 8, 8], 3)
	quit()

func tortoise_f(a: int, b: int) -> void:
	tortoise(a, b)

func frog_f(a: int, b: int) -> void:
	frog(a, b)

func sprite_f(a: int, b: int) -> void:
	sprite(a, b)
