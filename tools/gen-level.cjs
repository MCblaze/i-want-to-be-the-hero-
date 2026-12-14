#!/usr/bin/env node
"use strict";
// Generates godot/levels/sunleaf_1.json (Sunleaf Ruins, level 1) and checks it statically.
// Numbers come from docs/godot-migration/level1/LEVEL-SPEC.md (measured with godot/tools/measure_sim.gd):
// full jump 137 px high / about 200 px far, so required gaps are at most 150 px (230 with the dash), rises at most 110 px.
// Run: node tools/gen-level.cjs        (writes the JSON, exits 1 if a static check fails)
const fs = require("fs");
const path = require("path");

const ROOM = 1280;
const G = 620; // ground top
const L = { platforms: [], hazards: [], springs: [], thornlings: [], extras: [], seeds: [], beans: [], hearts: [], checkpoints: [], pits: [] };
const ground = (x, w) => L.platforms.push({ k: "ground", x, y: G, w, h: 120 });
const pitfloor = (x, w) => L.platforms.push({ k: "floor", x, y: 690, w, h: 70 });
const ledge = (x, y, w) => L.platforms.push({ k: "ledge", x, y, w, h: 28 });
const oneway = (x, y, w) => L.platforms.push({ k: "oneway", x, y, w, h: 16 });
const crumble = (x, y, w) => L.platforms.push({ k: "crumble", x, y, w, h: 24 });
const moving = (x, y, w, ax, range, period, phase = 0) => L.platforms.push({ k: "moving", x, y, w, h: 24, ax, range, period, phase });
const bridge = (x, w, idx, group, trigger_x) => L.platforms.push({ k: "bridge", x, y: G, w, h: 24, idx, group, trigger_x });
const spike = (x, w) => L.hazards.push([x, G - 26, w, 26]);
const spring = (x, w, y = G) => L.springs.push([x, y, w]);
const thorn = (x, min, max, surf = G, dir = 1) => L.thornlings.push([x, min, max, surf, dir]);
const extra = (t, x, y, min, max, dir = -1) => L.extras.push({ t, x, y, min, max, dir });
const seed = (x, y, hint) => L.seeds.push([x, y, hint]);
const cp = (x, y = 540) => L.checkpoints.push([x, y]);
const bean = (x, y, hint) => L.beans.push([x, y, hint]);
const heart = (x, y, hint) => L.hearts.push([x, y, hint]);
const cloud = (x, y, w) => { L.platforms.push({ k: "cloud", x, y, w, h: 18 }); SKY.push({ x, y, w }); };
const SKY = [];

// A room helper: pit(x0, a, b) = ground everywhere in the room except [a,b) which gets a recovery floor.
let R = 0; // rooms are numbered in the order they are authored, so inserting a room is safe
const Z = [];
function zone(name, palette) { Z.push({ name, palette, r0: R }); }
function room(_label, spec) {
  const r = R++;
  const o = r * ROOM;
  const pits = spec.pits || [];
  let cur = 0;
  for (const [a, b, safe] of pits) {
    if (a > cur) ground(o + cur, a - cur);
    if (safe) pitfloor(o + a, b - a); // a recovery floor only in the first teaching room of a new element; other pits are deadly
    L.pits.push([o + a, o + b, safe ? 1 : 0]);
    cur = b;
  }
  if (cur < ROOM) ground(o + cur, ROOM - cur);
  return o;
}

// ---- Zone 1: Trailhead (rooms 0-3). Teach: run, jump, attack. Gentle (research R6) ----
zone("Trailhead", "dawn");
let o = room(0, {});
ledge(o + 620, 520, 200);
o = room(1, {});
ledge(o + 300, 530, 160); ledge(o + 560, 440, 160);
thorn(o + 760, o + 560, o + 1050);
cp(o + 1235);
o = room(2, { pits: [[560, 690, 1]] });
ledge(o + 300, 520, 180);
thorn(o + 960, o + 780, o + 1220);
o = room(3, {});
spike(o + 520, 60);
thorn(o + 150, o + 60, o + 280);
thorn(o + 880, o + 820, o + 1040);
cp(o + 1235);

// ---- Zone 2: Broken Approach (rooms 4-7). New idea: crumbling platforms, always over a recovery floor ----
zone("Broken Approach", "dust");
o = room(4, { pits: [[380, 940, 1]] });
crumble(o + 410, G, 120); crumble(o + 590, G, 120); crumble(o + 770, G, 120);
o = room(5, { pits: [[300, 1000]] });
crumble(o + 330, 620, 110); crumble(o + 500, 580, 110); crumble(o + 680, 540, 110); crumble(o + 860, 580, 110);
seed(o + 700, 396, "glint above the third crumbling stone");
thorn(o + 1130, o + 1010, o + 1270);
o = room(6, { pits: [[400, 760]] });
crumble(o + 420, G, 110); crumble(o + 590, G, 110);
thorn(o + 1000, o + 800, o + 1250);
o = room(7, { pits: [[500, 1100]] });
crumble(o + 520, 600, 110); crumble(o + 700, 560, 110); crumble(o + 880, 600, 110);
thorn(o + 220, o + 60, o + 420);
cp(o + 1200);

// zone 2, more practice: a long crumbling stair (safe floor below), then a patrol corridor
o = room(0, { pits: [[300, 1040, 1]] });
crumble(o + 330, 600, 110); crumble(o + 500, 560, 110); crumble(o + 680, 520, 110); crumble(o + 860, 560, 110);
seed(o + 700, 476, "top of the crumbling stair");
thorn(o + 1150, o + 1060, o + 1260);
o = room(0, {});
ledge(o + 260, 520, 170);
thorn(o + 180, o + 60, o + 400);
spike(o + 700, 60);
ledge(o + 1100, 470, 140);
cp(o + 1250);

// ---- Zone 3: Ruin Crossing (rooms 8-12). New ideas: springs and one-way ledges; seed-spitter, shield pup ----
zone("Ruin Crossing", "mist");
o = room(8, {});
spring(o + 300, 80);
ledge(o + 540, 420, 260);
seed(o + 660, 380, "bounce flower, then the high ledge");
bean(o + 329, 372, "sky bean at the top of the bounce flower");
thorn(o + 1000, o + 860, o + 1230);
o = room(9, {});
oneway(o + 380, 510, 200); oneway(o + 660, 400, 200); oneway(o + 940, 290, 200);
seed(o + 1010, 250, "upper route through the colonnade");
spike(o + 500, 60);
extra("spitter", o + 960, G, 0, 0, -1);
cp(o + 1200);
o = room(10, { pits: [[320, 860, 1]] });
spring(o + 220, 80);
oneway(o + 450, 430, 200);
oneway(o + 700, 430, 160);
extra("spitter", o + 1100, G, 0, 0, -1);
thorn(o + 960, o + 880, o + 1050);
o = room(11, {});
oneway(o + 200, 480, 200);
extra("pup", o + 560, G, o + 300, o + 820, -1);
spike(o + 900, 60);
cp(o + 1235);
o = room(12, { pits: [[300, 700]] });
spring(o + 200, 80);
ledge(o + 380, 430, 220);
bean(o + 480, 385, "sky bean on the ledge over the pit");
extra("spitter", o + 960, G, 0, 0, -1);
extra("pup", o + 1100, G, o + 780, o + 1260, -1);

// zone 3, more: a spring tower with a secret at the top, crossfire, a pup bridge
o = room(0, {});
spring(o + 220, 80);
oneway(o + 400, 430, 180); oneway(o + 660, 320, 180); oneway(o + 920, 210, 180);
seed(o + 980, 170, "top of the spring tower");
thorn(o + 1100, o + 1000, o + 1240);
o = room(0, {});
extra("spitter", o + 200, G, 0, 0, 1);
extra("spitter", o + 1100, G, 0, 0, -1);
ledge(o + 470, 500, 150); ledge(o + 700, 430, 150);
bean(o + 765, 385, "detour: sky bean on the high ledge between the sporeblooms");
o = room(0, { pits: [[400, 820]] });
oneway(o + 420, 520, 120); oneway(o + 620, 470, 120);
extra("pup", o + 950, G, o + 850, o + 1100, -1);  // patrol shortened: the Keeper and the Spring Pool stand at the end of this room
cp(o + 200);
const KEEPER_X = o + 1195;

// ---- Zone 4: Canopy (rooms 13-17). New ideas: moving platforms, the diver; set piece: collapsing bridge ----
zone("Canopy", "shade");
o = room(13, { pits: [[300, 980, 1]] });
const B18 = o; // first Canopy room: the Spring Pool and the stalk's foot
cp(o + 250);
moving(o + 380, 560, 120, "x", 130, 4.0);
moving(o + 680, 560, 120, "x", 110, 3.4, 0.5);
thorn(o + 1120, o + 1000, o + 1260);
o = room(14, { pits: [[250, 1100, 1]] });
moving(o + 300, 560, 110, "x", 140, 5.0);
moving(o + 640, 520, 110, "x", 120, 4.2, 0.25);
moving(o + 900, 560, 100, "x", 80, 3.0);
extra("diver", o + 150, 360, 0, 0, -1);
cp(o + 1200);
o = room(15, { pits: [[300, 1000, 1]] });
moving(o + 440, 540, 110, "y", 70, 5.0);
ledge(o + 620, 450, 180);
moving(o + 840, 520, 110, "x", 90, 3.6);
seed(o + 700, 406, "high ledge above the lift");
extra("diver", o + 1120, 360, 0, 0, -1);
o = room(16, { pits: [[300, 1100]] });
for (let i = 0; i < 7; i++) bridge(o + 300 + i * 115, 115, i, "b1", o + 290);
extra("diver", o + 1190, 360, 0, 0, -1);
cp(o + 120);
o = room(17, {});
const B22 = o; // last Canopy room under the skyway
oneway(o + 300, 510, 200); oneway(o + 560, 400, 200); oneway(o + 820, 290, 200);
seed(o + 880, 250, "high in the canopy");
thorn(o + 420, o + 200, o + 700);
thorn(o + 950, o + 880, o + 1050);
cp(o + 1200);

// zone 4, more: an elevator, a high branch walk, a second (longer) collapsing bridge
o = room(0, { pits: [[300, 1000, 1]] });
moving(o + 380, 520, 110, "y", 100, 4.5);
ledge(o + 560, 380, 150);
moving(o + 760, 520, 110, "x", 90, 3.4);
extra("diver", o + 1130, 360, 0, 0, -1);
o = room(0, {});
oneway(o + 300, 500, 200); oneway(o + 560, 390, 200); oneway(o + 820, 280, 200);
seed(o + 900, 240, "high branch above the diver");
thorn(o + 500, o + 300, o + 760);
extra("diver", o + 1000, 360, 0, 0, -1);
cp(o + 1235);
o = room(0, { pits: [[300, 1100]] });
for (let i = 0; i < 6; i++) bridge(o + 300 + i * 133, 133, i, "b2", o + 290);
thorn(o + 1180, o + 1120, o + 1260);
cp(o + 120);

// ---- Sky Skyway (optional, Canopy): Spring Pool + Keeper + beanstalk, then clouds high above rooms 13-17, drop-down exit in room 17 ----
const POOL = { x: B18 + 10, y: G, w: 170 };
const NPC = { x: KEEPER_X, y: G, name: "Keeper" };
const STEM_X = POOL.x + POOL.w / 2;
const STALK = { x: STEM_X, grow: 4.0, leaves: [] };
for (let i = 0; i < 5; i++) STALK.leaves.push([i % 2 === 0 ? STEM_X + 5 : STEM_X - 53, G - 96 * (i + 1), 48]); // 96 px rise each, alternating right/left of the stem
{
  const widths = [150, 200, 170, 240, 160, 220], gaps = [110, 130, 90, 140, 120, 100];
  const ys = [140, 170, 125, 185, 150, 110, 190, 145, 100, 175, 130, 160, 115, 185, 105, 170, 135, 180];
  let x = B18 + 280, i = 0;
  const top = STALK.leaves[STALK.leaves.length - 1];
  while (true) {
    let w = widths[i % 6], y = ys[i % ys.length], gap = i === 0 ? 0 : gaps[(i - 1) % 6];
    if (i === 9) { w = 80; gap = 148; }               // the precision jump to Heartbloom 2
    if (i > 0) x = SKY[i - 1].x + SKY[i - 1].w + gap;
    if (x + w > B22 + 880) break;
    if (x + w > B22 + 100) y = Math.min(y, 150);      // high enough that the room-17 stairs (top y=290) cannot reach it
    cloud(x, y, w);
    if ([2, 4, 7, 11, 13].includes(i)) seed(x + w / 2 - 11, y - 70, "sky seed on the skyway");
    if (i === 5) cp(x + w / 2, y - 80);                 // sky dream orb
    if (i === 9) heart(x + w / 2 - 18, y - 40, "Heartbloom: a narrow cloud after a long gap");
    i++;
  }
  const last = SKY[SKY.length - 1];
  cloud(last.x + last.w + 140, 130, 180);               // exit cloud: step off its right end, safe ground below (room 17 has no pits)
}

// ---- Zone 5: Hero Spark Shrine (rooms 18-21). The Spark (dash) is collected in room 20 ----
zone("Hero Spark Shrine", "shrine");
o = room(18, {});
thorn(o + 300, o + 150, o + 520);
extra("pup", o + 760, G, o + 600, o + 1000, -1);
extra("spitter", o + 1150, G, 0, 0, -1);
o = room(19, {});
ledge(o + 300, 530, 160); ledge(o + 520, 440, 160); ledge(o + 740, 350, 160); ledge(o + 960, 440, 160);
seed(o + 800, 310, "the quiet stair up to the light");
o = room(20, {});
cp(o + 900);
// Heartbloom 1: a dash-only island. P1 and A are stairs (rise 80 each); B is 190 px beyond A (needs the dash), 160 px above the ground so a plain jump from below cannot reach it
oneway(o + 680, 540, 100); oneway(o + 770, 460, 110); oneway(o + 1060, 460, 120);
heart(o + 1102, 420, "Heartbloom: dash across the gap after the Spark");
const HEART1_B = { x: o + 1060, y: 460, w: 120 };
// room 20: the shrine, no enemies, the Hero Spark at x = o + 640
const SPARK_ROOM_X = o; // room 'o' is the shrine; deadly pits needing the dash come after it
const SPARK = [o + 640, 540]; // pickup radius is 65 px from the player's centre (about y=589 when running), so y=540 is collected by a plain run
o = room(21, { pits: [[300, 490, 1], [700, 890]] });
thorn(o + 1050, o + 950, o + 1250);
seed(o + 810, 540, "grab it in mid-air over the gap, then dash across");
extra("spitter", o + 1200, G, 0, 0, -1);

// zone 5, the Spark trial: two dash gaps, only after the Spark has been taken
o = room(0, { pits: [[320, 490], [790, 970]] });
seed(o + 420, 560, "grab it mid-dash over the gap");
thorn(o + 1100, o + 1020, o + 1260);
cp(o + 130);

// ---- Zone 6: Guardian Court (rooms 22-25). Nothing new; the boss arena is room 25 ----
zone("Guardian Court", "storm");
o = room(22, { pits: [[250, 750]] });
crumble(o + 280, 600, 100); crumble(o + 450, 570, 100); crumble(o + 620, 600, 100);
extra("spitter", o + 1050, G, 0, 0, -1);
thorn(o + 900, o + 770, o + 1000);
o = room(23, { pits: [[300, 900, 1]] });
moving(o + 360, 560, 110, "x", 120, 4.0);
moving(o + 700, 540, 110, "x", 100, 3.6, 0.3);
extra("pup", o + 1000, G, o + 930, o + 1260, -1);
extra("diver", o + 1150, 360, 0, 0, -1);
o = room(0, {});
thorn(o + 250, o + 120, o + 480);
extra("pup", o + 700, G, o + 560, o + 1000, -1);
o = room(0, { pits: [[300, 900, 1]] });
moving(o + 360, 560, 110, "x", 110, 3.8);
crumble(o + 620, 560, 110); crumble(o + 800, 500, 110);  // the last one is high enough to leave head room for climbing out of the pit
cp(o + 1235);
o = room(24, {});
cp(o + 300);
const BOSS_ROOM = o + ROOM;
o = room(25, {});

L.checkpoints.sort((a, b) => a[0] - b[0]);
const width = R * ROOM;
const zones = Z.map((z, i) => ({ name: z.name, x0: z.r0 * ROOM, x1: (i + 1 < Z.length ? Z[i + 1].r0 : R) * ROOM, palette: z.palette }));
const level = {
  name: "Sunleaf Ruins", version: 1, width, ground_y: G, spawn: [120, 540], zones, ...L,
  spark: SPARK,
  pool: POOL, npc: NPC, stalk: STALK,
  boss: { x: BOSS_ROOM + 780, y: 462, wake_x: BOSS_ROOM + 120, min_x: BOSS_ROOM + 60, max_x: BOSS_ROOM + ROOM - 30 },
};

// ---- static checks (the real proof is the playtest bot in godot/tools/level_bot.gd) ----
const errs = [];
// a respawn point must be safe: no enemy within 160 px of it (a diver triggers within 80 px and drops on the spot)
const isSkyCp = c => c[1] < 400;
for (const c of level.checkpoints) {
  const rx = c[0] - 30;
  for (const e of level.extras) if (Math.abs(e.x + 23 - (rx + 19)) < 160 && (!isSkyCp(c) || e.t === "diver")) errs.push(`checkpoint respawn at ${rx} is within 160px of a ${e.t} at ${e.x}`);
  if (!isSkyCp(c)) for (const t of level.thornlings) if (rx > t[1] - 100 && rx < t[2] + 100) errs.push(`checkpoint respawn at ${rx} is inside a thornling patrol ${t[1]}-${t[2]}`);
}
const top = level.platforms.filter(p => p.k !== "floor" && p.k !== "bridge" && p.k !== "moving");
for (const p of level.platforms) if (p.x < 0 || p.x + p.w > width + 1) errs.push(`platform outside the world: ${JSON.stringify(p)}`);
const standable = level.platforms.filter(p => p.k === "ground" || p.k === "ledge");
for (const t of level.thornlings) {
  const [x, mn, mx, surf] = t;
  for (const edge of [mn, mx]) {
    if (!standable.some(p => p.y === surf && edge >= p.x - 0.5 && edge <= p.x + p.w + 0.5)) errs.push(`thornling patrol edge ${edge} has no ground at y=${surf}`);
  }
  if (!standable.some(p => p.y === surf && x >= p.x && x <= p.x + p.w)) errs.push(`thornling at ${x} has no ground`);
}
for (const e of level.extras) if (e.t !== "diver" && !standable.some(p => p.y === G && e.x >= p.x && e.x + 46 <= p.x + p.w)) errs.push(`${e.t} at ${e.x} is not on solid ground`);
for (const h of level.hazards) if (!standable.some(p => p.y === G && h[0] >= p.x && h[0] + h[2] <= p.x + p.w)) errs.push(`hazard at ${h[0]} is not on ground`);
for (const c of level.checkpoints) if (!isSkyCp(c) && !standable.some(p => p.y === G && c[0] - 30 >= p.x && c[0] - 30 <= p.x + p.w)) errs.push(`checkpoint at ${c[0]} respawns over no ground`);
for (const s of level.springs) if (!standable.some(p => p.y === G && s[0] >= p.x && s[0] + s[2] <= p.x + p.w)) errs.push(`spring at ${s[0]} is not on ground`);
// head room: the player must rise 70 px to climb out of a recovery floor, so at least one end of every floor needs a clear column
// (nothing solid lower than 556 within 90 px of that end; moving platforms count as blocking because they pass overhead)
for (const f of level.platforms.filter(q => q.k === "floor")) {
  const blocked = (x0, x1) => level.platforms.some(p => !["floor", "ground", "oneway", "bridge", "crumble"].includes(p.k) && p.x < x1 && p.x + p.w > x0 && p.y + p.h > 556 && p.y < 690);
  if (blocked(f.x + f.w - 90, f.x + f.w) && blocked(f.x, f.x + 90)) errs.push(`no head room to climb out of the pit floor at ${f.x}`);
}
for (const p of level.platforms) if (p.k === "crumble" && p.w < 100) errs.push(`crumble too narrow at ${p.x}`);
// hazards (spikes) need a fair jump: no ceiling over the jump arc and a clear landing with no enemy in reach
for (const h of level.hazards) {
  const x0 = h[0] - 140, x1 = h[0] + h[2] + 140;
  for (const p of level.platforms) {
    if (["ground", "floor", "oneway"].includes(p.k)) continue; // one-way ledges can be jumped up through
    if (p.x < x1 && p.x + p.w > x0 && p.y + p.h > G - 150 && p.y < G) errs.push(`spike at ${h[0]} has a ledge/platform ceiling at ${p.x} (${p.k}, underside ${p.y + p.h}) blocking the jump`);
  }
  for (const t of level.thornlings) if (t[1] < h[0] + h[2] + 230 && t[2] > h[0] - 230) errs.push(`spike at ${h[0]} is within 230px of a thornling patrol ${t[1]}-${t[2]}`);
  for (const e of level.extras) if (e.t !== "diver" && Math.abs(e.x - h[0]) < 330) errs.push(`spike at ${h[0]} is within 330px of a ${e.t} at ${e.x}`);
}
// every deadly pit must be crossable: width <= 150 (plain jump), <= 230 after the Spark (room 21+), or helped by a platform/spring/ledge
for (const [a, b, safe] of level.pits) {
  if (safe) continue;
  const w = b - a;
  const helped = level.platforms.some(p => ["crumble", "moving", "bridge", "ledge", "oneway"].includes(p.k) && !(p.k === "oneway" && p.y < 480 && SKY.length === 0) && p.x < b + 150 && p.x + p.w > a - 150 && (p.x + p.w > a && p.x < b))
    || level.springs.some(sp => sp[0] > a - 400 && sp[0] < b);
  const limit = a >= SPARK_ROOM_X + ROOM ? 230 : 150;
  if (!helped && w > limit) errs.push(`deadly pit ${a}-${b} is ${w}px wide with no helper (limit ${limit})`);
}

// ---- Round 2 checks: sky beans, Spring Pool, beanstalk, Sky Skyway, Heartblooms, Keeper ----
const hgap = (ax, aw, bx, bw) => Math.max(0, Math.max(ax, bx) - Math.min(ax + aw, bx + bw));
// every surface a player can stand on in the main world (not the sky: clouds and stalk leaves are excluded on purpose)
const mainSurf = level.platforms.filter(p => ["ground", "ledge", "oneway", "crumble", "bridge"].includes(p.k)).map(p => ({ x: p.x, y: p.y, w: p.w }))
  .concat(level.platforms.filter(p => p.k === "moving").map(p => ({ x: p.x - (p.ax === "x" ? p.range : 0), y: p.y - (p.ax === "y" ? p.range : 0), w: p.w + (p.ax === "x" ? 2 * p.range : 0) })));
const POOL_ = level.pool, NPC_ = level.npc, STALK_ = level.stalk;
// beans: 3, distinct from seeds, each within jump reach of a main-path surface (or a spring), all before the pool so nobody has to backtrack
if (level.beans.length !== 3) errs.push(`expected 3 sky beans, got ${level.beans.length}`);
for (const [bx, by] of level.beans) {
  const ok = mainSurf.some(s => hgap(bx - 20, 62, s.x, s.w) <= 40 && by > s.y - 205 && by < s.y - 6)
    || level.springs.some(sp => hgap(bx - 20, 62, sp[0], sp[2]) <= 40 && by > sp[1] - 18 - 250 && by < sp[1] - 18 - 8);
  if (!ok) errs.push(`sky bean at ${bx},${by} is not within jump reach of a main-path surface`);
  if (by < 200 || by > 600) errs.push(`sky bean at ${bx},${by} is outside the reachable height band`);
  if (bx > POOL_.x - 100) errs.push(`sky bean at ${bx} is after the pool (${POOL_.x}): the player would have to backtrack`);
  if (!(bx > 8 * ROOM && bx < 22 * ROOM)) errs.push(`sky bean at ${bx} is outside zones 3-4`);
  for (const s of level.seeds) if (Math.abs(s[0] - bx) < 30 && Math.abs(s[1] - by) < 30) errs.push(`sky bean at ${bx} overlaps a seed`);
}
// pool: solid main-path ground, no pit, no enemy near
if (!standable.some(p => p.k === "ground" && POOL_.y === p.y && POOL_.x >= p.x && POOL_.x + POOL_.w <= p.x + p.w)) errs.push("pool is not on one solid ground slab");
for (const [a, b] of level.pits) if (a < POOL_.x + POOL_.w && b > POOL_.x) errs.push(`pool overlaps the pit ${a}-${b}`);
for (const t of level.thornlings) if (t[1] < POOL_.x + POOL_.w + 150 && t[2] > POOL_.x - 150) errs.push(`pool is within 150px of the thornling patrol ${t[1]}-${t[2]}`);
for (const e of level.extras) if (e.t !== "diver" && e.x + 46 > POOL_.x - 200 && e.x < POOL_.x + POOL_.w + 200) errs.push(`pool is within 200px of a ${e.t} at ${e.x}`);
for (const h of level.hazards) if (h[0] + h[2] > POOL_.x - 100 && h[0] < POOL_.x + POOL_.w + 100) errs.push(`pool is within 100px of a spike at ${h[0]}`);
if (!standable.some(p => p.y === G && NPC_.x - 20 >= p.x && NPC_.x + 20 <= p.x + p.w) || Math.abs(NPC_.x - (POOL_.x + POOL_.w / 2)) > 300) errs.push("the Keeper is not on ground next to the pool");
// stalk: first leaf rise <= 100 from the ground, each leaf <= 100 above the previous one, inside y 60-560, 48 px wide, alternating sides
{
  let prev = G;
  STALK_.leaves.forEach(([lx, ly, lw], i) => {
    if (prev - ly > 100) errs.push(`stalk leaf ${i} rises ${prev - ly}px (limit 100)`);
    if (ly < 60 || ly > 560) errs.push(`stalk leaf ${i} at y=${ly} is outside 60-560`);
    if (lw !== 48) errs.push(`stalk leaf ${i} is ${lw}px wide (expected 48)`);
    if (i > 0 && (lx < STALK_.x) === (STALK_.leaves[i - 1][0] < STALK_.x)) errs.push(`stalk leaves ${i - 1} and ${i} are on the same side of the stem`);
    if (Math.abs(lx + lw / 2 - STALK_.x) > 60) errs.push(`stalk leaf ${i} is too far from the stem`);
    prev = ly;
  });
  if (Math.abs(STALK_.x - (POOL_.x + POOL_.w / 2)) > 1) errs.push("stalk stem is not at the pool centre");
  // entrance: top leaf -> first cloud
  const tl = STALK_.leaves[STALK_.leaves.length - 1], c0 = SKY[0];
  if (hgap(tl[0], tl[2], c0.x, c0.w) > 150 || tl[1] - c0.y > 100) errs.push(`skyway entrance: top leaf -> first cloud gap ${hgap(tl[0], tl[2], c0.x, c0.w)} rise ${tl[1] - c0.y}`);
}
// skyway: clouds inside y 60-560 (and 60-330 as authored), gaps <= 150, rises <= 100, reachable only from the stalk
SKY.forEach((c, i) => {
  if (c.y < 60 || c.y > 330) errs.push(`cloud ${i} at y=${c.y} is outside 60-330`);
  if (i > 0) {
    const g = hgap(SKY[i - 1].x, SKY[i - 1].w, c.x, c.w), rise = SKY[i - 1].y - c.y;
    if (g > 150) errs.push(`skyway gap ${i - 1}->${i} is ${g}px (limit 150, the dash is not available here)`);
    if (rise > 100) errs.push(`skyway rise ${i - 1}->${i} is ${rise}px (limit 100)`);
  }
  for (const s of mainSurf) if (hgap(c.x, c.w, s.x, s.w) <= 150 && s.y - c.y <= 125) errs.push(`cloud ${i} (${c.x},${c.y}) can be reached from the main path surface at ${s.x},${s.y}`);
});
{
  const last = SKY[SKY.length - 1];
  if (!(last.x + last.w > B22 + 1000 && last.x + last.w < B22 + ROOM - 10)) errs.push("skyway exit cloud is not at the end of room 17 of the canopy");
  if (!standable.some(p => p.k === "ground" && p.x <= last.x - 40 && p.x + p.w >= last.x + last.w + 60)) errs.push("skyway exit has no continuous ground under the drop");
  for (const [a, b] of level.pits) if (b > last.x - 100 && a < last.x + last.w + 100) errs.push(`pit ${a}-${b} under the skyway exit`);
}
for (const c of level.checkpoints.filter(isSkyCp)) {
  if (!SKY.some(k => c[0] - 30 >= k.x && c[0] + 10 <= k.x + k.w && Math.abs(k.y - 80 - c[1]) < 1)) errs.push(`sky checkpoint at ${c[0]} does not sit on a cloud`);
}
if (level.checkpoints.filter(isSkyCp).length !== 1) errs.push("expected exactly one sky checkpoint");
// hearts: exactly 2, never inside a pit, one dash-gated with a safe landing, one on the skyway
if (level.hearts.length !== 2) errs.push(`expected 2 Heartblooms, got ${level.hearts.length}`);
{
  const B = HEART1_B;
  const h1 = level.hearts.find(h => h[0] >= B.x - 10), h2 = level.hearts.find(h => h !== h1);
  if (h1[0] < SPARK[0]) errs.push("Heartbloom 1 is before the Hero Spark");
  if (!(h1[0] >= B.x && h1[0] + 36 <= B.x + B.w && h1[1] + 36 < B.y)) errs.push("Heartbloom 1 does not sit on its landing platform");
  const ground = level.platforms.filter(p => p.k === "oneway" && p.y > B.y - 5 && p.y < B.y + 5 && p.x !== B.x);
  const feeders = mainSurf.filter(s => !(s.x === B.x && s.y === B.y) && B.y - s.y <= 0 && s.y - B.y <= 110 && hgap(B.x, B.w, s.x, s.w) <= 150);
  if (feeders.length) errs.push(`Heartbloom 1 landing is reachable without the dash from ${JSON.stringify(feeders[0])}`);
  const dashFeeder = mainSurf.filter(s => !(s.x === B.x && s.y === B.y) && s.y - B.y <= 110 && s.y - B.y >= -20 && (g => g > 150 && g <= 230)(hgap(B.x, B.w, s.x, s.w)));
  if (!dashFeeder.length) errs.push("Heartbloom 1 has no standing surface a dash jump (150-230px gap) can start from");
  if (B.w < 100) errs.push("Heartbloom 1 landing is too small");
  if (!standable.some(p => p.k === "ground" && p.x <= B.x - 60 && p.x + p.w >= B.x + B.w + 60)) errs.push("Heartbloom 1: a missed jump does not land on safe ground");
  for (const [a, b] of level.pits) if (b > B.x - 200 && a < B.x + B.w + 200) errs.push(`Heartbloom 1 is near the pit ${a}-${b}`);
  const k = SKY.findIndex(c => h2[0] >= c.x && h2[0] + 36 <= c.x + c.w && h2[1] + 36 < c.y);
  if (k < 1) errs.push("Heartbloom 2 is not on a skyway cloud");
  else {
    const g = hgap(SKY[k - 1].x, SKY[k - 1].w, SKY[k].x, SKY[k].w);
    if (g < 140 || SKY[k].w > 100) errs.push(`Heartbloom 2 should need a precision jump (gap ${g}, width ${SKY[k].w})`);
  }
}
// no soft-lock: nothing on the main path needs beans, leaves or clouds (all deadly pits are crossable by the existing rules, which exclude "leaf"/"cloud"),
// the pool is dormant (no state change) with fewer than 3 beans, and the main path continues straight past the pool
if (level.platforms.some(p => p.k === "leaf")) errs.push("leaves must come from stalk.leaves only (so the sim can grow them)");
if (process.env.DEBUG_SKY) console.log(JSON.stringify({ B18, B22, SKY, cps: level.checkpoints.filter(isSkyCp), hearts: level.hearts }));
if (errs.length) {
  console.error("STATIC CHECKS FAILED:\n" + errs.map(e => " - " + e).join("\n"));
  process.exit(1);
}
const out = path.join(__dirname, "..", "godot", "levels", "sunleaf_1.json");
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, JSON.stringify(level));
const counts = {};
for (const p of level.platforms) counts[p.k] = (counts[p.k] || 0) + 1;
console.log(`wrote ${path.relative(process.cwd(), out)}: ${width}px (${width / ROOM} rooms), platforms ${JSON.stringify(counts)}, hazards ${level.hazards.length}, springs ${level.springs.length}, thornlings ${level.thornlings.length}, extras ${level.extras.length}, seeds ${level.seeds.length}, checkpoints ${level.checkpoints.length}`);
