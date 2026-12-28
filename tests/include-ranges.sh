#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Fails when a line-range include in docs/ shows lines of a file whose
# braces or brackets do not balance.
#
#   tests/include-ranges.sh [<root>]
#
# mdBook replaces `{{#include <file>:<first>:<last>}}` with the lines
# <first> to <last> of the file, counted from 1, both included. A range
# that starts or ends a line away from the snippet it means shows an
# opening `{` or `[` without its closing one, or a closing one without
# its opening one, such as an attribute set cut before its `};`. The
# script counts `{` against `}` and `[` against `]` in each range.
set -euo pipefail

root=${1:-$(cd "$(dirname "$0")/.." && pwd)}
cd "$root"

failures=0
while IFS=: read -r doc _ include; do
  spec=${include#*\{\{#include }
  spec=${spec%%\}\}*}
  file=${spec%%:*}
  range=${spec#*:}
  first=${range%%:*}
  last=${range#*:}
  path="$(dirname "$doc")/$file"
  if [ ! -f "$path" ]; then
    echo "$doc: $spec: no file $path"
    failures=$((failures + 1))
    continue
  fi
  [ -n "$last" ] || last=$(wc -l < "$path")
  balance=$(sed -n "${first},${last}p" "$path" | awk '
    { braces += gsub(/\{/, "&") - gsub(/\}/, "&"); brackets += gsub(/\[/, "&") - gsub(/\]/, "&") }
    END { print braces, brackets }')
  if [ "$balance" != "0 0" ]; then
    echo "$doc: $spec: lines $first to $last leave braces and brackets unbalanced by $balance"
    failures=$((failures + 1))
  fi
done < <(grep -rnoE '\{\{#include [^:}]+:[0-9]+:[0-9]*\}\}' docs --include='*.md')

if [ "$failures" -ne 0 ]; then
  echo "$failures line-range include(s) cut a snippet"
  exit 1
fi
echo "every line-range include shows balanced braces and brackets"
