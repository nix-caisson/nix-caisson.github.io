# SPDX-License-Identifier: MIT
#
# Fails unless the lib-reference package, built from the fixture in
# this directory, shows exactly the entries whose attribute path the
# fixture library has. Those are the shared binding under both
# namespaces that have it, and the binding that only `alpha` has,
# under `alpha` alone. The package shows nothing under `gamma`, which
# the library lacks, nothing for the helper that no namespace has, and
# no `mkTop` under `delta`, whose source excludes it.
#
#   python3 -I check.py <lib-reference>
import json
import sys

reference = sys.argv[1]
with open(f"{reference}/entries.json", encoding="utf-8") as stream:
    shown = sorted(entry["attrPath"] for entry in json.load(stream))
expected = [
    "lib.fixture.alpha.mkShared",
    "lib.fixture.alpha.mkTop",
    "lib.fixture.beta.mkShared",
    "lib.fixture.delta.mkShared",
]
if shown != expected:
    sys.exit(f"the reference shows {shown}, not {expected}")
with open(f"{reference}/fixture.md", encoding="utf-8") as stream:
    page = stream.read()
headings = [line for line in page.split("\n") if line.startswith("## ")]
expected_headings = [
    "## `lib.fixture.alpha.mkShared` {#lib.fixture.alpha.mkShared}",
    "## `lib.fixture.alpha.mkTop` {#lib.fixture.alpha.mkTop}",
    "## `lib.fixture.beta.mkShared` {#lib.fixture.beta.mkShared}",
    "## `lib.fixture.delta.mkShared` {#lib.fixture.delta.mkShared}",
]
if headings != expected_headings:
    sys.exit(f"the page has the headings {headings}, not {expected_headings}")
print("the reference shows the entries whose path the library has")
