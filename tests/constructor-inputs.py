# SPDX-License-Identifier: MIT
#
# Every constructor of a caisson integration takes the arguments that
# its doc comment lists. The doc comments of
# `lib.caisson.<name>.mkConfiguration` and
# `lib.caisson.<name>.mkConfigurationWithEcosystemArgs` each have an
# `# Inputs` section that lists every attribute of the constructor's
# pattern as a definition term, `` `name` (Type; …) ``, at the start of
# a line. A term whose parentheses hold `_required_` names an
# argument with no default. The terms are compared with
# `builtins.functionArgs` of the constructor.
#
# The constructors that `mkIntegration` builds take arguments read
# from `mkConfiguration`: `mkConfigurationWithEcosystemArgs` takes its
# arguments and `ecosystemArgs`, `mkTopConfiguration` takes the same
# arguments, and `mkConfigurations` takes them less `configModule`.
# The check compares those too.
#
#   constructor-inputs.py ENTRIES_JSON ARGS_JSON
#
# ENTRIES_JSON is the lib-reference package's `entries.json`. ARGS_JSON
# maps each integration to the `functionArgs` of each of its
# constructors, by constructor name.
import json
import re
import sys

entries_path, args_path = sys.argv[1], sys.argv[2]
with open(entries_path, encoding="utf-8") as stream:
    entries = {entry["attrPath"]: entry for entry in json.load(stream)}
with open(args_path, encoding="utf-8") as stream:
    actual = json.load(stream)

TERM = re.compile(r"^`([A-Za-z_][\w'-]*)` \((.*)\)\s*$")


def inputs_of(description):
    """The arguments that the `# Inputs` section of a doc comment
    lists, each mapped to whether it has a default, or None when the
    comment has no such section."""
    section = None
    fence = False
    for line in description.split("\n"):
        if line.lstrip().startswith("```"):
            fence = not fence
            continue
        if fence:
            continue
        if re.match(r"# ", line):
            if section is not None:
                break
            if line.strip() == "# Inputs":
                section = {}
            continue
        if section is not None:
            term = TERM.match(line)
            if term:
                section[term.group(1)] = "_required_" not in term.group(2)
    return section


def compare(path, given):
    entry = entries.get(path)
    if entry is None:
        return [f"{path} has no doc comment"]
    listed = inputs_of(entry["description"])
    if listed is None:
        return [f"the doc comment of {path} has no `# Inputs` section"]
    if listed == given:
        return []
    missing = sorted(set(given) - set(listed))
    extra = sorted(set(listed) - set(given))
    defaults = sorted(n for n in set(given) & set(listed) if given[n] != listed[n])
    return [
        f"{path}: the doc comment leaves out {missing or 'nothing'}, "
        f"lists {extra or 'nothing'} that it does not take, "
        f"and marks the default wrongly for {defaults or 'nothing'}"
    ]


failures = []
for name, constructors in sorted(actual.items()):
    given = constructors["mkConfiguration"]
    failures += compare(f"lib.caisson.{name}.mkConfiguration", given)
    variant = constructors.get("mkConfigurationWithEcosystemArgs")
    if variant is not None:
        if variant != dict(given, ecosystemArgs=True):
            failures.append(
                f"lib.caisson.{name}.mkConfigurationWithEcosystemArgs takes {sorted(variant)}, "
                f"not the arguments of mkConfiguration and `ecosystemArgs`"
            )
        failures += compare(f"lib.caisson.{name}.mkConfigurationWithEcosystemArgs", variant)
    top = constructors.get("mkTopConfiguration")
    if top is not None and top != given:
        failures.append(
            f"lib.caisson.{name}.mkTopConfiguration takes {sorted(top)}, "
            f"not the arguments of mkConfiguration"
        )
    many = constructors.get("mkConfigurations")
    if many is not None:
        expected = {n: d for n, d in given.items() if n != "configModule"}
        if many != expected:
            failures.append(
                f"lib.caisson.{name}.mkConfigurations takes {sorted(many)}, "
                f"not the arguments of mkConfiguration less `configModule`"
            )

for failure in failures:
    print(failure)
if failures:
    sys.exit(f"{len(failures)} constructor(s) differ from their doc comments")
print(f"{len(actual)} integration(s): each constructor takes the arguments its doc comment lists")
