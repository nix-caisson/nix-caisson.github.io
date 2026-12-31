# SPDX-License-Identifier: MIT
#
# Writes the library reference pages from the entries that nixdoc
# extracts in export mode.
#
#   python3 -I render.py <export> <existing> <pages> <urls> <out>
#
# <export> is nixdoc's output. <existing> maps each attribute path
# that an entry can have to whether the evaluated library has the
# path. Entries whose path the library does not have are dropped.
# <pages> describes the pages in the shape of pages.nix. <urls> gives,
# for each repository, the address that a file path is appended to
# for a source link, or null. <out> receives `<page>.md` for each page
# and `entries.json`, the entries kept.
#
# A page shows its entries in source order, and each source's entries
# in file order. Each entry is a heading of the page's `level` whose id
# is the attribute path, followed by the doc comment and a source
# link. The doc comment headings move down by that level, so a level-1
# heading in a comment is one level below the entry heading. It fails
# when two doc comments document the same attribute path.
import json
import os
import re
import sys

export_path, existing_path, pages_path, urls_path, out = sys.argv[1:6]


def load(path):
    with open(path, encoding="utf-8") as stream:
        return json.load(stream)


entries = load(export_path)["entries"]
existing = load(existing_path)
pages = load(pages_path)
urls = load(urls_path)

kept = []
seen = {}
for entry in entries:
    if entry["attrPath"] in seen:
        first = seen[entry["attrPath"]]["source"]
        second = entry["source"]
        sys.exit(
            f"{entry['attrPath']}: documented twice, in {first['file']}:{first['line']}"
            f" and {second['file']}:{second['line']}"
        )
    seen[entry["attrPath"]] = entry
    if entry["attrPath"] not in existing:
        sys.exit(f"{entry['attrPath']}: nixdoc extracted a name the manifest does not include")
    if existing[entry["attrPath"]]:
        kept.append(entry)


def namespace_of(entry):
    return entry["attrPath"][: -len(entry["name"]) - 1]


def shift_headings(description, level):
    lines = []
    fence = None
    for line in description.split("\n"):
        stripped = line.lstrip()
        marker = re.match(r"(```+|~~~+)", stripped)
        if fence is None and marker:
            fence = marker.group(1)
        elif fence is not None and stripped.startswith(fence):
            fence = None
        elif fence is None and re.match(r"#{1,4} ", line):
            line = "#" * level + line
        lines.append(line)
    return "\n".join(lines)


def source_link(entry):
    repository, _, file = entry["source"]["file"].partition("/")
    line = entry["source"]["line"]
    text = f"`{file}:{line}`"
    url = urls.get(repository)
    if url is not None:
        text = f"[{text}]({url}/{file}#L{line})"
    return f"Source in {repository}: {text}"


def render(entry, level):
    return (
        f"{'#' * level} `{entry['attrPath']}` {{#{entry['id']}}}\n\n"
        f"{shift_headings(entry['description'].strip(), level)}\n\n"
        f"{source_link(entry)}\n"
    )


for name, page in pages.items():
    order = {
        (source["path"], f"{source['repository']}/{source['file']}"): index
        for index, source in reversed(list(enumerate(page["sources"])))
    }
    shown = sorted(
        (
            (order[key], entry["source"]["line"], entry)
            for entry in kept
            if (key := (namespace_of(entry), entry["source"]["file"])) in order
        ),
        key=lambda item: item[:2],
    )
    with open(os.path.join(out, f"{name}.md"), "w", encoding="utf-8") as page_file:
        page_file.write("\n".join(render(entry, page["level"]) for _, _, entry in shown))

with open(os.path.join(out, "entries.json"), "w", encoding="utf-8") as stream:
    json.dump(kept, stream, indent=2)
