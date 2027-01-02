#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Writes the sitemap of the built website to standard output.
#
#   sitemap.sh <site> <origin> <stubs>
#
# <site> is the directory that GitHub Pages serves, and <origin> is the
# URL it serves it at, without a trailing slash. <stubs> is a file that
# lists the redirect stubs of [output.html.redirect] in book.toml, one
# path under <site> to a line. The sitemap has one URL for each HTML
# page under <site>, sorted. A page named index.html gets the URL of its
# directory. The sitemap leaves out four kinds of page that mdBook
# writes: print.html, 404.html, and toc.html under docs/, and the listed
# redirect stubs. Each byte of a page's path outside the unreserved
# characters of RFC 3986 and `/` is percent-encoded, so a space is
# `%20`, and the URL is then escaped for XML. The entries carry no
# date, since the build has none that says when a page changed.
set -euo pipefail

site=$1
origin=$2
export LC_ALL=C
declare -A stub
while IFS= read -r page; do
  [ -z "$page" ] || stub[$page]=1
done < "$3"
cd "$site"

escape() {
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' \
    -e "s/'/\&apos;/g" -e 's/"/\&quot;/g'
}

# The path, read as bytes, with each byte outside `A-Za-z0-9-._~` and
# `/` written as `%XX`.
encode() {
  local hex char encoded=
  for hex in $(printf '%s' "$1" | od -An -v -tx1); do
    case "$hex" in
    2d | 2e | 2f | 3[0-9] | 4[1-9a-f] | 5[0-9a] | 5f | 6[1-9a-f] | 7[0-9a] | 7e)
      printf -v char "\\x$hex"
      encoded+=$char
      ;;
    *) encoded+="%${hex^^}" ;;
    esac
  done
  printf '%s\n' "$encoded"
}

echo '<?xml version="1.0" encoding="UTF-8"?>'
echo '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
find . -type f -name '*.html' -print | sed 's|^\./||' | while IFS= read -r page; do
  case "$page" in
  docs/print.html | docs/404.html | docs/toc.html) continue ;;
  esac
  if [ -n "${stub[$page]+set}" ]; then
    continue
  fi
  case "$page" in
  index.html) echo "$origin/" ;;
  */index.html) echo "$origin/$(encode "${page%index.html}")" ;;
  *) echo "$origin/$(encode "$page")" ;;
  esac
done | sort | escape | while IFS= read -r loc; do
  echo "  <url><loc>$loc</loc></url>"
done
echo '</urlset>'
