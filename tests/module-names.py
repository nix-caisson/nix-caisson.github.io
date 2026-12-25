# SPDX-License-Identifier: MIT
#
# Fails when the docs name a module of caisson that caisson does not
# have.
#
#   python3 tests/module-names.py <root> <caisson source>
#
# The names checked are in the prose of the Markdown files under docs/,
# outside fenced code blocks, in three forms:
#
# - A registry entry `modules.<class>."caisson/<name>"` must be a
#   directory modules/<class>/<name> in the caisson source. caisson
#   registers each directory under modules/<class>/ as the module
#   `<name>` of that class.
# - A bare name `caisson/<name>` in backticks must be a module of some
#   class, a library overlay under lib-overlays/, or an input of the
#   caisson flake. Each of these is written `caisson/<name>` in a flake
#   that lists caisson.
# - A path `modules/<class>/<name>` in backticks, in a file under
#   docs/reference/, must be a file or directory in the caisson source.
#   The guides use such paths for the files of an example project, so
#   the paths there are left out. A path whose class is not a directory
#   under modules/ in the caisson source names a file of another
#   project, and so do the paths in `ELSEWHERE`. A brace list such as
#   `modules/{a,b}/c` names one path for each member.

import itertools
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
caisson = pathlib.Path(sys.argv[2])

ELSEWHERE = {
    # hjem
    "modules/nixos/systemd.nix",
}

modules = caisson / "modules"
module_names = {p.name for p in modules.glob("*/*") if p.is_dir()}
overlay_names = {p.name for p in (caisson / "lib-overlays").iterdir() if p.is_dir()}
lock = json.loads((caisson / "flake.lock").read_text())
input_names = set(lock["nodes"][lock["root"]]["inputs"])
bare_names = module_names | overlay_names | input_names

ENTRY = re.compile(r'modules\.([A-Za-z0-9_-]+)\."caisson/([A-Za-z0-9_-]+)"')
BARE = re.compile(r"`caisson/([A-Za-z0-9_-]+)`")
PATH = re.compile(r"`(modules/[A-Za-z0-9_.{},/-]+)`")
BRACES = re.compile(r"\{([^{}]*)\}")


def expand(path):
    parts = BRACES.split(path)
    # Odd parts are the members of a brace list.
    choices = [p.split(",") if i % 2 else [p] for i, p in enumerate(parts)]
    return ["".join(c) for c in itertools.product(*choices)]


def prose(path):
    fence = False
    for number, line in enumerate(path.read_text().splitlines(), 1):
        if line.lstrip().startswith("```"):
            fence = not fence
            continue
        if not fence:
            yield number, line


failures = []
for md in sorted((root / "docs").rglob("*.md")):
    name = md.relative_to(root)
    reference = name.parts[:2] == ("docs", "reference")
    for number, line in prose(md):
        where = f"{name}:{number}"
        for cls, module in ENTRY.findall(line):
            if not (modules / cls / module).is_dir():
                failures.append(f"{where}: no module {module} of the class {cls}")
        for bare in BARE.findall(line):
            if bare not in bare_names:
                failures.append(f"{where}: no module, library overlay, or input {bare}")
        if not reference:
            continue
        for written in PATH.findall(line):
            for path in expand(written):
                path = path.rstrip("/")
                cls = path.split("/")[1]
                if not (modules / cls).is_dir() or path in ELSEWHERE:
                    continue
                if not (caisson / path).exists():
                    failures.append(f"{where}: no path {path}")

for failure in failures:
    print(failure)
if failures:
    print(f"{len(failures)} names that caisson does not have")
    sys.exit(1)
print("every name of caisson that the docs give exists")
