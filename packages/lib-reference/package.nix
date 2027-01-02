# SPDX-License-Identifier: MIT
#
# The generated library reference pages, from the doc comments in
# `caisson`, the caisson that this project pins, and in the
# caisson-core that caisson pins. Pages under docs/reference/ include
# them from docs/reference/generated/. The site package puts them
# there.
{ closure-lib, ... }:
{ callPackage }:
let
  caisson = closure-lib.caisson.dependencies.caisson;
  repository = name: src: {
    inherit src;
    url =
      if src ? rev then
        "https://github.com/nix-caisson/${name}/blob/${src.rev}"
      else
        null;
  };
in
callPackage ./generate.nix {
  pages = import ./pages.nix;
  library = caisson.lib;
  repositories = {
    caisson = repository "caisson" caisson;
    caisson-core = repository "caisson-core" caisson.lib.caisson.dependencies.caisson-core;
  };
}
