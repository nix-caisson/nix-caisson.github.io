# SPDX-License-Identifier: MIT
#
# Fails when the flake.nix in the landing page's Get started section
# differs from examples/getting-started/flake.nix. The script
# tests/examples/check.sh evaluates that example.
#
#   python3 -I tests/landing-snippet.py <root>
#
# The landing page is written by hand, so its snippet cannot include
# the example. This script reads the first code block in the section
# of site/index.html with the id `get-started`. It removes the
# block's markup and its first line, the `# flake.nix` heading. It
# compares the rest with the example less its comment lines. Runs of
# whitespace compare equal, so the two may break lines differently.
import html
import re
import sys

root = sys.argv[1]

with open(f"{root}/site/index.html", encoding="utf-8") as page:
    text = page.read()

section = re.search(r'<section[^>]*\bid="get-started"[^>]*>(.*?)</section>', text, re.S)
if section is None:
    sys.exit("site/index.html: no section with the id get-started")
block = re.search(r"<pre><code>(.*?)</code></pre>", section.group(1), re.S)
if block is None:
    sys.exit("site/index.html: the get-started section holds no code block")
snippet = html.unescape(re.sub(r"<[^>]+>", "", block.group(1))).split("\n")
if snippet[0].strip() != "# flake.nix":
    sys.exit("site/index.html: the get-started code block does not begin with `# flake.nix`")

with open(f"{root}/examples/getting-started/flake.nix", encoding="utf-8") as example:
    expected = [line for line in example.read().split("\n") if not line.lstrip().startswith("#")]


def words(lines):
    return " ".join(" ".join(lines).split())


if words(snippet[1:]) != words(expected):
    shown = words(snippet[1:])
    wanted = words(expected)
    at = next((i for i, (a, b) in enumerate(zip(shown, wanted)) if a != b), min(len(shown), len(wanted)))
    sys.exit(
        "site/index.html: the get-started flake.nix differs from examples/getting-started/flake.nix"
        f" less its comments, from\n  page:    {shown[at:at + 80]}\n  example: {wanted[at:at + 80]}"
    )
print("the get-started flake.nix of the landing page is examples/getting-started/flake.nix less its comments")
