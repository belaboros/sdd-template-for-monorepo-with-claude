// Boundary rules generated at run time from the components.json files at both levels (ADR-0006).
// Never edit rules here by hand: change components.json instead.
const fs = require("node:fs");
const path = require("node:path");

const read = (f) => JSON.parse(fs.readFileSync(f, "utf8"));
const toRe = (glob) =>
  "^" +
  glob
    .replace(/[.+^${}()|[\]\\]/g, "\\$&")
    .replace(/\*\*\/?/g, "@GLOBSTAR@")
    .replace(/\*/g, "[^/]*")
    .replace(/@GLOBSTAR@/g, ".*");
const any = (globs) => globs.map(toRe).join("|");

function levelRules(components, level) {
  const rules = [];
  const byName = Object.fromEntries(components.map((c) => [c.name, c]));
  for (const c of components) {
    for (const other of components) {
      if (other === c) continue;
      const allowed = (c.mayDependOn || []).includes(other.name);
      const why =
        level === "system" && other.kind === "app"
          ? "never import another app"
          : "not in mayDependOn";
      if (!allowed || other.kind === "app") {
        rules.push({
          name: `${level}:${c.name}->${other.name}`,
          comment: why,
          severity: "error",
          from: { path: any(c.paths) },
          to: { path: any(other.paths) },
        });
      } else if ((byName[other.name].public || []).length) {
        // An empty or missing `public` means no entry points listed yet: no internal rule.
        rules.push({
          name: `${level}:${c.name}->${other.name}:internal`,
          comment: "only through its public entry points",
          severity: "error",
          from: { path: any(c.paths) },
          to: { path: any(other.paths), pathNot: any(other.public) },
        });
      }
    }
  }
  return rules;
}

const root = process.cwd();
const system = read(
  path.join(root, "docs/architecture/components.json"),
).components;
let forbidden = [
  { name: "no-circular", severity: "error", from: {}, to: { circular: true } },
];
forbidden = forbidden.concat(levelRules(system, "system"));
for (const app of fs.existsSync("apps") ? fs.readdirSync("apps") : []) {
  const f = path.join(root, "apps", app, "docs/architecture/components.json");
  if (fs.existsSync(f))
    forbidden = forbidden.concat(levelRules(read(f).components, app));
}

module.exports = {
  forbidden,
  options: {
    doNotFollow: { path: "node_modules" },
    tsPreCompilationDeps: true,
    tsConfig: { fileName: "tsconfig.json" },
    enhancedResolveOptions: {
      extensions: [".ts", ".tsx", ".js", ".mjs", ".cjs"],
    },
  },
};
