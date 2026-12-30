# SPDX-License-Identifier: MIT
#
# The generated pages of a library reference: one Markdown file for
# each page of `pages`, in the shape of pages.nix, and `entries.json`,
# the entries the pages show.
#
# nixdoc, in export mode, extracts the doc comments of the files the
# pages list, at any depth of each file. manifest.nix keeps the
# entries whose attribute path exists in `library`, the evaluated
# library. render.py writes each entry as a level-2 heading whose id
# is its attribute path, such as
# `lib.caisson.integrations.mkEvaluation`, followed by its doc
# comment and a link to its source.
#
# `repositories` gives, for each repository the pages name, `src`, its
# source tree, and `url`, the address that a file's path is appended
# to for a link to its source, or null for no link.
{
  lib,
  runCommand,
  nixdoc,
  python3,
  pages,
  library,
  repositories,
}:
let
  reference = import ./manifest.nix { inherit lib; };
  manifest = reference.manifestOf library pages;
in
runCommand "nix-caisson-lib-reference"
  {
    nativeBuildInputs = [
      nixdoc
      python3
    ];
    manifest = builtins.toJSON manifest;
    existing = builtins.toJSON (reference.existingOf library manifest);
    pages = builtins.toJSON pages;
    urls = builtins.toJSON (
      lib.mapAttrs (_: repository: repository.url) repositories
    );
    passAsFile = [
      "manifest"
      "existing"
      "pages"
      "urls"
    ];
    passthru = {
      inherit pages library manifest;
    };
  }
  ''
    mkdir root
    ${lib.concatStrings (
      lib.mapAttrsToList (name: repository: ''
        ln -s ${repository.src} root/${name}
      '') repositories
    )}
    nixdoc --manifest "$manifestPath" --root root --output export.json
    mkdir -p "$out"
    python3 -I ${./render.py} export.json "$existingPath" "$pagesPath" \
      "$urlsPath" "$out"
  ''
