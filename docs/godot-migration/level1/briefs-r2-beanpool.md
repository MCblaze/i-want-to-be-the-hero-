# Image-generation briefs: bean-planting mechanic (art direction only)

Shared style for all three sheets: 2D pixel art, hard-edged, no anti-aliasing, no soft glow or blur, flat transparent background, one-pixel near-black green outline (#0a0f0d) around every prop, light from the upper left with shadows to the lower right. Limited palette of about 38 colours: warm leaf greens, gold, teal, mossy stone greys, deep forest darks. Mood: sunlit overgrown forest ruins, friendly and readable at small size. Original design; no existing characters, logos or franchises. Deliver as a PNG sprite sheet on a strict grid, frames left to right then top to bottom, no padding, unused cells fully transparent.

## 1. Sky bean (collectible)
- Grid: 4 frames, each cell 32x32 px, one row. Frame names spin_1..spin_4. Loop; last frame must differ from the first and lead back into it.
- Subject: a single glossy bean, teal body (deep teal shadow, mid teal, pale aqua highlight) with a gold seam band and a gold cap, topped by a tiny two-leaf curl sprout. About 16 px wide by 22 px tall, slightly tilted, kidney-shaped.
- Animation: a turn around its long axis. Quarter-turn steps: seam facing front, seam at the right edge, back (no seam), seam at the left edge. One small gold sparkle (plus-shaped) drifting around it per frame.
- Must read clearly as a seed/bean, not a gem: organic rounded silhouette, no facets. Avoid a diamond or crystal look.

## 2. Spring pool (planting spot)
- Grid: 6 frames, each cell 128x48 px, one row. Names ripple_1..ripple_4 (looping idle), splash_1, splash_2 (one-shot planting reaction).
- Subject: a shallow round stone basin seen from a slightly raised side view (elliptical top, stone wall visible at the front, about 8 px tall). Moss-covered rim stones with visible joints, a few grass tufts. Water inside is teal with a darker shadow band under the back rim and lighter aqua toward the front, ordered dither for the gradient.
- ripple_1..4: two elliptical concentric rings expanding gently from the centre and half a cycle apart; rings pale aqua, fading to mid teal as they widen; a couple of white glints. Seamless loop, last frame differs from the first.
- splash_1: a small teal-and-gold bean dropping into the centre with a ring of small droplets rising around it.
- splash_2: bean gone, a short water column and crown of droplets, wider rings, a few gold sparkle pixels (growth magic) rising.
- The water centre (about x 64, y 25) is where a plant will grow out; keep it clear.

## 3. Beanstalk segment (climbable, tiling)
- Grid: 4 columns x 2 rows, each cell 96x96 px. Names stage_1..stage_4 (row 1), sway_1..sway_4 (row 2). Row 2 loops.
- Subject: one vertical segment of a thick, twisting bean vine, about 10 px wide, in layered greens (light centre highlight, darker edges, diagonal twist bands every 16 px). The stem enters at bottom centre and exits at top centre on the same columns so segments stack seamlessly; keep the top and bottom 4 rows free of decoration. Shading must be left-right symmetric so a horizontally flipped copy still joins.
- Growth stages: 1 sprout with two seed leaves; 2 taller stem ending in a curled fiddlehead with a leaf pair; 3 full-height stem with small leaves and a hanging teal bean pod, a folded leaf bud where the platform will open; 4 full-grown.
- Platform leaf (stage_4 and sway frames): one broad flat leaf growing from the right side at a fixed height (top surface at y 58), exactly 48 px wide (x 43..90), perfectly flat and level on top with a bright light-green top edge, tapering underside with a scalloped edge, a pale central vein and a few gold dew dots. A character must be able to stand on the top edge.
- Extras on the full segment: two small decorative side leaves on the left and right near the top, a small curling tendril, a hanging teal pod with gold seam, occasional gold sparkle.
- sway_1..4: a gentle wind sway of the stem (up to about 2 px sideways in the middle, none at the ends) plus small movements of decorative leaves, pod and tendril; the platform leaf top edge never moves.
