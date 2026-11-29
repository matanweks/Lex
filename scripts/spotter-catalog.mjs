#!/usr/bin/env node
// Builds what Spotter takes from the design (Spotter/web-source/spotter.html):
//
//   node scripts/spotter-catalog.mjs
//
// - Spotter/Core/Sources/SpotterCore/Resources/catalog.json: which movement demo each Hevy
//   exercise uses, the no-weights version of each movement, the technique notes and the
//   cool-down stretches.
// - Spotter/App/Web/rigs.js: the 3D movement demos (the design's three.js engine, unchanged),
//   which App/Web/demo.html runs inside the app.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const html = readFileSync(join(root, "Spotter/web-source/spotter.html"), "utf8");
const out = join(root, "Spotter/Core/Sources/SpotterCore/Resources/catalog.json");

// The value of `const NAME=…;` in the page's script, evaluated on its own.
function value(name) {
  const start = html.indexOf(`const ${name}=`);
  if (start < 0) throw new Error(`spotter-catalog: the design has no const ${name}`);
  let i = start + `const ${name}=`.length, depth = 0, quote = null;
  for (; i < html.length; i++) {
    const c = html[i];
    if (quote) { if (c === "\\") i++; else if (c === quote) quote = null; continue; }
    if (c === "'" || c === '"' || c === "`") quote = c;
    else if ("[{(".includes(c)) depth++;
    else if ("]})".includes(c)) depth--;
    else if (c === ";" && depth === 0) break;
  }
  return Function(`return (${html.slice(start + `const ${name}=`.length, i)});`)();
}

const LIB = value("LIB"), BWMAP = value("BWMAP"), TECH = value("TECH"), PNAME = value("PNAME");
const STRETCH = value("STRETCH"), STRETCH_L = value("STRETCH_L");

const rigs = {};
for (const [rig, name] of Object.entries(PNAME)) {
  const t = TECH[rig];
  if (!t) throw new Error(`spotter-catalog: no technique notes for ${rig}`);
  rigs[rig] = { name, cues: t.cues, mistake: t.mistake, muscles: t.muscles, tempo: t.tempo };
}
const library = LIB.map(([title, group, rig, weight, close]) => ({ title, group, rig: rig ?? null, weight: weight ?? 0, close: !!close }));
for (const row of library) if (row.rig && !rigs[row.rig]) throw new Error(`spotter-catalog: ${row.title} uses unknown demo ${row.rig}`);
const bodyweight = Object.fromEntries(Object.entries(BWMAP).map(([rig, [title, to, sets, reps]]) => [rig, { title, rig: to, sets, reps }]));
const stretch = (rows) => rows.map(([name, duration]) => ({ name, duration }));

mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, JSON.stringify({ rigs, library, bodyweight, stretches: { upper: stretch(STRETCH), lower: stretch(STRETCH_L) } }, null, 1) + "\n");
console.log(`Wrote ${out.slice(root.length + 1)}: ${Object.keys(rigs).length} demos, ${library.length} exercises, ${Object.keys(bodyweight).length} no-weights swaps`);

// The 3D engine: from the movement-demos comment to the end of `const G3=(function(){…})();`.
const engineStart = html.indexOf("/* ---------- movement demos");
const g3 = html.indexOf("const G3=(function(){", engineStart);
const engineEnd = html.indexOf("\n})();", g3);
if (engineStart < 0 || g3 < 0 || engineEnd < 0) throw new Error("spotter-catalog: can't find the 3D engine in the design");
const rigsOut = join(root, "Spotter/App/Web/rigs.js");
writeFileSync(rigsOut, "// Spotter's 3D movement demos: made from Spotter/web-source/spotter.html by scripts/spotter-catalog.mjs.\n" +
  "// Don't edit here; change the design and run the script.\n" +
  html.slice(engineStart, engineEnd + "\n})();".length) + "\nwindow.G3 = G3;\n");
console.log(`Wrote ${rigsOut.slice(root.length + 1)}`);
