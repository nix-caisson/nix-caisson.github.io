# SPDX-License-Identifier: MIT
#
# Fails when a function of a namespace that a generated page of the
# library reference shows is documented in neither the page nor
# docs/reference/lib.md, or in both. A function is documented in
# lib.md when the page's `handWritten` lists it and a heading of the
# namespace's section in lib.md names it.
#
#   python3 -I tests/lib-reference-coverage.py <entries> <namespaces> <lib.md>
#
# <entries> is the `entries.json` of the lib-reference package, the
# entries the pages show. <namespaces> is what
# tests/lib-reference-exports.nix writes: for each page and each of
# its namespaces, the functions of the evaluated namespace, the
# functions that lib.md documents (`handWritten`), and the heading of
# the namespace's section in lib.md (`libMdSection`).
#
# For each namespace, it fails on:
# - a function with no doc comment that `handWritten` does not list;
# - a function with a doc comment that `handWritten` lists;
# - a name in `handWritten` that is not a function of the namespace;
# - a name in `handWritten` that no heading of the namespace's section
#   in lib.md names;
# - a function with a doc comment that a heading of the namespace's
#   section in lib.md names.
import json
import re
import sys

entries_path, namespaces_path, lib_md_path = sys.argv[1:4]


def load(path):
    with open(path, encoding="utf-8") as stream:
        return json.load(stream)


entries = load(entries_path)
pages = load(namespaces_path)
with open(lib_md_path, encoding="utf-8") as stream:
    lib_md = stream.read().split("\n")

documented = {}
for entry in entries:
    namespace = entry["attrPath"][: -len(entry["name"]) - 1]
    documented.setdefault(namespace, set()).add(entry["name"])


def section_names(heading):
    """The names in code spans of the headings in lib.md's section
    under `heading`, up to the next heading of its level or above."""
    level = len(heading) - len(heading.lstrip("#"))
    if heading not in lib_md:
        sys.exit(f"docs/reference/lib.md has no heading {heading!r}")
    names = set()
    fence = False
    for line in lib_md[lib_md.index(heading) + 1 :]:
        if line.lstrip().startswith("```"):
            fence = not fence
            continue
        match = None if fence else re.match(r"(#+) ", line)
        if match:
            if len(match.group(1)) <= level:
                break
            names |= set(re.findall(r"`([^`]+)`", line))
    return names


failures = []
for page, namespaces in sorted(pages.items()):
    for namespace, spec in sorted(namespaces.items()):
        functions = set(spec["functions"])
        hand_written = set(spec["handWritten"])
        commented = documented.get(namespace, set())
        for name in sorted(functions - commented - hand_written):
            failures.append(f"{namespace}.{name} has no doc comment, and {page}'s handWritten does not list it")
        for name in sorted(commented & hand_written):
            failures.append(f"{namespace}.{name} has a doc comment, and {page}'s handWritten lists it")
        for name in sorted(hand_written - functions):
            failures.append(f"{page}'s handWritten lists {namespace}.{name}, which is not a function of {namespace}")
        if spec["libMdSection"] is not None:
            headed = section_names(spec["libMdSection"])
            for name in sorted(hand_written - headed):
                failures.append(
                    f"{page}'s handWritten lists {namespace}.{name}, and no heading under {spec['libMdSection']} in lib.md names it"
                )
            for name in sorted(commented & headed):
                failures.append(
                    f"{namespace}.{name} has a doc comment and a section under {spec['libMdSection']} in lib.md"
                )

for failure in failures:
    print(failure)
if failures:
    sys.exit(f"{len(failures)} function(s) documented in neither or both places")
count = sum(len(namespaces) for namespaces in pages.values())
print(f"{count} namespace(s): each function documented once")
