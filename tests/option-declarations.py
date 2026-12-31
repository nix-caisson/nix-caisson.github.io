# SPDX-License-Identifier: MIT
#
# Every option that the options reference documents has a description
# and a declared type. An option declared with no `type` has the type
# `unspecified`.
#
#   option-declarations.py OPTIONS_JSON
#
# OPTIONS_JSON is the options reference package's `optionsNix`, the
# options by name as `nixosOptionsDoc` lists them before it fills in a
# missing description. The check prints each option that lacks either
# and fails when there is one.
import json
import sys

with open(sys.argv[1], encoding="utf-8") as stream:
    options = json.load(stream)

problems = []
for name, option in sorted(options.items()):
    description = option.get("description")
    if not isinstance(description, str) or not description.strip():
        problems.append(f"`{name}` has no description")
    if option.get("type", "unspecified") == "unspecified":
        problems.append(f"`{name}` has no declared type")

if problems:
    sys.exit(
        "These caisson options lack a description or a type:\n"
        + "\n".join(f"  {problem}" for problem in problems)
    )
