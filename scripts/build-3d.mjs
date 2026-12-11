#!/usr/bin/env node
// Build & validate Sculta 3D models for flyakite (pinned sculta-3d@0.4.6).
// Usage:
//   node scripts/build-3d.mjs                                  # build all assets/3d/**/*.sculta
//   node scripts/build-3d.mjs assets/3d/creatures/pigeon.sculta

import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const SCULTA_PKG = "sculta-3d@0.4.6";
const ROOT = path.resolve(process.cwd());
const ASSETS_3D = path.join(ROOT, "assets", "3d");
const BUILD_DIR = path.join(ASSETS_3D, "build");
const PREVIEWS_DIR = path.join(ASSETS_3D, "previews");

const BUDGETS = {
  creatures: 2200,
  kites: 1500,
  props: 2500,
  spools: 400,
  vfx: 500,
};

function findScultaFiles(dir) {
  const results = [];
  if (!fs.existsSync(dir)) return results;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === "build" || entry.name === "previews" || entry.name === "uv") continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      results.push(...findScultaFiles(full));
    } else if (entry.isFile() && entry.name.endsWith(".sculta")) {
      results.push(full);
    }
  }
  return results.sort();
}

function readGlbJson(glbPath) {
  const buf = fs.readFileSync(glbPath);
  if (buf.length < 20 || buf.toString("ascii", 0, 4) !== "glTF") {
    throw new Error(`Invalid GLB header in ${glbPath}`);
  }
  const jsonLen = buf.readUInt32LE(12);
  return JSON.parse(buf.subarray(20, 20 + jsonLen).toString("utf8"));
}

// Sculta's JSON report only lists named parts, not inst() instances (e.g. wing_L / wing_R),
// so the authoritative tri count is every mesh-bearing node in the exported scene.
function countGlbTris(gltf) {
  let tris = 0;
  for (const node of gltf.nodes || []) {
    if (node.mesh === undefined) continue;
    for (const prim of gltf.meshes[node.mesh].primitives || []) {
      const acc = prim.indices !== undefined ? gltf.accessors[prim.indices] : gltf.accessors[prim.attributes.POSITION];
      tris += Math.floor(acc.count / 3);
    }
  }
  return tris;
}

function checkGlbHasUvs(gltf) {
  const missing = [];
  for (const [mIdx, mesh] of (gltf.meshes || []).entries()) {
    for (const [pIdx, prim] of (mesh.primitives || []).entries()) {
      if (!prim.attributes || prim.attributes.TEXCOORD_0 === undefined) {
        missing.push(`${mesh.name || `mesh_${mIdx}`}[prim ${pIdx}]`);
      }
    }
  }
  return missing;
}

function buildOne(filePath) {
  const absPath = path.resolve(filePath);
  const relFromAssets = path.relative(ASSETS_3D, absPath);
  const parts = relFromAssets.split(path.sep);
  const category = parts.length > 1 ? parts[0] : "props";
  const baseName = path.basename(absPath, ".sculta");
  const budget = BUDGETS[category] ?? 2000;

  const source = fs.readFileSync(absPath, "utf8");
  const errors = [];

  if (/\bunits\s*\(\s*["'](mm|cm|um|in|ft)["']\s*\)/.test(source)) {
    errors.push(`Forbidden units(...) call: author directly in 1.0 = 1 stud (no units("mm")/units("cm"))`);
  }
  if (/\bpivot\s*\(/.test(source)) {
    errors.push(`Invalid pivot() call: Sculta 0.4.6 uses inst(_limb, at=hinge, rot=..., name="...") instead`);
  }

  const outGlb = path.join(BUILD_DIR, category, `${baseName}.glb`);
  const outPng = path.join(PREVIEWS_DIR, category, `${baseName}.png`);
  fs.mkdirSync(path.dirname(outGlb), { recursive: true });
  fs.mkdirSync(path.dirname(outPng), { recursive: true });

  let raw;
  try {
    raw = execFileSync(
      "npx",
      [
        "-y",
        SCULTA_PKG,
        "eval",
        "--strict",
        "--scene",
        "--json",
        "--out",
        outGlb,
        "--render",
        outPng,
        absPath,
      ],
      { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }
    );
  } catch (err) {
    console.error(`FAIL ${relFromAssets}: Sculta eval failed`);
    if (err.stdout) console.error(err.stdout);
    if (err.stderr) console.error(err.stderr);
    return false;
  }

  const report = JSON.parse(raw);
  if (!report.ok) {
    errors.push(`Sculta returned ok=false`);
  }

  let partTris = 0;
  let minZ = Infinity;
  const partNames = Object.keys(report.parts || {});
  if (partNames.length === 0) {
    errors.push(`No exported parts found (prefix helpers with _, keep real parts unprefixed)`);
  }
  for (const name of partNames) {
    const p = report.parts[name];
    partTris += p.tris || 0;
    if (!p.watertight) errors.push(`Part "${name}" is NOT watertight`);
    if ((p.non_manifold_edges || 0) > 0 || (p.non_manifold_verts || 0) > 0) {
      errors.push(`Part "${name}" has non-manifold geometry (edges=${p.non_manifold_edges}, verts=${p.non_manifold_verts})`);
    }
    if (Array.isArray(p.bbox_min) && typeof p.bbox_min[2] === "number") {
      minZ = Math.min(minZ, p.bbox_min[2]);
    }
  }

  const gltf = readGlbJson(outGlb);
  const totalTris = Math.max(partTris, countGlbTris(gltf));
  const instTris = totalTris - partTris;

  if (category === "kites" ? totalTris >= budget : totalTris > budget) {
    errors.push(`Tri budget exceeded: ${totalTris} tris (budget: ${category === "kites" ? `<${budget}` : `<=${budget}`} for ${category})`);
  }

  const missingUvs = checkGlbHasUvs(gltf);
  if (missingUvs.length > 0) {
    errors.push(`Missing TEXCOORD_0 (add | unwrap() to every part): ${missingUvs.join(", ")}`);
  }

  const groundOffset = Number.isFinite(minZ) ? Math.max(0, -minZ) : 0;

  if (errors.length > 0) {
    console.error(`FAIL ${relFromAssets} (${totalTris} tris, ${partNames.length} parts):`);
    for (const e of errors) console.error(`  - ${e}`);
    return false;
  }

  console.log(
    `OK   ${relFromAssets} | ${totalTris}/${budget} tris (${instTris} in inst) | ${partNames.length} parts | GroundOffset=${groundOffset.toFixed(3)} | GLB=${path.relative(ROOT, outGlb)} | PNG=${path.relative(ROOT, outPng)}`
  );
  return true;
}

const targets = process.argv.slice(2).length > 0 ? process.argv.slice(2) : findScultaFiles(ASSETS_3D);

if (targets.length === 0) {
  console.log("No .sculta files found under assets/3d/ yet. Ready for Day 1 modeling.");
  process.exit(0);
}

let allOk = true;
for (const file of targets) {
  if (!buildOne(file)) allOk = false;
}
process.exit(allOk ? 0 : 1);
