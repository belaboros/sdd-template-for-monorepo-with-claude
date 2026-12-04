"""Keep the uv workspace member list in step with the Python packages (ADR-0021).

uv stops on any folder its member globs match that has no pyproject.toml: libs/contracts, an
app scaffolded before its code exists, an app in another language. So the root pyproject.toml
lists the members explicitly, and this script writes that list from the apps/*/ and libs/*/
folders that have a pyproject.toml. It exits 1 when it changed the list or when uv.lock is out
of date, so the commit stops until both are staged.
"""

import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT_TOML = Path("pyproject.toml")
BLOCK = re.compile(r"(\[tool\.uv\.workspace\][^\[]*?)members = \[[^\]]*\]", re.DOTALL)


def members() -> list[str]:
    found = [p for d in ("apps", "libs") for p in sorted(Path(d).glob("*/pyproject.toml"))]
    return [p.parent.as_posix() for p in found]


def render(names: list[str]) -> str:
    if not names:
        return "members = []"
    lines = "".join(f'    "{n}",\n' for n in names)
    return f"members = [\n{lines}]"


def lock_is_current() -> bool:
    uv = shutil.which("uv")
    if uv is None:  # CI installs uv before the hooks; locally the guard hook asks for it
        return True
    # S603: a fixed argument list, no shell, no user input.
    return subprocess.run([uv, "lock", "--check", "--quiet"], check=False).returncode == 0  # noqa: S603


def main() -> int:
    text = ROOT_TOML.read_text(encoding="utf-8")
    if not BLOCK.search(text):
        print("pyproject.toml has no [tool.uv.workspace] members list", file=sys.stderr)
        return 1
    new = BLOCK.sub(lambda m: m.group(1) + render(members()), text, count=1)
    rc = 0
    if new != text:
        ROOT_TOML.write_text(new, encoding="utf-8")
        print("Updated the uv workspace members in pyproject.toml.")
        rc = 1
    if not lock_is_current():
        print("uv.lock is out of date: run `uv lock`.")
        rc = 1
    if rc:
        print("Stage pyproject.toml and uv.lock, then commit again.")
    return rc


if __name__ == "__main__":
    sys.exit(main())
