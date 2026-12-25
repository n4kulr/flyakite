#!/usr/bin/env node
// Rewrite TEXCOORD_0 on a Sculta-exported kite .glb into a single centered,
// nose-up symmetric planar UV layout and emit a 1024x1024 SVG template for Kaif.
//
// Prerequisite: the kite .sculta script must include `| unwrap()` so TEXCOORD_0
// exists in the GLB binary buffer.
//
// Usage:
//   node scripts/kite-planar-uv.mjs <input.glb> [output_template.svg] [--out <output.glb>] [--margin 0.06]

import fs from "node:fs";
import path from "node:path";

const args = process.argv.slice(2);
if (args.length < 1) {
  console.error("Usage: node scripts/kite-planar-uv.mjs <input.glb> [output_template.svg] [--out <output.glb>] [--margin 0.06]");
  process.exit(1);
}

let inputGlb = args[0];
let templateSvg = path.join("assets", "3d", "uv", "kite_uv_template.svg");
let outputGlb = inputGlb;
let margin = 0.06;

for (let i = 1; i < args.length; i++) {
  if (args[i] === "--out" && args[i + 1]) {
    outputGlb = args[++i];
  } else if (args[i] === "--margin" && args[i + 1]) {
    margin = Number(args[++i]);
  } else if (!args[i].startsWith("--")) {
    templateSvg = args[i];
  }
}

const raw = fs.readFileSync(inputGlb);
if (raw.length < 20 || raw.toString("ascii", 0, 4) !== "glTF") {
  throw new Error(`Not a valid GLB file: ${inputGlb}`);
}

const jsonLen = raw.readUInt32LE(12);
const jsonType = raw.readUInt32LE(16);
if (jsonType !== 0x4e4f534a) throw new Error("Expected JSON chunk at offset 12");
const gltf = JSON.parse(raw.subarray(20, 20 + jsonLen).toString("utf8"));

const binHeaderOffset = 20 + jsonLen;
const binLen = raw.readUInt32LE(binHeaderOffset);
const binType = raw.readUInt32LE(binHeaderOffset + 4);
if (binType !== 0x004e4942) throw new Error("Expected BIN chunk after JSON chunk");
const binBuf = Buffer.from(raw.subarray(binHeaderOffset + 8, binHeaderOffset + 8 + binLen));

function getAccessorView(accessorIndex) {
  const acc = gltf.accessors[accessorIndex];
  const bv = gltf.bufferViews[acc.bufferView];
  const byteOffset = (bv.byteOffset || 0) + (acc.byteOffset || 0);
  const compSize = acc.componentType === 5126 ? 4 : acc.componentType === 5123 ? 2 : acc.componentType === 5125 ? 4 : 1;
  const numComp = acc.type === "VEC3" ? 3 : acc.type === "VEC2" ? 2 : 1;
  const stride = bv.byteStride || compSize * numComp;
  return { acc, byteOffset, stride, compSize, numComp };
}

// 1. Collect all vertex positions across all primitives to compute bounding box
let min = [Infinity, Infinity, Infinity];
let max = [-Infinity, -Infinity, -Infinity];
const primitives = [];

for (const mesh of gltf.meshes || []) {
  for (const prim of mesh.primitives || []) {
    if (prim.attributes?.POSITION === undefined || prim.attributes?.TEXCOORD_0 === undefined) {
      throw new Error("All kite primitives must have POSITION and TEXCOORD_0 (add `| unwrap()` in .sculta)");
    }
    const posView = getAccessorView(prim.attributes.POSITION);
    const uvView = getAccessorView(prim.attributes.TEXCOORD_0);
    if (posView.acc.componentType !== 5126 || uvView.acc.componentType !== 5126) {
      throw new Error("Expected FLOAT (5126) POSITION and TEXCOORD_0 accessors");
    }
    for (let i = 0; i < posView.acc.count; i++) {
      const off = posView.byteOffset + i * posView.stride;
      const x = binBuf.readFloatLE(off);
      const y = binBuf.readFloatLE(off + 4);
      const z = binBuf.readFloatLE(off + 8);
      if (x < min[0]) min[0] = x;
      if (y < min[1]) min[1] = y;
      if (z < min[2]) min[2] = z;
      if (x > max[0]) max[0] = x;
      if (y > max[1]) max[1] = y;
      if (z > max[2]) max[2] = z;
    }
    primitives.push({ prim, posView, uvView });
  }
}

const extents = [max[0] - min[0], max[1] - min[1], max[2] - min[2]];
// Auto-detect kite flat plane: thinnest axis is thickness.
// Sculta XY flat kite exports to glTF with Y as thickness (X=width, Z=length with -Z=nose, +Z=tail).
// Sculta XZ upright kite exports to glTF with Z as thickness (X=width, Y=height with +Y=nose, -Y=tail).
let uAxis = 0;
let vAxis = 2;
let flipV = false;
if (extents[2] < extents[1] && extents[2] < extents[0]) {
  // Upright in XY plane (Z is thickness): +Y is nose (top -> v=margin)
  uAxis = 0;
  vAxis = 1;
  flipV = true;
}

const uSpan = Math.max(1e-6, extents[uAxis]);
const vSpan = Math.max(1e-6, extents[vAxis]);
const maxSpan = Math.max(uSpan, vSpan);
const usable = 1 - 2 * margin;
const uCenter = (min[uAxis] + max[uAxis]) / 2;
const vCenter = (min[vAxis] + max[vAxis]) / 2;

const svgTriangles = [];

// 2. Rewrite TEXCOORD_0 in place and collect SVG wireframe triangles
for (const { prim, posView, uvView } of primitives) {
  const uvs = [];
  let uvMin = [Infinity, Infinity];
  let uvMax = [-Infinity, -Infinity];

  for (let i = 0; i < posView.acc.count; i++) {
    const pOff = posView.byteOffset + i * posView.stride;
    const coords = [
      binBuf.readFloatLE(pOff),
      binBuf.readFloatLE(pOff + 4),
      binBuf.readFloatLE(pOff + 8),
    ];
    const u = 0.5 + ((coords[uAxis] - uCenter) / maxSpan) * usable;
    const vRaw = ((coords[vAxis] - vCenter) / maxSpan) * usable;
    const v = 0.5 + (flipV ? -vRaw : vRaw);

    const uvOff = uvView.byteOffset + i * uvView.stride;
    binBuf.writeFloatLE(u, uvOff);
    binBuf.writeFloatLE(v, uvOff + 4);
    uvs.push([u, v]);

    if (u < uvMin[0]) uvMin[0] = u;
    if (v < uvMin[1]) uvMin[1] = v;
    if (u > uvMax[0]) uvMax[0] = u;
    if (v > uvMax[1]) uvMax[1] = v;
  }

  uvView.acc.min = uvMin;
  uvView.acc.max = uvMax;

  if (prim.indices !== undefined) {
    const idxView = getAccessorView(prim.indices);
    const readIdx = (k) => {
      const off = idxView.byteOffset + k * idxView.stride;
      if (idxView.acc.componentType === 5123) return binBuf.readUInt16LE(off);
      if (idxView.acc.componentType === 5125) return binBuf.readUInt32LE(off);
      return binBuf.readUInt8(off);
    };
    for (let k = 0; k + 2 < idxView.acc.count; k += 3) {
      const a = uvs[readIdx(k)];
      const b = uvs[readIdx(k + 1)];
      const c = uvs[readIdx(k + 2)];
      if (a && b && c) svgTriangles.push([a, b, c]);
    }
  }
}

// 3. Re-pack GLB with updated JSON (accessor min/max) + BIN buffer
let jsonBytes = Buffer.from(JSON.stringify(gltf), "utf8");
const jsonPad = (4 - (jsonBytes.length % 4)) % 4;
if (jsonPad > 0) jsonBytes = Buffer.concat([jsonBytes, Buffer.alloc(jsonPad, 0x20)]);

let binBytes = binBuf;
const binPad = (4 - (binBytes.length % 4)) % 4;
if (binPad > 0) binBytes = Buffer.concat([binBytes, Buffer.alloc(binPad, 0x00)]);

const totalLen = 12 + 8 + jsonBytes.length + 8 + binBytes.length;
const out = Buffer.alloc(totalLen);
out.write("glTF", 0, "ascii");
out.writeUInt32LE(2, 4);
out.writeUInt32LE(totalLen, 8);
out.writeUInt32LE(jsonBytes.length, 12);
out.writeUInt32LE(0x4e4f534a, 16);
jsonBytes.copy(out, 20);
const binOutOffset = 20 + jsonBytes.length;
out.writeUInt32LE(binBytes.length, binOutOffset);
out.writeUInt32LE(0x004e4942, binOutOffset + 4);
binBytes.copy(out, binOutOffset + 8);

fs.mkdirSync(path.dirname(path.resolve(outputGlb)), { recursive: true });
fs.writeFileSync(outputGlb, out);

// 4. Write 1024x1024 UV template SVG for Kaif
const S = 1024;
const polys = svgTriangles
  .map(
    ([a, b, c]) =>
      `<polygon points="${(a[0] * S).toFixed(1)},${(a[1] * S).toFixed(1)} ${(b[0] * S).toFixed(1)},${(b[1] * S).toFixed(1)} ${(c[0] * S).toFixed(1)},${(c[1] * S).toFixed(1)}" />`
  )
  .join("\n    ");

const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${S}" height="${S}" viewBox="0 0 ${S} ${S}">
  <rect width="${S}" height="${S}" fill="#141824" />
  <g stroke="#2a334a" stroke-width="1" stroke-dasharray="6,6">
    <line x1="${S / 2}" y1="0" x2="${S / 2}" y2="${S}" />
    <line x1="0" y1="${S / 2}" x2="${S}" y2="${S / 2}" />
    <rect x="${(margin * S).toFixed(1)}" y="${(margin * S).toFixed(1)}" width="${((1 - 2 * margin) * S).toFixed(1)}" height="${((1 - 2 * margin) * S).toFixed(1)}" fill="none" />
  </g>
  <g fill="#f59e0b" fill-opacity="0.12" stroke="#f8fafc" stroke-width="1.5" stroke-linejoin="round">
    ${polys}
  </g>
  <g font-family="sans-serif" font-size="22" font-weight="bold" fill="#94a3b8" text-anchor="middle">
    <text x="${S / 2}" y="38">NOSE (TOP) — extend paint 12–16 px past UV edges for mipmap bleed</text>
    <text x="${S / 2}" y="${S - 18}">TAIL (BOTTOM) — symmetric front &amp; back planar UV (${S}×${S})</text>
  </g>
</svg>
`;

fs.mkdirSync(path.dirname(path.resolve(templateSvg)), { recursive: true });
fs.writeFileSync(templateSvg, svg, "utf8");

console.log(`OK planar UV written to ${outputGlb} (${svgTriangles.length} tris) and template ${templateSvg}`);
