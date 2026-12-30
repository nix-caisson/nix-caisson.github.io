# SPDX-License-Identifier: MIT
{ callPackage, caisson, ... }:
let
  lib-reference = callPackage ./lib-reference { inherit caisson; };
in
{
  inherit lib-reference;
  site = callPackage ./site { inherit lib-reference; };
}
