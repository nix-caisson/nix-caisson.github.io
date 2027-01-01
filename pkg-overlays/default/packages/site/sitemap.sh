#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Writes the sitemap of the built website to standard output.
#
#   sitemap.sh <site> <origin>
#
# <site> is the directory that GitHub Pages serves, and <origin> is the
# URL it serves it at, without a trailing slash. The sitemap has one
# URL for each HTML page under <site>, sorted. A page named index.html
# gets the URL of its directory. The sitemap leaves out four kinds of
# page that mdBook writes: print.html, 404.html, and toc.html under
# docs/, and the stubs of [output.html.redirect] in book.toml, which
# hold a refresh to the page that replaces them. The entries carry no
# date, since the build has none that says when a page changed.
set -euo pipefail

site=$1
origin=$2
export LC_ALL=C
cd "$site"

escape() {
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' \
    -e "s/'/\&apos;/g" -e 's/"/\&quot;/g'
}

echo '<?xml version="1.0" encoding="UTF-8"?>'
echo '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
find . -type f -name '*.html' -print | sed 's|^\./||' | while IFS= read -r page; do
  case "$page" in
  docs/print.html | docs/404.html | docs/toc.html) continue ;;
  esac
  if grep -qi '<meta http-equiv="refresh"' "$page"; then
    continue
  fi
  case "$page" in
  index.html) echo "$origin/" ;;
  */index.html) echo "$origin/${page%index.html}" ;;
  *) echo "$origin/$page" ;;
  esac
done | sort | escape | while IFS= read -r loc; do
  echo "  <url><loc>$loc</loc></url>"
done
echo '</urlset>'
