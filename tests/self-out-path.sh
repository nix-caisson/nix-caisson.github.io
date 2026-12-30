#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Fails when Nix code reads the source tree of a flake through `self`,
# as `self.outPath` or as `self + "/..."`. Nix parses `"${self}/..."` to
# the second form, so the check refuses it too.
#
#   tests/self-out-path.sh [<root>]
#
# Reading `self` needs the names of the flake's outputs. caisson
# computes those names from the registries, so a read of `self` that
# a registry depends on recurses. A read in the value of a check does
# not, but the script does not tell the two apart and refuses both.
# Code reads the tree through path values relative to the file, such
# as `../../../tests`, or under `lib.caisson.root.path`, the path that
# flake.nix gives the root reader.
#
# The script parses each .nix file under <root> with
# `nix-instantiate --parse`. The parser's output holds no comments, and
# the script empties each string literal but for a leading `/`, so a
# mention of `self.outPath` in a comment or in a message passes. It
# also reads each line of a fenced code block marked `nix` in a
# Markdown file under docs/, as text, since a block is often a part of
# a file that does not parse.
set -euo pipefail

root=${1:-$(cd "$(dirname "$0")/.." && pwd)}
cd "$root"

status=0
while IFS= read -r -d '' file; do
  parsed=$(nix-instantiate --parse "$file")
  count=$(
    printf '%s\n' "$parsed" |
      sed -E 's/"(\/?)([^"\\]|\\.)*"/"\1"/g' |
      { grep -oE "(^|[^A-Za-z0-9_'-])\(?self\)?(\.outPath| \+ \"/\")" || true; } |
      wc -l
  )
  if [ "$count" -gt 0 ]; then
    echo "${file#./}: $count reads of the tree through self"
    status=1
  fi
done < <(find . -name .git -prune -o -name '*.nix' -print0 | sort -z)

blocks=$(
  find docs -name '*.md' -print0 | sort -z | xargs -0 awk '
    FNR == 1 { fence = 0 }
    /^[ \t]*```/ {
      if (!fence) { fence = 1; lang = $0; sub(/^[ \t]*```/, "", lang); next }
      fence = 0; next
    }
    fence && lang ~ /^nix/ &&
      /(^|[^A-Za-z0-9_'"'"'-])self(\.outPath| *\+ *"\/)|\$\{([A-Za-z0-9_'"'"'-]+\.)*self\}\// {
      printf "%s:%d: reads the tree through self\n", FILENAME, FNR
    }'
)
if [ -n "$blocks" ]; then
  echo "$blocks"
  status=1
fi

if [ "$status" -ne 0 ]; then
  echo "Read the tree as lib.caisson.root.path."
fi
exit "$status"
