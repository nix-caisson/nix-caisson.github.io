# SPDX-License-Identifier: MIT
#
# docs/reference/lib.md shows each example of tests/elide-example.nix
# as a code block. The block calls `elide` on the paths of the example,
# one segment a line. The expected result follows as a comment, one
# path a line.
#
#   elide-example.py REPO EXAMPLES_JSON
#
# EXAMPLES_JSON holds the list of examples, each with its `paths` and
# `expected`.
import json
import sys

repo, example_json = sys.argv[1], sys.argv[2]
with open(f"{repo}/docs/reference/lib.md") as f:
    doc = f.read()
with open(example_json) as f:
    examples = json.load(f)


def string(value):
    return json.dumps(value)


def block_of(example):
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
    return "```nix\n" + "\n".join(lines) + "\n```\n"


missing = [block_of(example) for example in examples if block_of(example) not in doc]
if missing:
    print("docs/reference/lib.md does not show every example of")
    print("tests/elide-example.nix. It should hold these code blocks:\n")
    for block in missing:
        print(block)
    sys.exit(1)
print("docs/reference/lib.md shows the examples of tests/elide-example.nix")
