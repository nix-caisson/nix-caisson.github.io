#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Fails when the sitemap of the built website does not list its pages.
#
#   tests/sitemap.sh <site> <origin> <stubs>
#
# <site> is the built website, the output of the `site` package, and
# <origin> is the URL that GitHub Pages serves it at. <stubs> is a file
# that lists the redirect stubs of [output.html.redirect] in book.toml,
# one path under <site> to a line, read from book.toml and not from the
# pages. The script fails when sitemap.xml is not well-formed XML, when
# an HTML page under <site> has no entry in it, and when an entry names
# no page. A URL that ends in `/` names the index.html of its directory.
# Four kinds of page have no entry: print.html, 404.html, and toc.html
# under docs/, and the listed redirect stubs. The script fails when a
# listed stub is missing or is not mdBook's redirect page, and when a
# URL holds a character that RFC 3986 does not allow in a URL. It
# percent-decodes each URL before it compares the URL with the pages.
# The script also fails when robots.txt does not name the sitemap, or
# when the landing page's og:image is not an absolute URL under
# <origin>.
set -euo pipefail

site=$1
origin=$2
stubs=$3
export LC_ALL=C
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

xmllint --noout "$site/sitemap.xml"

status=0
sed '/^$/d' "$stubs" | sort -u > "$work/stubs"
while IFS= read -r stub; do
  if [ ! -f "$site/$stub" ]; then
    echo "$stub: book.toml redirects it, and the site has no such page"
    status=1
  elif ! grep -qF '<title>Redirecting...</title>' "$site/$stub" ||
    ! grep -qF '<meta http-equiv="refresh" content="0; URL=' "$site/$stub"; then
    echo "$stub: book.toml redirects it, and the page is not mdBook's redirect page"
    status=1
  fi
done < "$work/stubs"

(
  cd "$site"
  find . -type f -name '*.html' -print | sed 's|^\./||' | while IFS= read -r page; do
    case "$page" in
    docs/print.html | docs/404.html | docs/toc.html) continue ;;
    esac
    echo "$page"
  done | sort > "$work/all"
)
comm -23 "$work/all" "$work/stubs" > "$work/pages"

grep -o '<loc>[^<]*</loc>' "$site/sitemap.xml" |
  sed -e 's|^<loc>||' -e 's|</loc>$||' \
    -e 's/&lt;/</g' -e 's/&gt;/>/g' -e "s/&apos;/'/g" -e 's/&quot;/"/g' \
    -e 's/&amp;/\&/g' > "$work/locs"

: > "$work/entries"
while IFS= read -r loc; do
  if printf '%s' "$loc" | grep -q '[^A-Za-z0-9._~:/?#@!$&'\''()*+,;=%-]'; then
    echo "sitemap.xml: $loc holds a character that a URL does not allow"
    status=1
  fi
  case "$loc" in
  "$origin"/*) ;;
  *)
    echo "sitemap.xml: $loc is not under $origin"
    status=1
    continue
    ;;
  esac
  path=${loc#"$origin"/}
  path=$(printf '%b' "${path//%/\\x}")
  case "$path" in
  "" | */) path="${path}index.html" ;;
  esac
  printf '%s\n' "$path" >> "$work/entries"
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
