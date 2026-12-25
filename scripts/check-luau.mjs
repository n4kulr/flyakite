import fs from "node:fs";
import path from "node:path";

const root = path.resolve(import.meta.dirname, "..");
const srcDir = path.join(root, "src");
const errors = [];

function walk(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name === "Generated") continue;
      walk(full);
      continue;
    }
    if (!entry.name.endsWith(".luau")) continue;

    const rel = path.relative(root, full).replaceAll("\\", "/");
    const text = fs.readFileSync(full, "utf8");
    if (!text.startsWith("--!strict")) {
      errors.push(`${rel}: missing --!strict header on line 1`);
    }
    const codeLines = text
      .split(/\r?\n/)
      .map((l) => l.trimEnd())
      .filter((l) => l.trim() && !l.trim().startsWith("--"));
    if (codeLines.length && /^return\s+nil$/.test(codeLines[codeLines.length - 1])) {
      errors.push(`${rel}: ModuleScript returns nil (use \`return {}\`)`);
    }
  }
}

walk(srcDir);

if (errors.length) {
  console.error(errors.join("\n"));
  process.exit(1);
}
console.log("flyakite luau checks: ok");
