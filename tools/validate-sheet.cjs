#!/usr/bin/env node
// Validates a pixel-art sheet against docs/godot-migration/level1/PIXEL-SPEC.md. No dependencies.
// Usage: node tools/validate-sheet.cjs <sheet.png> <sheet.json>   (exit 1 on any failure)
const fs = require("fs");
const zlib = require("zlib");

const PALETTE = new Set(("0a0f0d 0b1512 14231f 1c2f17 203329 2d4337 3a2f33 4a5d52 6b7d6e 8fa08f b4c2ae 1f4a2c 2f6b3a 3f8a40 52803a 6fa044 86bb52 a6dc6c c9ef8a " +
  "8a5a1e c98a2e ffd15c fff0a5 3e2a1a 5e4628 8a6a3e b08a50 b5457a ff5a6e ff9ec4 ffe0ee 1d7774 45c7b3 a8f0e0 4a2f63 7a4f96 c9a8e0 ffffff").split(" "));

function decodePng(buf) {
  if (buf.readUInt32BE(0) !== 0x89504e47) throw new Error("not a PNG");
  let pos = 8, w = 0, h = 0, depth = 0, ctype = 0; const idat = [];
  while (pos < buf.length) {
    const len = buf.readUInt32BE(pos), type = buf.toString("ascii", pos + 4, pos + 8), data = buf.subarray(pos + 8, pos + 8 + len);
    if (type === "IHDR") { w = data.readUInt32BE(0); h = data.readUInt32BE(4); depth = data[8]; ctype = data[9]; if (data[12]) throw new Error("interlaced PNG not supported"); }
    else if (type === "IDAT") idat.push(data);
    pos += 12 + len;
  }
  if (depth !== 8 || ctype !== 6) throw new Error(`need 8-bit RGBA (colour type 6), got depth ${depth} type ${ctype}`);
  const raw = zlib.inflateSync(Buffer.concat(idat)), bpp = 4, stride = w * bpp, out = Buffer.alloc(h * stride);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)], src = raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1));
    for (let x = 0; x < stride; x++) {
      const a = x >= bpp ? out[y * stride + x - bpp] : 0, b = y ? out[(y - 1) * stride + x] : 0, c = x >= bpp && y ? out[(y - 1) * stride + x - bpp] : 0;
      let v = src[x];
      if (f === 1) v += a; else if (f === 2) v += b; else if (f === 3) v += (a + b) >> 1;
      else if (f === 4) { const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
      out[y * stride + x] = v & 255;
    }
  }
  return { w, h, px: out };
}

const [png, jsonPath] = process.argv.slice(2);
const errs = [];
try {
  const img = decodePng(fs.readFileSync(png));
  const meta = JSON.parse(fs.readFileSync(jsonPath, "utf8"));
  const cw = meta.cell[0], ch = meta.cell[1];
  if (cw % 16 || ch % 16) errs.push(`cell ${cw}x${ch} is not a multiple of 16`);
  if (img.w !== meta.columns * cw || img.h !== meta.rows * ch) errs.push(`image ${img.w}x${img.h} != ${meta.columns}x${meta.rows} cells of ${cw}x${ch}`);
  const bad = new Map(); let soft = 0;
  for (let i = 0; i < img.w * img.h; i++) {
    const a = img.px[i * 4 + 3];
    if (a !== 0 && a !== 255) { soft++; continue; }
    if (a === 0) continue;
    const hex = [0, 1, 2].map(k => img.px[i * 4 + k].toString(16).padStart(2, "0")).join("");
    if (!PALETTE.has(hex)) bad.set(hex, (bad.get(hex) || 0) + 1);
  }
  if (soft) errs.push(`${soft} pixels with partial alpha (anti-aliasing)`);
  if (bad.size) errs.push(`${bad.size} colours outside the palette, e.g. ${[...bad.keys()].slice(0, 5).join(" ")}`);
  const frames = meta.frames || [];
  if (frames.length > meta.columns * meta.rows) errs.push("more frames than cells");
  const cellHash = (idx) => {
    const cx = (idx % meta.columns) * cw, cy = Math.floor(idx / meta.columns) * ch; let hsh = 0, opaque = 0;
    for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) {
      const o = ((cy + y) * img.w + cx + x) * 4;
      if (img.px[o + 3]) { opaque++; hsh = (hsh * 31 + img.px[o] * 7 + img.px[o + 1] * 13 + img.px[o + 2] * 17 + x * 3 + y) >>> 0; }
    }
    return { hsh, opaque };
  };
  const hashes = frames.map((_, i) => cellHash(i));
  frames.forEach((f, i) => { if (!hashes[i].opaque) errs.push(`frame ${i} (${f.name || f}) is empty`); });
  // loops: no clip may repeat its first frame at its end (clip = frames sharing a "clip" name)
  const clips = {};
  frames.forEach((f, i) => { if (f.clip) (clips[f.clip] = clips[f.clip] || []).push(i); });
  for (const [name, idx] of Object.entries(clips)) if (idx.length > 1 && meta.loop !== false && hashes[idx[0]].hsh === hashes[idx[idx.length - 1]].hsh) errs.push(`clip ${name} repeats its first frame at the end`);
  console.log(`${png}: ${img.w}x${img.h}, ${frames.length} frames, ${bad.size} off-palette colours, ${soft} soft pixels`);
} catch (e) { errs.push(String(e.message || e)); }
if (errs.length) { console.log("VALIDATION FAILED:\n - " + errs.join("\n - ")); process.exit(1); }
console.log("VALIDATION PASSED");
