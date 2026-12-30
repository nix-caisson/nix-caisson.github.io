# SPDX-License-Identifier: MIT
#
# Fails when a file that a generated page of the library reference
# lists does not document exactly the functions it exports.
#
#   python3 -I tests/lib-reference-coverage.py <caisson> <files>
#
# <caisson> is the caisson source, and <files> a JSON file that
# tests/lib-reference-exports.nix writes: for each file a page lists,
# its path in caisson, the prefix of the page, the names of the file
# that the library exports under that prefix, and the names of the
# page that docs/reference/lib.md documents by hand. nixdoc, on PATH,
# reads the doc comments of the file. A name that the library exports
# and the file defines with no doc comment, and that lib.md does not
# document, is missing from the reference. A doc comment on a name
# that the library does not export puts a function that no caller
# can reach on the page. A name with a doc comment that lib.md also
# documents is documented twice.
import json
import subprocess
import sys

caisson, files = sys.argv[1], sys.argv[2]

with open(files, encoding="utf-8") as spec:
    entries = json.load(spec)

failures = 0
for entry in entries:
    output = subprocess.run(
        [
            "nixdoc",
            "--file",
            f"{caisson}/{entry['file']}",
            "--prefix",
            entry["prefix"],
            "--category",
            "",
            "--description",
            "",
            "--json-output",
        ],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    documented = {e["name"] for e in json.loads(output)["entries"]}
    exported = set(entry["exported"])
    hand_written = set(entry["handWritten"])
    for name in sorted(exported - documented - hand_written):
        print(f"{entry['file']}: {entry['prefix']}.{name} has no doc comment")
        failures += 1
    for name in sorted(documented - exported):
        print(f"{entry['file']}: {name} has a doc comment, and {entry['prefix']} does not export it")
        failures += 1
    for name in sorted(documented & hand_written):
        print(f"{entry['file']}: {entry['prefix']}.{name} has a doc comment and a section in lib.md")
        failures += 1

if failures:
    print(f"{failures} function(s) documented differently from what the library exports")
    sys.exit(1)
print(f"{len(entries)} file(s) document exactly the functions they export")
