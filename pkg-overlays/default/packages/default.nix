# SPDX-License-Identifier: MIT
{ callPackage, caisson, ... }:
let
  lib-reference = callPackage ./lib-reference { inherit caisson; };
  options-reference = callPackage ./options-reference { inherit caisson; };
in
{
  inherit lib-reference options-reference;
  site = callPackage ./site { inherit lib-reference options-reference; };
}
