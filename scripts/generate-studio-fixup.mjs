#!/usr/bin/env node
// Generates `scripts/studio-fixup-assets.luau` from `assets/3d/manifest.json` and every
// built GLB under `assets/3d/build/{props,kites,creatures,spools}/*.glb`.
//
// Usage:
//   node scripts/generate-studio-fixup.mjs

import fs from "node:fs";
import path from "node:path";

const ROOT = path.resolve(process.cwd());
const ASSETS_3D = path.join(ROOT, "assets", "3d");
const BUILD_DIR = path.join(ASSETS_3D, "build");
const MANIFEST_PATH = path.join(ASSETS_3D, "manifest.json");
const OUT_LUAU_PATH = path.join(ROOT, "scripts", "studio-fixup-assets.luau");

const CATEGORIES = [
  { dir: "props", folder: "Props" },
  { dir: "kites", folder: "Kites" },
  { dir: "creatures", folder: "Creatures" },
  { dir: "spools", folder: "Spools" },
];

const WALKABLE_MODELS = [
  "HarborIsland",
  "BreezeIsland",
  "CloudIsland",
  "StormIsland",
  "AuroraIsland",
  "PierDeckIslet",
  "LighthouseHeadland",
  "SpawnPlazaDeck",
  "PetYard",
  "TrainingDeckPlatform",
  "Footbridge",
  "PierSegment",
];

const NON_COLLIDE_PARTS = [
  "rail_east",
  "rail_west",
  "rail_posts",
  "waterfall",
  "clouds",
  "vines",
  "stalactites",
];

function readGlbJson(glbPath) {
  const buf = fs.readFileSync(glbPath);
  if (buf.length < 20 || buf.toString("ascii", 0, 4) !== "glTF") {
    throw new Error(`Invalid GLB header in ${glbPath}`);
  }
  const jsonLen = buf.readUInt32LE(12);
  return JSON.parse(buf.subarray(20, 20 + jsonLen).toString("utf8"));
}

function linearToSrgbByte(c) {
  const clamped = Math.max(0, Math.min(1, Number.isFinite(c) ? c : 1));
  const srgb =
    clamped <= 0.0031308
      ? 12.92 * clamped
      : 1.055 * Math.pow(clamped, 1 / 2.4) - 0.055;
  return Math.max(0, Math.min(255, Math.round(srgb * 255)));
}

function snakeToPascal(str) {
  return str
    .split("_")
    .filter(Boolean)
    .map((seg) => seg.charAt(0).toUpperCase() + seg.slice(1))
    .join("");
}

function luauString(str) {
  return JSON.stringify(str);
}

function formatNumber(n) {
  return Number.isInteger(n) ? String(n) : String(n);
}

function loadManifestIndex() {
  const index = new Map();
  if (!fs.existsSync(MANIFEST_PATH)) {
    return index;
  }
  const manifest = JSON.parse(fs.readFileSync(MANIFEST_PATH, "utf8"));
  for (const entry of manifest.assets || []) {
    if (!entry.source || !entry.name) continue;
    const key = entry.source.replace(/\\/g, "/").replace(/\.sculta$/i, "");
    index.set(key, {
      name: entry.name,
      category: entry.category || "Props",
    });
  }
  return index;
}

function extractGlbSpecs(glbPath) {
  const gltf = readGlbJson(glbPath);
  const nodes = gltf.nodes || [];
  const meshes = gltf.meshes || [];
  const materials = gltf.materials || [];

  const parts = [];
  const seen = new Set();

  for (const node of nodes) {
    if (node.mesh === undefined) continue;
    const mesh = meshes[node.mesh];
    if (!mesh) continue;

    const partName = node.name || mesh.name || `part_${node.mesh}`;
    if (seen.has(partName)) continue;
    seen.add(partName);

    const prim = (mesh.primitives || [])[0];
    const mat =
      prim && prim.material !== undefined ? materials[prim.material] : null;
    const pbr = (mat && mat.pbrMetallicRoughness) || {};
    const bcf = Array.isArray(pbr.baseColorFactor)
      ? pbr.baseColorFactor
      : [1, 1, 1, 1];

    const r = linearToSrgbByte(bcf[0] ?? 1);
    const g = linearToSrgbByte(bcf[1] ?? 1);
    const b = linearToSrgbByte(bcf[2] ?? 1);
    const alpha = bcf[3] ?? 1;

    const isBlend = (mat && mat.alphaMode === "BLEND") || alpha < 0.99;
    const transparency = isBlend
      ? Math.max(0, Math.min(1, Math.round((1 - alpha) * 100) / 100))
      : 0;

    const ef = mat && mat.emissiveFactor;
    const hasEmissive =
      Array.isArray(ef) && (ef[0] > 0 || ef[1] > 0 || ef[2] > 0);
    const isGlow = hasEmissive || partName.toLowerCase().startsWith("glow_");
    const isMetal = (pbr.metallicFactor ?? 0) >= 0.5;

    parts.push({
      name: partName,
      r,
      g,
      b,
      t: transparency,
      glow: isGlow,
      metal: isMetal,
    });
  }

  parts.sort((a, b) => a.name.localeCompare(b.name));
  return parts;
}

function scanAllAssets() {
  const manifestIndex = loadManifestIndex();
  const byFolder = new Map();
  for (const cat of CATEGORIES) {
    byFolder.set(cat.folder, new Map());
  }

  let totalGlbs = 0;
  let totalParts = 0;
  let blendParts = 0;
  let glowParts = 0;
  let metalParts = 0;
  let manifestMatched = 0;
  let inferredNames = 0;

  for (const cat of CATEGORIES) {
    const dirPath = path.join(BUILD_DIR, cat.dir);
    if (!fs.existsSync(dirPath)) continue;

    const files = fs
      .readdirSync(dirPath)
      .filter((f) => f.endsWith(".glb"))
      .sort();

    for (const file of files) {
      const base = file.replace(/\.glb$/i, "");
      const sourceKey = `${cat.dir}/${base}`;
      const manifestEntry = manifestIndex.get(sourceKey);

      const folder = manifestEntry ? manifestEntry.category : cat.folder;
      const modelName = manifestEntry ? manifestEntry.name : snakeToPascal(base);

      if (manifestEntry) {
        manifestMatched += 1;
      } else {
        inferredNames += 1;
      }

      if (!byFolder.has(folder)) {
        byFolder.set(folder, new Map());
      }

      const glbPath = path.join(dirPath, file);
      const parts = extractGlbSpecs(glbPath);

      totalGlbs += 1;
      totalParts += parts.length;
      for (const p of parts) {
        if (p.t > 0) blendParts += 1;
        if (p.glow) glowParts += 1;
        if (p.metal) metalParts += 1;
      }

      byFolder.get(folder).set(modelName, parts);
    }
  }

  return {
    byFolder,
    stats: {
      totalGlbs,
      totalParts,
      blendParts,
      glowParts,
      metalParts,
      manifestMatched,
      inferredNames,
    },
  };
}

function generateLuau(byFolder, stats) {
  const lines = [];

  lines.push("--!strict");
  lines.push(
    "-- AUTO-GENERATED by `node scripts/generate-studio-fixup.mjs` — DO NOT EDIT BY HAND."
  );
  lines.push(
    `-- Scanned ${stats.totalGlbs} GLB models (${stats.totalParts} parts: ${stats.glowParts} glow, ${stats.metalParts} metal, ${stats.blendParts} translucent).`
  );
  lines.push("--");
  lines.push(
    "-- Run in Roblox Studio Edit Mode (Command Bar or Studio MCP `execute_luau`)."
  );
  lines.push(
    "-- Idempotent: safe to re-run after importing or re-uploading any Sculta asset."
  );
  lines.push("");
  lines.push('local ChangeHistoryService = game:GetService("ChangeHistoryService")');
  lines.push('local ReplicatedStorage = game:GetService("ReplicatedStorage")');
  lines.push("");
  lines.push("type PartSpec = {");
  lines.push("\tr: number,");
  lines.push("\tg: number,");
  lines.push("\tb: number,");
  lines.push("\tt: number,");
  lines.push("\tglow: boolean,");
  lines.push("\tmetal: boolean,");
  lines.push("}");
  lines.push("");
  lines.push("local TARGET_FOLDERS: { string } = {");
  for (const cat of CATEGORIES) {
    lines.push(`\t${luauString(cat.folder)},`);
  }
  lines.push("}");
  lines.push("");
  lines.push("local WALKABLE_MODELS: { [string]: boolean } = {");
  for (const modelName of WALKABLE_MODELS) {
    lines.push(`\t[${luauString(modelName)}] = true,`);
  }
  lines.push("}");
  lines.push("");
  lines.push("local NON_COLLIDE_PARTS: { [string]: boolean } = {");
  for (const partName of NON_COLLIDE_PARTS) {
    lines.push(`\t[${luauString(partName)}] = true,`);
  }
  lines.push("}");
  lines.push("");
  lines.push("-- Extracted sRGB colours, alpha transparency, emissive glow, and metallic flags per GLB.");
  lines.push("local ASSET_SPECS: { [string]: { [string]: { [string]: PartSpec } } } = {");

  for (const cat of CATEGORIES) {
    const modelsMap = byFolder.get(cat.folder);
    lines.push(`\t[${luauString(cat.folder)}] = {`);
    if (modelsMap) {
      const sortedNames = Array.from(modelsMap.keys()).sort();
      for (const modelName of sortedNames) {
        const parts = modelsMap.get(modelName);
        lines.push(`\t\t[${luauString(modelName)}] = {`);
        for (const p of parts) {
          lines.push(
            `\t\t\t[${luauString(p.name)}] = { r = ${p.r}, g = ${p.g}, b = ${p.b}, t = ${formatNumber(p.t)}, glow = ${p.glow}, metal = ${p.metal} },`
          );
        }
        lines.push("\t\t},");
      }
    }
    lines.push("\t},");
  }

  lines.push("}");
  lines.push("");
  lines.push("local function isNonCollideAccent(partName: string): boolean");
  lines.push("\tlocal lower = string.lower(partName)");
  lines.push('\tif NON_COLLIDE_PARTS[lower] or string.sub(lower, 1, 5) == "glow_" then');
  lines.push("\t\treturn true");
  lines.push("\tend");
  lines.push("\treturn false");
  lines.push("end");
  lines.push("");
  lines.push("local function buildLowerLookup(specMap: { [string]: PartSpec }): ({ [string]: PartSpec }, PartSpec?, number)");
  lines.push("\tlocal lowerMap: { [string]: PartSpec } = {}");
  lines.push("\tlocal singleSpec: PartSpec? = nil");
  lines.push("\tlocal count = 0");
  lines.push("\tfor key, spec in specMap do");
  lines.push("\t\tlowerMap[string.lower(key)] = spec");
  lines.push("\t\tsingleSpec = spec");
  lines.push("\t\tcount += 1");
  lines.push("\tend");
  lines.push("\treturn lowerMap, singleSpec, count");
  lines.push("end");
  lines.push("");
  lines.push("local function collectBaseParts(root: Instance): { BasePart }");
  lines.push("\tlocal parts: { BasePart } = {}");
  lines.push('\tif root:IsA("BasePart") then');
  lines.push("\t\ttable.insert(parts, root)");
  lines.push("\tend");
  lines.push("\tfor _, desc in root:GetDescendants() do");
  lines.push('\t\tif desc:IsA("BasePart") then');
  lines.push("\t\t\ttable.insert(parts, desc)");
  lines.push("\t\tend");
  lines.push("\tend");
  lines.push("\treturn parts");
  lines.push("end");
  lines.push("");
  lines.push('local assetsRoot = ReplicatedStorage:FindFirstChild("Assets")');
  lines.push('if not assetsRoot or not assetsRoot:IsA("Folder") then');
  lines.push('\terror("[StudioFixupAssets] Missing ReplicatedStorage/Assets folder!")');
  lines.push("end");
  lines.push("");
  lines.push("pcall(function()");
  lines.push('\tChangeHistoryService:SetWaypoint("Before Sculta Asset Fixup")');
  lines.push("end)");
  lines.push("");
  lines.push("local modelsProcessed = 0");
  lines.push("local pivotsFixed = 0");
  lines.push("local pivotsAlreadyFixed = 0");
  lines.push("local partsRestored = 0");
  lines.push("local glowPartsSet = 0");
  lines.push("local metalPartsSet = 0");
  lines.push("local translucentPartsSet = 0");
  lines.push("local packageLinksRemoved = 0");
  lines.push("local collisionPreciseSet = 0");
  lines.push("local collisionPreciseSkipped = 0");
  lines.push("local nonCollideAccentsSet = 0");
  lines.push("local unmappedAssets: { string } = {}");
  lines.push("");
  lines.push("for _, folderName in TARGET_FOLDERS do");
  lines.push("\tlocal folder = assetsRoot:FindFirstChild(folderName)");
  lines.push("\tif not folder then");
  lines.push("\t\tcontinue");
  lines.push("\tend");
  lines.push("\tlocal folderSpecs = ASSET_SPECS[folderName] or {}");
  lines.push("");
  lines.push("\tfor _, asset in folder:GetChildren() do");
  lines.push('\t\tif not asset:IsA("PVInstance") then');
  lines.push("\t\t\tcontinue");
  lines.push("\t\tend");
  lines.push("\t\tmodelsProcessed += 1");
  lines.push("");
  lines.push("\t\t-- 1. Strip PackageLinks so assets stay clean local templates");
  lines.push("\t\tfor _, desc in asset:GetDescendants() do");
  lines.push('\t\t\tif desc:IsA("PackageLink") then');
  lines.push("\t\t\t\tdesc:Destroy()");
  lines.push("\t\t\t\tpackageLinksRemoved += 1");
  lines.push("\t\t\tend");
  lines.push("\t\tend");
  lines.push("");
  lines.push("\t\t-- 2. Rotate WorldPivot 180 deg about Y ONCE (guarded by ScultaPivotFixed)");
  lines.push('\t\tif asset:GetAttribute("ScultaPivotFixed") ~= true then');
  lines.push('\t\t\tif asset:IsA("Model") then');
  lines.push("\t\t\t\tif asset.PrimaryPart then");
  lines.push("\t\t\t\t\tasset.PrimaryPart.PivotOffset = asset.PrimaryPart.PivotOffset * CFrame.Angles(0, math.pi, 0)");
  lines.push("\t\t\t\telse");
  lines.push("\t\t\t\t\tasset.WorldPivot = asset:GetPivot() * CFrame.Angles(0, math.pi, 0)");
  lines.push("\t\t\t\tend");
  lines.push('\t\t\telseif asset:IsA("BasePart") then');
  lines.push("\t\t\t\tasset.PivotOffset = asset.PivotOffset * CFrame.Angles(0, math.pi, 0)");
  lines.push("\t\t\tend");
  lines.push('\t\t\tasset:SetAttribute("ScultaPivotFixed", true)');
  lines.push("\t\t\tpivotsFixed += 1");
  lines.push("\t\telse");
  lines.push("\t\t\tpivotsAlreadyFixed += 1");
  lines.push("\t\tend");
  lines.push("");
  lines.push("\t\t-- 3. Restore sRGB colours, alpha transparency, materials, anchoring, and collisions");
  lines.push("\t\tlocal modelSpecs = folderSpecs[asset.Name]");
  lines.push("\t\tlocal lowerSpecs: { [string]: PartSpec } = {}");
  lines.push("\t\tlocal singleSpec: PartSpec? = nil");
  lines.push("\t\tlocal specCount = 0");
  lines.push("\t\tif modelSpecs then");
  lines.push("\t\t\tlowerSpecs, singleSpec, specCount = buildLowerLookup(modelSpecs)");
  lines.push("\t\telse");
  lines.push('\t\t\ttable.insert(unmappedAssets, `{folderName}/{asset.Name}`)');
  lines.push("\t\tend");
  lines.push("");
  lines.push("\t\tlocal isWalkable = WALKABLE_MODELS[asset.Name] == true");
  lines.push("\t\tlocal parts = collectBaseParts(asset)");
  lines.push("\t\tfor _, part in parts do");
  lines.push("\t\t\tpart.Anchored = true");
  lines.push("");
  lines.push("\t\t\tlocal spec: PartSpec? = nil");
  lines.push("\t\t\tif modelSpecs then");
  lines.push("\t\t\t\tspec = modelSpecs[part.Name] or lowerSpecs[string.lower(part.Name)]");
  lines.push("\t\t\t\tif not spec and specCount == 1 and #parts == 1 then");
  lines.push("\t\t\t\t\tspec = singleSpec");
  lines.push("\t\t\t\tend");
  lines.push("\t\t\tend");
  lines.push("");
  lines.push("\t\t\tif spec then");
  lines.push("\t\t\t\tpart.Color = Color3.fromRGB(spec.r, spec.g, spec.b)");
  lines.push("\t\t\t\tpart.Transparency = spec.t");
  lines.push("\t\t\t\tif spec.t > 0 then");
  lines.push("\t\t\t\t\ttranslucentPartsSet += 1");
  lines.push("\t\t\t\tend");
  lines.push("\t\t\t\tif spec.glow then");
  lines.push("\t\t\t\t\tpart.Material = Enum.Material.Neon");
  lines.push('\t\t\t\t\tpart:SetAttribute("PreserveMaterial", true)');
  lines.push("\t\t\t\t\tglowPartsSet += 1");
  lines.push("\t\t\t\telseif spec.metal then");
  lines.push("\t\t\t\t\tpart.Material = Enum.Material.Metal");
  lines.push("\t\t\t\t\tmetalPartsSet += 1");
  lines.push("\t\t\t\telse");
  lines.push("\t\t\t\t\tpart.Material = Enum.Material.SmoothPlastic");
  lines.push("\t\t\t\tend");
  lines.push("\t\t\t\tpartsRestored += 1");
  lines.push('\t\t\telseif string.sub(string.lower(part.Name), 1, 5) == "glow_" then');
  lines.push("\t\t\t\tpart.Material = Enum.Material.Neon");
  lines.push('\t\t\t\tpart:SetAttribute("PreserveMaterial", true)');
  lines.push("\t\t\t\tglowPartsSet += 1");
  lines.push("\t\t\tend");
  lines.push("");
  lines.push("\t\t\tif isNonCollideAccent(part.Name) then");
  lines.push("\t\t\t\tpart.CanCollide = false");
  lines.push("\t\t\t\tnonCollideAccentsSet += 1");
  lines.push('\t\t\telseif isWalkable and part:IsA("MeshPart") then');
  lines.push("\t\t\t\tlocal ok = pcall(function()");
  lines.push("\t\t\t\t\t(part :: any).CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition");
  lines.push("\t\t\t\tend)");
  lines.push("\t\t\t\tif ok then");
  lines.push("\t\t\t\t\tcollisionPreciseSet += 1");
  lines.push("\t\t\t\telse");
  lines.push("\t\t\t\t\tcollisionPreciseSkipped += 1");
  lines.push("\t\t\t\tend");
  lines.push("\t\t\tend");
  lines.push("\t\tend");
  lines.push("\tend");
  lines.push("end");
  lines.push("");
  lines.push("pcall(function()");
  lines.push('\tChangeHistoryService:SetWaypoint("Sculta Asset Fixup Complete")');
  lines.push("end)");
  lines.push("");
  lines.push('print("=========================================================================")');
  lines.push('print("[StudioFixupAssets] Sculta asset fix-up complete!")');
  lines.push('print(`  * Models processed        : {modelsProcessed}`)');
  lines.push('print(`  * Pivots rotated 180 deg  : {pivotsFixed} (already fixed: {pivotsAlreadyFixed})`)');
  lines.push('print(`  * Parts restored (GLB)    : {partsRestored} (glow={glowPartsSet}, metal={metalPartsSet}, translucent={translucentPartsSet})`)');
  lines.push('print(`  * PackageLinks removed    : {packageLinksRemoved}`)');
  lines.push('print(`  * PreciseConvex meshes    : {collisionPreciseSet} (skipped: {collisionPreciseSkipped})`)');
  lines.push('print(`  * Non-collide accents     : {nonCollideAccentsSet}`)');
  lines.push("if #unmappedAssets > 0 then");
  lines.push('\twarn(`[StudioFixupAssets] {#unmappedAssets} asset(s) had no GLB spec entry: {table.concat(unmappedAssets, ", ")}`)');
  lines.push("end");
  lines.push('print("=========================================================================")');
  lines.push("");

  return lines.join("\n");
}

function main() {
  const { byFolder, stats } = scanAllAssets();
  const luau = generateLuau(byFolder, stats);
  fs.writeFileSync(OUT_LUAU_PATH, luau, "utf8");

  const folderSummary = CATEGORIES.map((c) => {
    const count = byFolder.get(c.folder)?.size || 0;
    return `${c.folder}=${count}`;
  }).join(", ");

  console.log(
    `[generate-studio-fixup] Wrote ${path.relative(ROOT, OUT_LUAU_PATH)} (${Buffer.byteLength(luau, "utf8")} bytes)`
  );
  console.log(
    `  Models: ${stats.totalGlbs} (${folderSummary}) | Manifest matched: ${stats.manifestMatched}, inferred: ${stats.inferredNames}`
  );
  console.log(
    `  Parts : ${stats.totalParts} total | glow=${stats.glowParts}, metal=${stats.metalParts}, translucent=${stats.blendParts}`
  );
}

main();
