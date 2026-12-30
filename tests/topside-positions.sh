#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Fails when a position in caisson that the `topside check list` sample of
# docs/guides/checks-and-topside.md shows is not a line that declares
# the check it names in the caisson of the checks.
#
#   tests/topside-positions.sh <root> <caisson>
#
# Each row of the `declared` table of the sample names a check, then
# the positions of the code that declares it. A position in caisson is
# `lib-overlays/<file>:<line>`, the line `builtins.unsafeGetAttrPos`
# gives for the attribute that declares the check. caisson declares
# the checks it adds to every configuration as attributes named for
# the check, such as `evaluation = {`, and the checks of the
# configurations of an integration under `checks` in the arguments of
# `mkModuleConfiguration`, as `checks =` or in an `inherit` that names
# `checks`. The line at a position is right when it binds one of
# those names.
set -euo pipefail

root=$1
caisson=$2
guide="$root/docs/guides/checks-and-topside.md"

rows=$(awk '/^declared$/ { table = 1; next } table && /^```/ { table = 0 } table' "$guide")
if [ -z "$rows" ]; then
  echo "$guide: no \`declared\` table in a \`topside check list\` sample"
  exit 1
fi

checked=0
failures=0
while read -r name rest; do
  for position in $(grep -oE 'lib-overlays/[^:, ]+:[0-9]+' <<< "$rest" || true); do
    file=${position%:*}
    line=${position##*:}
    checked=$((checked + 1))
    if [ ! -f "$caisson/$file" ]; then
      echo "$guide: the check $name is declared at $position, and caisson has no $file"
      failures=$((failures + 1))
      continue
    fi
    text=$(sed -n "${line}p" "$caisson/$file")
    names="($name|checks)"
    if grep -qE "^[[:space:]]*$names[[:space:]]*=|^[[:space:]]*inherit[[:space:]]([^;]*[[:space:]])?$names[[:space:];]" <<< "$text"; then
      continue
    fi
    echo "$guide: the check $name is declared at $position, and that line binds neither \`$name\` nor \`checks\`:"
    echo "  $text"
    failures=$((failures + 1))
  done
done <<< "$rows"

if [ "$checked" = 0 ]; then
  echo "$guide: the \`declared\` table shows no position in caisson"
  exit 1
fi
if [ "$failures" != 0 ]; then
  echo "$failures position(s) of $checked do not declare their check"
  exit 1
fi
echo "$checked position(s) in caisson declare their check"
