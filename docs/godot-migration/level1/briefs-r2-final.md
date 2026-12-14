# Round 2 final-art briefs (art direction only)

Status: PROPOSED. These briefs are written to be pasted into an image-generation or hand-drawing workflow. They contain no game, character or brand names and no project details. Output must still pass `tools/validate-sheet.cjs` (palette, hard alpha, cell multiples of 16) after clean-up; rights of any generated result are UNKNOWN until the Creative Director confirms.

## Shared style (include in every brief)

- Pixel art sprite sheet, transparent background, hard 1 px edges, no anti-aliasing, no blur, no glow, no gradients, no drop shadow, no text.
- Hard 1 px dark outline, colour `0a0f0d`, around every body part group; no outline on single-pixel sparkles.
- Light from the upper left, shadow to the lower right. Three to four tone steps per material, ordered dither only where a tone step needs softening.
- Chunky readable shapes, large head and eyes, short limbs, silhouette readable at 1x on a mid-green forest background.
- Style keyword: deadpan googly eyes. Eyes are white (`ffffff`), 4 to 5 px wide, with a 2x2 pupil in `0a0f0d` that can slide; upper lid half-closed in the skin tone for the unimpressed look; blink = flat dark line. Mouth tiny and flat when idle.
- Characters face right. Pivot at the feet (bottom centre). Frames laid out left to right, top to bottom, no padding, one pose per cell.
- Palette (38 colours, use only these):
  darks `0a0f0d 0b1512 14231f 1c2f17 203329 2d4337 3a2f33`; stone `4a5d52 6b7d6e 8fa08f b4c2ae`;
  greens `1f4a2c 2f6b3a 3f8a40 52803a 6fa044 86bb52 a6dc6c c9ef8a`; gold `8a5a1e c98a2e ffd15c fff0a5`;
  wood `3e2a1a 5e4628 8a6a3e b08a50`; pink `b5457a ff5a6e ff9ec4 ffe0ee`; teal `1d7774 45c7b3 a8f0e0`; purple `4a2f63 7a4f96 c9a8e0`; white `ffffff`.

## Brief 1: fruit-shell critter that hangs from a vine and drops

Sheet 96x96 cells, 4 columns x 4 rows, 16 frames, transparent. Clips in order: hang 4, tell 3, drop 2, rest 3, die 4. Pivot is the top centre of the vine attachment `[48, 0]` for hang, tell and drop; keep the vine knot on column 48 in all of them.

- Concept: a small goofy creature wearing a hard fruit shell like a helmet, hanging upside down by its tail from a thin vine, then dropping on whatever walks underneath. Cute, dumb, mildly menacing.
- Silhouette: a plump teardrop, shell at the top when hanging (the vine end), face and little arms at the bottom. About 44 px wide, 56 px tall hanging, so there is room above for 20 px of vine.
- Proportions: shell 55 per cent of the body, head half-hidden under the shell rim, eyes oversized (each 6 px) and set close together, stubby 3 px arms, two tiny feet that dangle, a curled tail wrapped round the vine knot.
- Colours: shell `a6dc6c` highlight, `6fa044` body, `3f8a40` shade, `1f4a2c` seams and a small `ffd15c` seed pattern; skin `ffe0ee` with `ff9ec4` cheeks and `b5457a` shade; vine `2f6b3a` with `3f8a40` highlight; eyes white with `0a0f0d` pupils.
- Frames:
  - hang 1 to 4: sways slowly on the vine, 2 px each way, eyes look left, then right, then blink on frame 3; tail knot fixed.
  - tell 1 to 3: eyes snap to the downward target and widen, shell lifts 2 px, arms spread, mouth a flat 3 px line then a small `ff5a6e` O; a few `fff0a5` sparkle ticks on frame 3.
  - drop 1: falling, stretched 4 px taller, arms up, eyes squeezed to dashes, vine tail trailing as a short loose wisp; drop 2: same but slightly more stretched, shell tilted.
  - rest 1 to 3: landed, squashed wide (10 px wider, 8 px shorter), dazed spiral pupils on frame 1, one wobble back to normal on frame 2, shrugging on frame 3; small `b4c2ae` dust puffs at the feet on frame 1.
  - die 1 to 4: hit flash (all `ffffff` + `ffe0ee`) on frame 1, shell cracks open and flies off on 2, creature spins small on 3, only a `fff0a5` and `ffd15c` star burst and two shell shards remain on frame 4.

## Brief 2: small shield critter that walks and tucks into a fruit shell

Sheet 96x96 cells, 4 columns x 4 rows, 14 frames. Clips in order: walk 6, guard 2, hurt 2, die 4. Pivot at the feet `[48, 90]`.

- Concept: a small goofy ground creature carrying a big fruit-shell shield on its back that it flips in front of itself to block. Round, waddling, slightly smug.
- Silhouette: wide low blob with a high domed shell on the back and a blunt snout facing right; about 56 px wide, 40 px tall. Nothing thinner than 3 px.
- Proportions: body one big ellipse, head 40 per cent of body width and pushed forward, ears as two tiny leaf nubs, four stubby legs of which two read at a time, tail a single curl. Eyes 6 px, close to the snout.
- Colours: body `b08a50` with `8a6a3e` shade and `ffe0ee` snout; shell `ffd15c` highlight, `c98a2e` body, `8a5a1e` shade with `5e4628` ribs; leaf ears `6fa044`; eyes white with `0a0f0d` pupils; blush `ff9ec4`.
- Frames:
  - walk 1 to 6: waddle cycle, body bobs 2 px, shell rocks, legs alternate in pairs, contact frames 1 and 4, passing frames 2 and 5, eyes fixed forward with one blink on frame 6.
  - guard 1: the shell swings over and covers the front half, only eyes and feet visible; guard 2: shell tight against the ground, a tiny `fff0a5` metal glint on the rim.
  - hurt 1: flash `ffffff` and `ffe0ee` body, eyes squeezed shut, shell knocked back 3 px; hurt 2: dazed, spiral pupils, wobble.
  - die 1 to 4: tips onto its back with shell sliding off on 1 and 2, legs kicking up on 3, tiny `ffd15c` and `ffffff` star burst on 4 with the shell lying empty beside it.

## Brief 3: the keeper options (three characters, one brief each, same format)

Sheet 64x64 cells, 4 columns x 2 rows, 8 frames: idle 4 then talk 4. Pivot `[32, 62]` (feet or ground contact). Character at most 52 px tall, 56 px wide, leaving at least 3 px of transparent margin. Calm, friendly, deadpan: the keeper never smiles broadly; the talk frames only move the mouth, the free hand and the hat or lantern.

### 3a. Tortoise gardener
- Silhouette: a low domed shell, 38 px wide and 18 px tall, small head poking out to the right under a big leaf hat, one stubby front flipper holding a tiny watering can.
- Proportions: shell 65 per cent of the width, head 14 px, can 8x7 px, leaf hat 25 px long, tilted so the tip rises to the right.
- Colours: shell `3f8a40` with `6fa044` highlight and `1f4a2c` scute lines, moss patches `86bb52` and `a6dc6c`, a small sprout `6fa044` on top; skin `b08a50` with `8a6a3e` and `5e4628` shade; plastron `8a6a3e`; leaf hat `a6dc6c` and `52803a` with a `2f6b3a` midrib; can `8fa08f` with `4a5d52` shade and `b4c2ae` rim; water drops `45c7b3` and `a8f0e0`.
- Frames: idle breathing (shell rises 1 px on frames 2 and 3), hat nods 1 px on frame 3, blink on frame 4; talk mouth opens 2 px then 3 px with a `ff5a6e` tongue, the can tips and drips on frames 2 and 3.

### 3b. Wise old frog
- Silhouette: pear shaped sitting frog, 36 px wide, 50 px tall including a broad leaf hat 42 px wide, a walking stick in the right hand taller than the frog's head.
- Proportions: head wide and flat, eyes bulging on top (each 5 px white, half-lidded), belly 50 per cent of the body, hind legs folded, a long thin whisker drooping from each cheek, bushy white brows.
- Colours: body `3f8a40`, highlight `6fa044`, shade `2f6b3a` and `1f4a2c`; belly `a6dc6c` and `c9ef8a`; hat `a6dc6c`, `6fa044`, `2f6b3a` midrib; brows and whiskers `ffffff` and `b4c2ae`; stick `8a6a3e` with `b08a50` highlight and a knob; mouth `3a2f33` with `ff5a6e` tongue.
- Frames: idle breathing (body rises 1 px on frames 2 and 3), blink on frame 4; talk mouth opens wide on frames 2 and 3, the left hand rises and waves, brows lift 1 px.

### 3c. Hovering leaf sprite
- Silhouette: a tiny round-headed spirit hovering in the air with two big leaf wings behind, a leafy tuft on the head, holding a long-stemmed glowing bud lantern to the upper right; a small oval ground shadow `14231f` under it.
- Proportions: head 18 px (large), body a short leaf-dress, legs 6 px dangling, wings 24 px long, lantern bud 9x11 px on a 14 px stem.
- Colours: skin `45c7b3` with `a8f0e0` highlight and `1d7774` shade; dress `3f8a40`, `2f6b3a`, `1f4a2c`; wings `c9ef8a`, `a6dc6c`, `86bb52` with `52803a` veins; hair leaves `6fa044` and `a6dc6c`; bud `ffd15c`, `fff0a5`, `c98a2e` seams with `ffffff` core and a `ff9ec4` tip; cheek `ff9ec4`.
- Frames: idle hover bob (0, -1, -2, -1 px) with wings flapping +/-10 degrees, blink on frame 4; talk mouth opens, the lantern arm lifts and the bud sways 1 px, wings flap wider.

## Layout note for the chosen keeper
When one option is chosen later, copy its sheet and manifest to `godot/assets/pixelart/props/keeper.png` and `keeper.json` (the file contents stay as generated; only the names change). Layout: cell 64x64, 4 columns x 2 rows, frame indices 0 to 3 = clip `idle` (6 fps, loop), 4 to 7 = clip `talk` (8 fps, loop), pivot `[32, 62]`. Loader can read `clips` for first and count, or use `names` with `idle_0..3` and `talk_0..3`. The art faces right; the engine flips it.
