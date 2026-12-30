# SPDX-License-Identifier: MIT
#
# The generated pages of the library reference: one Markdown file for
# each page of pages.nix, which nixdoc writes from the doc comments of
# the files the page lists, in the caisson source `caisson`. Each
# function is a level-2 heading whose id is its attribute path, such
# as `lib.caisson.integrations.mkEvaluation`. The pages under
# docs/reference/ include these files from docs/reference/generated/,
# where the site package puts them.
{
  lib,
  runCommand,
  nixdoc,
  caisson,
}:
let
  pages = import ./pages.nix;
  generate =
    name: page:
    lib.concatMapStringsSep "\n" (file: ''
      nixdoc \
        --file ${caisson}/${file} \
        --prefix ${page.prefix} \
        --category "" \
        --description "" \
        --anchor-prefix "" >> "$out/${name}.md"
    '') page.files;
in
runCommand "nix-caisson-lib-reference"
  {
    nativeBuildInputs = [ nixdoc ];
    passthru = {
      inherit pages caisson;
    };
  }
  ''
    mkdir -p "$out"
    ${lib.concatStringsSep "\n" (lib.mapAttrsToList generate pages)}
  ''
