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
for match in re.finditer(r"^### `caisson\.([\w-]+)`.*$", doc, re.MULTILINE):
    sections[match.group(1)] = match.end()
starts = sorted(sections.values())


class NotFound(Exception):
    # Something the comparison reads in lib.md is not there, or not in
    # the form it reads. The message names the section of lib.md.
    pass


def section_text(name):
    if name not in sections:
        raise NotFound(f"lib.md has no section `caisson.{name}`")
    start = sections[name]
    later = [s for s in starts if s > start]
    end = later[0] if later else len(doc)
    # The next heading of the same or a higher level ends the section.
    heading = re.search(r"^#{1,3} ", doc[start:end], re.MULTILINE)
    return doc[start : start + heading.start()] if heading else doc[start:end]


def parse(pattern, section, constructor="mkConfiguration"):
    # Reads the arguments of a pattern written `{ a, b?, ... }`,
    # `{ a ? default : type , b ? ... }`, or `{ a ? default; b ? ...; }`,
    # with comments removed. It returns each name, and whether it has a
    # default. `section` names the section of lib.md that gives the
    # pattern. `constructor` names the constructor whose signature the
    # pattern is.
    pattern = re.sub(r"#[^\n]*", "", pattern)
    pattern = re.sub(r"\([^()]*\)", "", pattern)
    pattern = pattern.strip()
    if not (pattern.startswith("{") and pattern.endswith("}")):
        raise NotFound(
            f"the signature of {constructor} in section `caisson.{section}` "
            f"of lib.md is not an attribute set pattern: {pattern!r}"
        )
    result = {}
    for part in re.split(r"[,;]", pattern[1:-1]):
        part = part.strip()
        if not part:
            continue
        name = re.match(r"[A-Za-z_][\w-]*", part)
        if name is None:
            raise NotFound(
                f"the signature of {constructor} in section `caisson.{section}` "
                f"of lib.md has an argument with no name: {part!r}"
            )
        result[name.group(0)] = part[name.end() :].lstrip().startswith("?")
    return result


# The integrations that a sentence of lib.md gives a shared signature,
# `The nix-topology, kubenix, and nixidy integrations each take ...`,
# with the text from that sentence to the end of its section.
shared = {}
for match in re.finditer(
    r"^The ((?:[\w-]+, )*[\w-]+,? and [\w-]+) integrations each take",
    doc,
    re.MULTILINE,
):
    rest = doc[match.start() :]
    heading = re.search(r"^#{1,3} ", rest, re.MULTILINE)
    text = rest[: heading.start()] if heading else rest
    for name in re.split(r",? and |, ", match.group(1)):
        shared[name] = text


def signature_in(text, section):
    inline = re.search(r"`mkConfiguration : (\{[^}`]*\})", text)
    block = re.search(
        r"^(?:lib\.caisson\.[\w-]+\.)?mkConfiguration :\n(.*?^\s*\})",
        text,
        re.MULTILINE | re.DOTALL,
    )
    found = [m for m in (inline, block) if m]
    if not found:
        return None
    return parse(min(found, key=lambda m: m.start()).group(1), section)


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
        other = same.group(1)
        if other not in sections:
            raise NotFound(
                f"section `caisson.{name}` of lib.md gives mkConfiguration the "
                f"arguments of `caisson.{other}.mkConfiguration`, and lib.md "
                f"has no section `caisson.{other}`"
            )
        return documented(other)
    signature = signature_in(text, name)
    if signature is None:
        raise NotFound(
            f"section `caisson.{name}` of lib.md gives no signature of mkConfiguration"
        )
    return signature


failures = []
for name, constructors in sorted(actual.items()):
    if name not in sections:
        failures.append(f"caisson.{name}: lib.md has no section `caisson.{name}`")
        continue
    given = constructors["mkConfiguration"]
    try:
        signature = documented(name)
    except NotFound as error:
        failures.append(f"caisson.{name}: {error}")
        signature = None
    if signature is not None and signature != given:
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
    # `mkConfigurations` takes the arguments of mkConfiguration except
    # `configModule`. A section that gives its signature in a code
    # block (`mkConfigurations :` then `{ ... }`) gives those arguments.
    many = constructors.get("mkConfigurations")
    if many is not None:
        block = re.search(
            r"^(?:lib\.caisson\.[\w-]+\.)?mkConfigurations :\n\s*(\{[^}]*\})",
            text_of(name),
            re.MULTILINE,
        )
        if block:
            written = parse(block.group(1), name, "mkConfigurations")
            if written != many:
                failures.append(
                    f"caisson.{name}.mkConfigurations takes {sorted(many)}, "
                    f"and lib.md gives it {sorted(written)}"
                )

for failure in failures:
    print(failure)
if failures:
    sys.exit(1)
print(f"{len(actual)} integrations: every constructor takes the documented arguments")
