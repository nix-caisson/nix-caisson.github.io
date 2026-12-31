# SPDX-License-Identifier: MIT
#
# Writes the options reference page from the options that
# `nixosOptionsDoc` writes as JSON.
#
#   python3 -I render.py <options> <out>
#
# <options> is the `options.json` of `nixosOptionsDoc`, whose
# declarations are each `{ name, url }`, `url` null for no link. <out>
# receives the page.
#
# The page shows the options in the order of their paths. Each option
# is a level-3 heading that shows the option's name. Its id is the id
# that mdBook generates for a heading with that text, so a link to an
# option keeps its anchor. The heading is followed by the description,
# with its headings moved down three levels, the type, the default, the
# example, and a source link for each declaration. It fails when two
# options have the same id.
import json
import re
import sys

options_path, out = sys.argv[1:3]
LEVEL = 3

with open(options_path, encoding="utf-8") as stream:
    options = json.load(stream)


def heading_id(text):
    """The id mdBook gives a heading with `text`."""
    return "".join(
        character.lower() if character.isalnum() or character in "_-" else "-"
        for character in text
        if character.isalnum() or character in "_-" or character.isspace()
    )


def shift_headings(description):
    lines = []
    fence = None
    for line in description.split("\n"):
        stripped = line.lstrip()
        marker = re.match(r"(```+|~~~+)", stripped)
        if fence is None and marker:
            fence = marker.group(1)
        elif fence is not None and stripped.startswith(fence):
            fence = None
        elif fence is None and re.match(r"#{1,3} ", line):
            line = "#" * LEVEL + line
        lines.append(line)
    return "\n".join(lines)


def value(label, rendered):
    """A list item for a default or an example."""
    if rendered["_type"] == "literalMD":
        return f"- **{label}:** {rendered['text'].strip()}"
    text = rendered["text"].strip()
    if "\n" not in text and "`" not in text:
        return f"- **{label}:** `{text}`"
    block = "\n".join(f"  {line}" if line else "" for line in text.split("\n"))
    return f"- **{label}:**\n\n  ```nix\n{block}\n  ```"


def escape_markup(text):
    """`text` with `<` and `>` outside code spans written as entities,
    so that a type such as `attribute set of <integration> configuration`
    shows its placeholder."""
    parts = re.split(r"(`[^`]*`)", text)
    return "".join(
        part if part.startswith("`") else part.replace("<", "&lt;").replace(">", "&gt;")
        for part in parts
    )


def source_link(declaration):
    text = f"`{declaration['name']}`"
    if declaration.get("url"):
        text = f"[{text}]({declaration['url']})"
    return text


def render(name, option):
    facts = [
        f"- **Type:** {escape_markup(option['type'])}"
        + (" (read-only)" if option.get("readOnly") else "")
    ]
    if "default" in option:
        facts.append(value("Default", option["default"]))
    if "example" in option:
        facts.append(value("Example", option["example"]))
    sources = ", ".join(source_link(declaration) for declaration in option["declarations"])
    return (
        f"{'#' * LEVEL} `{name}` {{#{heading_id(name)}}}\n\n"
        f"{shift_headings(option['description'].strip())}\n\n"
        + "\n".join(facts)
        + f"\n\nSource in caisson: {sources}\n"
    )


ordered = sorted(options.items(), key=lambda item: item[1]["loc"])
seen = {}
for name, _ in ordered:
    anchor = heading_id(name)
    if anchor in seen:
        sys.exit(f"the options `{seen[anchor]}` and `{name}` have the same id, `{anchor}`")
    seen[anchor] = name

with open(out, "w", encoding="utf-8") as page:
    page.write("\n".join(render(name, option) for name, option in ordered))
