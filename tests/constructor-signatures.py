# SPDX-License-Identifier: MIT
#
# Every constructor of a caisson integration takes the arguments that
# docs/reference/lib.md gives it. lib.md has a section
# `### `caisson.<name>`` for each caisson integration. The section
# gives the signature of `mkConfiguration` inline
# (`mkConfiguration : { configModule?, ... }`) or in a code block
# (`mkConfiguration :` then `{ configModule ? ... }`). Its arguments,
# and which of them have a default, are compared with
# `builtins.functionArgs` of the constructor.
# `mkConfigurationWithEcosystemArgs` takes the same arguments and
# `ecosystemArgs`, and `mkTopConfiguration` takes the same arguments.
#
#   constructor-signatures.py REPO ARGS_JSON
#
# ARGS_JSON maps each integration to the `functionArgs` of each of its
# constructors, by constructor name.
import json
import re
import sys

repo, args_json = sys.argv[1], sys.argv[2]
with open(f"{repo}/docs/reference/lib.md") as f:
    doc = f.read()
with open(args_json) as f:
    actual = json.load(f)

sections = {}
for match in re.finditer(r"^### `caisson\.([\w-]+)`.*$", doc, re.M):
    sections[match.group(1)] = match.end()
starts = sorted(sections.values())


def section_text(name):
    start = sections[name]
    later = [s for s in starts if s > start]
    end = later[0] if later else len(doc)
    # The next heading of the same or a higher level ends the section.
    heading = re.search(r"^#{1,3} ", doc[start:end], re.M)
    return doc[start : start + heading.start()] if heading else doc[start:end]


def parse(pattern):
    # The arguments of a pattern written `{ a, b?, ... }` or
    # `{ a ? default : type , b ? ... }`, with comments removed: each
    # name, and whether it has a default.
    pattern = re.sub(r"#[^\n]*", "", pattern)
    pattern = re.sub(r"\([^()]*\)", "", pattern)
    pattern = pattern.strip()
    assert pattern.startswith("{") and pattern.endswith("}"), pattern
    result = {}
    for part in pattern[1:-1].split(","):
        part = part.strip()
        if not part:
            continue
        name = re.match(r"[A-Za-z_][\w-]*", part).group(0)
        result[name] = part[len(name) :].lstrip().startswith("?")
    return result


# The integrations that a sentence of lib.md gives a shared signature,
# `The nix-topology, kubenix, and nixidy integrations each take ...`,
# with the text from that sentence to the end of its section.
shared = {}
for match in re.finditer(
    r"^The ((?:[\w-]+, )*[\w-]+,? and [\w-]+) integrations each take", doc, re.M
):
    rest = doc[match.start() :]
    heading = re.search(r"^#{1,3} ", rest, re.M)
    text = rest[: heading.start()] if heading else rest
    for name in re.split(r",? and |, ", match.group(1)):
        shared[name] = text


def signature_in(text):
    inline = re.search(r"`mkConfiguration : (\{[^}`]*\})", text)
    block = re.search(
        r"^(?:lib\.caisson\.[\w-]+\.)?mkConfiguration :\n(.*?^\s*\})", text, re.M | re.S
    )
    found = [m for m in (inline, block) if m]
    if not found:
        return None
    return parse(min(found, key=lambda m: m.start()).group(1))


def text_of(name):
    # The section of the integration, and the text that gives it a
    # signature shared with other integrations.
    return section_text(name) + shared.get(name, "")


def documented(name):
    text = text_of(name)
    # `mkConfiguration` takes the arguments of
    # `caisson.home-manager.mkConfiguration`.
    same = re.search(
        r"`mkConfiguration` takes the arguments of\s+`caisson\.([\w-]+)\.mkConfiguration`",
        text,
    )
    if same:
        return documented(same.group(1))
    return signature_in(text)


failures = []
for name, constructors in sorted(actual.items()):
    if name not in sections:
        failures.append(f"caisson.{name}: lib.md has no section `caisson.{name}`")
        continue
    signature = documented(name)
    given = constructors["mkConfiguration"]
    if signature is None:
        failures.append(f"caisson.{name}: lib.md gives no signature of mkConfiguration")
    elif signature != given:
        missing = sorted(set(given) - set(signature))
        extra = sorted(set(signature) - set(given))
        defaults = sorted(
            n for n in set(given) & set(signature) if given[n] != signature[n]
        )
        failures.append(
            f"caisson.{name}.mkConfiguration: lib.md leaves out {missing or 'nothing'}, "
            f"names {extra or 'nothing'} that it does not take, "
            f"and gives the wrong default for {defaults or 'nothing'}"
        )
    variant = constructors.get("mkConfigurationWithEcosystemArgs")
    if variant is not None:
        if variant != dict(given, ecosystemArgs=True):
            failures.append(
                f"caisson.{name}.mkConfigurationWithEcosystemArgs takes {sorted(variant)}, "
                f"not the arguments of mkConfiguration and `ecosystemArgs`"
            )
        if "mkConfigurationWithEcosystemArgs" not in text_of(name):
            failures.append(
                f"caisson.{name}: lib.md does not name mkConfigurationWithEcosystemArgs"
            )
    top = constructors.get("mkTopConfiguration")
    if top is not None and top != given:
        failures.append(
            f"caisson.{name}.mkTopConfiguration takes {sorted(top)}, "
            f"not the arguments of mkConfiguration"
        )

for failure in failures:
    print(failure)
if failures:
    sys.exit(1)
print(f"{len(actual)} integrations: every constructor takes the documented arguments")
