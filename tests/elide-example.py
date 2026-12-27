# SPDX-License-Identifier: MIT
#
# docs/reference/lib.md shows the example of tests/elide-example.nix
# as a code block. The block calls `elide` on the paths of the example,
# one segment a line. The expected result follows as a comment, one
# path a line.
#
#   elide-example.py REPO EXAMPLE_JSON
#
# EXAMPLE_JSON holds the `paths` and `expected` of the example.
import json
import sys

repo, example_json = sys.argv[1], sys.argv[2]
with open(f"{repo}/docs/reference/lib.md") as f:
    doc = f.read()
with open(example_json) as f:
    example = json.load(f)


def string(value):
    return json.dumps(value)


lines = ["elide ["]
for path in example["paths"]:
    lines.append("  [")
    for segment in path:
        lines.append(
            f"    {{ type = {string(segment['type'])}; name = {string(segment['name'])}; }}"
        )
    lines.append("  ]")
lines.append("]")
lines.append("# [")
for kept in example["expected"]:
    lines.append("#   [ " + " ".join(string(s) for s in kept) + " ]")
lines.append("# ]")
block = "```nix\n" + "\n".join(lines) + "\n```\n"

if block not in doc:
    print("docs/reference/lib.md does not show the example of")
    print("tests/elide-example.nix. It should hold this code block:\n")
    print(block)
    sys.exit(1)
print("docs/reference/lib.md shows the example of tests/elide-example.nix")
