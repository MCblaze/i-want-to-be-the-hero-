// Runs the web build's real game.js headlessly against scripted inputs and writes golden traces
// that the Godot port must reproduce (godot/tests/run_tests.gd). Usage: node tools/gen-parity-trace.cjs
"use strict";
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const ROOT = path.join(__dirname, "..");
const OUT = path.join(ROOT, "godot", "tests", "golden");
const SAMPLE_EVERY = 4;

const SCENARIOS = [
  { name: "fuzz_start", seed: 12345, frames: 6000, ops: [{ frame: 300, op: "collectSpark" }] },
  { name: "fuzz_gap_hazards", seed: 777, frames: 6000, ops: [
    { frame: 10, op: "set", target: "player", field: "x", value: 640 },
    { frame: 400, op: "collectSpark" }] },
  { name: "fuzz_boss_fight", seed: 4242, frames: 8000, ops: [
    { frame: 5, op: "collectSpark" },
    { frame: 6, op: "set", target: "player", field: "x", value: 4200 },
    { frame: 6, op: "set", target: "player", field: "y", value: 540 },
    { frame: 6, op: "set", target: "player", field: "checkpointX", value: 4200 }] },
  { name: "fuzz_boss_win", seed: 99, frames: 6000, ops: [
    { frame: 5, op: "collectSpark" },
    { frame: 6, op: "set", target: "player", field: "x", value: 4300 },
    { frame: 6, op: "set", target: "player", field: "y", value: 540 },
    { frame: 6, op: "set", target: "player", field: "checkpointX", value: 4300 },
    { frame: 400, op: "set", target: "boss", field: "health", value: 1 }] },
  { name: "fuzz_hurt_respawn", seed: 31337, frames: 5000, ops: [
    { frame: 100, op: "hurtPlayer", value: 0 },
    { frame: 900, op: "set", target: "player", field: "health", value: 1 },
    { frame: 901, op: "hurtPlayer", value: 100000 }] }
];

function nextRand(s) { return (s * 48271) % 2147483647; }

function stub() {
  const f = function () {};
  return new Proxy(f, {
    get: (_, p) => (p === Symbol.toPrimitive ? () => 0 : stub()),
    apply: () => stub(),
    set: () => true
  });
}

function makeElement() {
  return { classList: { add() {}, remove() {} }, addEventListener() {}, textContent: "",
    getContext: () => stub(), dataset: {}, setPointerCapture() {} };
}

function runScenario(sc) {
  const sounds = [];
  class FakeAudio {
    constructor() { this.currentTime = 0; this.state = "running"; this.destination = {}; }
    resume() {}
    createGain() {
      const g = { _v: 0, gain: { setValueAtTime(v) { g._v = v; }, exponentialRampToValueAtTime() {} }, connect: () => ({}) };
      return g;
    }
    createOscillator() {
      const o = { type: "", _f: 0, _e: 0, _d: 0, _g: null,
        frequency: { setValueAtTime(f) { o._f = f; }, exponentialRampToValueAtTime(e) { o._e = e; } },
        connect(g) { o._g = g; return g; },
        start() {},
        stop(t) { sounds.push([o._f, o._e, t, o.type, o._g ? o._g._v : null]); } };
      return o;
    }
  }
  const context = { console, Math, Symbol, Map, Set, Promise, Object, Array, JSON, Number, String, Error,
    document: { getElementById: makeElement, querySelectorAll: () => [] },
    performance: { now: () => 0 },
    requestAnimationFrame() {},
    navigator: {},
    Image: class { set src(_) { setTimeout(() => this.onerror && this.onerror(), 0); } },
    __HERO_TEST__: {} };
  context.window = context;
  context.globalThis = context;
  context.window.AudioContext = FakeAudio;
  context.window.addEventListener = () => {};
  vm.createContext(context);
  for (const file of ["web/animation-data.js", "web/animations.js", "web/game.js"])
    vm.runInContext(fs.readFileSync(path.join(ROOT, file), "utf8"), context, { filename: file });
  const T = context.__HERO_TEST__;
  T.startGame();

  const input = T.input;
  let seed = sc.seed, prevJump = false;
  const trace = [];
  const snap = () => {
    const p = T.getPlayer(), b = T.getBoss(), en = T.getEnemies();
    const row = [T.getState(), p.x, p.y, p.vx, p.vy, p.dir, p.grounded, p.health, p.invulnerable, p.attackTimer,
      p.attackCooldown, p.dashTimer, p.dashCooldown, p.hurtTimer, p.landTimer, p.coyote, p.jumpBuffer, p.hasSpark,
      p.defeated, p.checkpointX, p.checkpointY, p.animation.name, p.animation.frame, p.animation.time,
      T.getGhosts().length];
    for (const e of en) row.push(e.x, e.y, e.vx, e.health, e.alive, e.hurt, e.contactTimer, e.deathTime,
      e.animation.name, e.animation.frame);
    row.push(b.x, b.y, b.health, b.alive, b.hurt, b.state, b.timer, b.dir, b.vx, b.deathTime,
      b.animation.name, b.animation.frame, sounds.length);
    return row;
  };

  for (let f = 0; f < sc.frames; f++) {
    for (const op of sc.ops.filter(o => o.frame === f)) {
      if (op.op === "collectSpark") T.collectSpark();
      else if (op.op === "defeatBoss") T.defeatBoss();
      else if (op.op === "hurtPlayer") T.hurtPlayer(op.value);
      else if (op.op === "set") (op.target === "boss" ? T.getBoss() : T.getPlayer())[op.field] = op.value;
    }
    if (f % 8 === 0) {
      seed = nextRand(seed); const r1 = seed % 100;
      seed = nextRand(seed); const r2 = seed % 100;
      seed = nextRand(seed); const r3 = seed % 100;
      seed = nextRand(seed); const r4 = seed % 100;
      input.left = r1 < 12; input.right = !input.left && r1 < 72;
      const jump = r2 < 40;
      input.jump = jump; input.jumpPressed = jump && !prevJump; prevJump = jump;
      input.attackPressed = r3 < 22; input.dashPressed = r4 < 15;
    } else {
      input.jumpPressed = false; input.attackPressed = false; input.dashPressed = false;
    }
    T.update(1 / 60);
    if (f % SAMPLE_EVERY === SAMPLE_EVERY - 1) trace.push(snap());
  }
  return { name: sc.name, seed: sc.seed, frames: sc.frames, sample_every: SAMPLE_EVERY, ops: sc.ops, trace, sounds };
}

fs.mkdirSync(OUT, { recursive: true });
for (const sc of SCENARIOS) {
  const result = runScenario(sc);
  const last = result.trace[result.trace.length - 1];
  const states = [...new Set(result.trace.map(r => r[0]))];
  fs.writeFileSync(path.join(OUT, `${sc.name}.json`), JSON.stringify(result));
  console.log(sc.name, "samples", result.trace.length, "sounds", result.sounds.length, "states", states.join(","),
    "final health", last[7], "boss", last[24 + 40 + 2], "defeated", last[18]);
}
