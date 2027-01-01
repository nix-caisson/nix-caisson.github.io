#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Fails when the sitemap of the built website does not list its pages.
#
#   tests/sitemap.sh <site> <origin>
#
# <site> is the built website, the output of the `site` package, and
# <origin> is the URL that GitHub Pages serves it at. The script fails
# when sitemap.xml is not well-formed XML, when an HTML page under
# <site> has no entry in it, and when an entry names no page. A URL
# that ends in `/` names the index.html of its directory. Four kinds of
# page have no entry: print.html, 404.html, and toc.html under docs/,
# and the redirect stubs, which hold a refresh to another page.
# The script also fails when robots.txt does not name the sitemap, or
# when the landing page's og:image is not an absolute URL under
# <origin>.
set -euo pipefail

site=$1
origin=$2
export LC_ALL=C
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

xmllint --noout "$site/sitemap.xml"

(
  cd "$site"
  find . -type f -name '*.html' -print | sed 's|^\./||' | while IFS= read -r page; do
    case "$page" in
    docs/print.html | docs/404.html | docs/toc.html) continue ;;
    esac
    if grep -qi '<meta http-equiv="refresh"' "$page"; then
      continue
    fi
    echo "$page"
  done | sort > "$work/pages"
)

grep -o '<loc>[^<]*</loc>' "$site/sitemap.xml" |
  sed -e 's|^<loc>||' -e 's|</loc>$||' \
    -e 's/&lt;/</g' -e 's/&gt;/>/g' -e "s/&apos;/'/g" -e 's/&quot;/"/g' \
    -e 's/&amp;/\&/g' > "$work/locs"

status=0
: > "$work/entries"
while IFS= read -r loc; do
  case "$loc" in
  "$origin"/*) ;;
  *)
    echo "sitemap.xml: $loc is not under $origin"
    status=1
    continue
    ;;
  esac
  path=${loc#"$origin"/}
  case "$path" in
  "" | */) path="${path}index.html" ;;
  esac
  echo "$path" >> "$work/entries"
done < "$work/locs"
sort -o "$work/entries" "$work/entries"

missing=$(comm -23 "$work/pages" "$work/entries")
if [ -n "$missing" ]; then
  echo "pages that sitemap.xml does not list:"
  echo "$missing"
  status=1
fi
extra=$(comm -13 "$work/pages" "$work/entries")
if [ -n "$extra" ]; then
  echo "sitemap.xml entries that name no page:"
  echo "$extra"
  status=1
fi
duplicated=$(uniq -d "$work/entries")
if [ -n "$duplicated" ]; then
  echo "pages that sitemap.xml lists more than once:"
  echo "$duplicated"
  status=1
fi

if ! grep -qxF "Sitemap: $origin/sitemap.xml" "$site/robots.txt"; then
  echo "robots.txt: no line Sitemap: $origin/sitemap.xml"
  status=1
fi
if ! grep -qF "<meta property=\"og:image\" content=\"$origin/" "$site/index.html"; then
  echo "index.html: the og:image is not an absolute URL under $origin"
  status=1
fi

if [ "$status" -eq 0 ]; then
  echo "sitemap.xml lists the $(wc -l < "$work/pages") pages of the site"
fi
exit "$status"
