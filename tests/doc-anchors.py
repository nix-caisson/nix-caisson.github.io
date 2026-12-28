# SPDX-License-Identifier: MIT
#
# Fails when a relative link in docs/ names an anchor that the page it
# links to does not have.
#
#   python3 -I tests/doc-anchors.py <root> <book>
#
# <root> is the source of the site and <book> the directory mdBook
# builds docs/ into. The script reads the ids from the built pages, so
# an anchor is checked against the ids mdBook generates. A link is an
# inline link, `[text](path#anchor)`, or a link reference definition,
# `[label]: path#anchor`, outside fenced code blocks and code spans. A
# link to `#anchor` alone names the page it is written in.
import os
import re
import sys

root, book = sys.argv[1], sys.argv[2]
docs = os.path.join(root, "docs")

fence = re.compile(r"^ {0,3}(```|~~~).*?^ {0,3}\1", re.S | re.M)
code_span = re.compile(r"(`+).+?\1", re.S)
inline = re.compile(r"\]\(([^()\s]*)#([^()\s]+)\)")
reference = re.compile(r"^ {0,3}\[[^\]]+\]:\s*(\S*)#(\S+)", re.M)
id_attribute = re.compile(r"""\sid=["']([^"']+)["']""")

ids = {}


def ids_of(page):
    if page not in ids:
        with open(page, encoding="utf-8") as built:
            ids[page] = set(id_attribute.findall(built.read()))
    return ids[page]


failures = 0
for directory, _, files in sorted(os.walk(docs)):
    for name in sorted(files):
        if not name.endswith(".md"):
            continue
        source = os.path.join(directory, name)
        with open(source, encoding="utf-8") as markdown:
            text = code_span.sub("", fence.sub("", markdown.read()))
        links = inline.findall(text) + reference.findall(text)
        for target, anchor in links:
            if re.match(r"^[a-z][a-z0-9+.-]*:", target):
                continue
            linked = source if target == "" else os.path.join(directory, target)
            relative = os.path.relpath(os.path.normpath(linked), docs)
            page = os.path.join(book, re.sub(r"\.(md|html)$", "", relative) + ".html")
            shown = os.path.relpath(source, root)
            if not os.path.isfile(page):
                print(f"{shown}: {target}#{anchor} links to a page mdBook does not build")
                failures += 1
            elif anchor not in ids_of(page):
                print(f"{shown}: {target}#{anchor} names no id of {relative}")
                failures += 1

if failures:
    print(f"{failures} broken anchor(s)")
    sys.exit(1)
