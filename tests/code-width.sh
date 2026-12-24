#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Fails when a line of Nix in examples/ or docs/ is wider than the
# docs show without scrolling.
#
#   tests/code-width.sh [<root>]
#
# The lines checked are every line of a .nix file under examples/, and
# every line of a fenced code block in a Markdown file under docs/.
# Three kinds of line are left out: the pins that npins writes under
# examples/without-flakes/npins/, the lines of a block marked
# `console`, which hold the output of a command, and the
# {{#include}} lines, which mdBook replaces with the lines of a file
# under examples/.
#
# The content column of the docs shows 86 characters of code, and 82
# in a list item. nixfmt formats the Nix files to 80, the width set in
# configs/flake-parts/nix-caisson-site/default.nix, and this script
# checks the same width, because nixfmt leaves some longer lines as
# they are.
set -euo pipefail

root=${1:-$(cd "$(dirname "$0")/.." && pwd)}
width=80
# awk counts characters, not bytes, in a UTF-8 locale.
export LC_ALL=C.UTF-8
cd "$root"

{
  find examples -name '*.nix' -not -path 'examples/without-flakes/npins/*' -print0 |
    sort -z | xargs -0 awk -v w="$width" '
    length($0) > w { printf "%s:%d: %d characters\n", FILENAME, FNR, length($0) }'
  find docs -name '*.md' -print0 | sort -z | xargs -0 awk -v w="$width" '
    FNR == 1 { fence = 0 }
    /^[ \t]*```/ {
      if (!fence) { fence = 1; lang = $0; sub(/^[ \t]*```/, "", lang); next }
      fence = 0; next
    }
    fence && lang != "console" && !/^[ \t]*\{\{#/ && length($0) > w {
      printf "%s:%d: %d characters\n", FILENAME, FNR, length($0)
    }'
} > "${TMPDIR:-/tmp}/code-width.$$" || true

if [ -s "${TMPDIR:-/tmp}/code-width.$$" ]; then
  echo "lines wider than $width characters:"
  cat "${TMPDIR:-/tmp}/code-width.$$"
  rm -f "${TMPDIR:-/tmp}/code-width.$$"
  exit 1
fi
rm -f "${TMPDIR:-/tmp}/code-width.$$"
echo "no line of code is wider than $width characters"
