# SPDX-License-Identifier: MIT
#
# The generated pages of a library reference. The output has a
# Markdown file for each page in `pages`, and `entries.json`, which
# lists the entries the pages show. `pages` has the shape of
# pages.nix.
#
# nixdoc's export mode extracts the doc comments in the files that
# the pages list, on bindings nested to any depth. manifest.nix keeps
# the entries whose attribute path exists in `library`. `library` is
# the evaluated library. render.py writes each entry as a level-2
# heading, followed by the doc comment and a source link. The heading
# id is the entry's attribute path, such as
# `lib.caisson.integrations.mkEvaluation`.
#
# `repositories` has an entry for each repository that the pages
# name. `src` is the repository's source tree. `url` is the address
# that a file path is appended to for a source link, or null for no
# link.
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
