"""Boundary and cycle check for Python (ADR-0006), generated from the components.json files.

Builds import-linter contracts at run time, so they are never maintained by hand, and runs
lint-imports on them. Usage: check_boundaries.py (from the repo root).
"""

import json
import subprocess  # noqa: S404  # runs lint-imports with a fixed argument list
import sys
import tempfile
from pathlib import Path
from typing import Any

ROOT = Path.cwd()
Component = dict[str, Any]
Entry = tuple[str, Component, Path]  # (module, component, package dir)


def package_dir(component: Component) -> Path | None:
    """The source package of a system-level app or library, if it has Python code."""
    name = str(component["name"])
    base = "apps" if component.get("kind") == "app" else "libs"
    pkg = ROOT / base / name / "src" / name.replace("-", "_")
    return pkg if (pkg / "__init__.py").exists() else None


def module_of(path: str) -> str:
    """apps/web/src/web/ui/** -> web.ui; libs/core/src/core/__init__.py -> core."""
    rel = path.removesuffix("/**").removesuffix(".py").removesuffix("/__init__")
    return rel.split("/src/", 1)[1].replace("/", ".")


def submodules(pkg: Path, module: str) -> set[str]:
    found = set()
    for py in pkg.rglob("*.py"):
        parts = py.relative_to(pkg).with_suffix("").parts
        if parts[-1] == "__init__":
            parts = parts[:-1]
        if parts:
            found.add(".".join((module, *parts)))
    return found


def forbidden(name: str, source: str, targets: set[str]) -> str:
    lines = "\n    ".join(sorted(targets))
    return (
        f"[importlinter:contract:{name}]\nname = {name}\ntype = forbidden\n"
        f"source_modules =\n    {source}\nforbidden_modules =\n    {lines}\n"
        "allow_indirect_imports = True\n"
    )


def pair_contract(level: str, source: Entry, target: Entry) -> str | None:
    """The contract for source importing target: forbidden, internals only, or none."""
    mod, comp, _ = source
    tmod, tcomp, tpkg = target
    label = f"{level}:{comp['name']}->{tcomp['name']}"
    if tcomp["name"] not in comp.get("mayDependOn", []) or tcomp.get("kind") == "app":
        return forbidden(label, mod, {tmod})
    public = {module_of(str(p)) for p in tcomp.get("public", [])}
    inner = submodules(tpkg, tmod) - public if public else set()
    return forbidden(f"{label}:internal", mod, inner) if inner else None


def level_contracts(level: str, entries: list[Entry]) -> list[str]:
    pairs = (pair_contract(level, s, t) for s in entries for t in entries if s is not t)
    return [c for c in pairs if c]


def app_contracts(entry: Entry) -> list[str]:
    """Contracts between the components of one app, from its own components.json."""
    mod, comp, _ = entry
    app_map = ROOT / "apps" / str(comp["name"]) / "docs/architecture/components.json"
    if comp.get("kind") != "app" or not app_map.exists():
        return []
    inner = json.loads(app_map.read_text())["components"]
    subs = [
        (module_of(str(c["paths"][0])), c, ROOT / str(c["paths"][0]).removesuffix("/**"))
        for c in inner
    ]
    return level_contracts(mod, subs)


def contracts(entries: list[Entry]) -> list[str]:
    out = level_contracts("system", entries)
    apps = [m for m, c, _ in entries if c.get("kind") == "app"]
    if len(apps) > 1:
        modules = "\n    ".join(apps)
        out.append(
            "[importlinter:contract:apps-independent]\nname = apps never import each other\n"
            f"type = independence\nmodules =\n    {modules}\n"
        )
    for entry in entries:
        mod = entry[0]
        out.append(
            f"[importlinter:contract:{mod}-acyclic]\nname = no cycles in {mod}\n"
            f"type = acyclic_siblings\nancestors =\n    {mod}\n"
        )
        out += app_contracts(entry)
    return out


def main() -> int:
    system = json.loads((ROOT / "docs/architecture/components.json").read_text())["components"]
    entries = [(p.name, c, p) for c in system if (p := package_dir(c))]
    if not entries:
        print("No Python components yet: no boundaries to check.")
        return 0
    roots = "\n    ".join(m for m, _, _ in entries)
    config = f"[importlinter]\nroot_packages =\n    {roots}\n\n" + "\n".join(contracts(entries))
    lint = Path(sys.executable).with_name("lint-imports")
    with tempfile.TemporaryDirectory() as tmp:
        ini = Path(tmp) / "importlinter.ini"
        ini.write_text(config)
        return subprocess.run([str(lint), str(ini)], check=False).returncode  # noqa: S603


if __name__ == "__main__":
    sys.exit(main())
