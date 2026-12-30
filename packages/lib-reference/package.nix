# SPDX-License-Identifier: MIT
#
# The generated library reference pages, from the doc comments in
# `caisson`, the caisson that this project pins. Pages under
# docs/reference/ include them from docs/reference/generated/. The
# site package puts them there.
{ closure-lib, ... }:
{ callPackage }:
let
  caisson = closure-lib.caisson.dependencies.caisson;
in
callPackage ./generate.nix {
  pages = import ./pages.nix;
  library = caisson.lib;
  repositories.caisson = {
    src = caisson;
    url =
      if caisson ? rev then
        "https://github.com/nix-caisson/caisson/blob/${caisson.rev}"
      else
        null;
  };
}
