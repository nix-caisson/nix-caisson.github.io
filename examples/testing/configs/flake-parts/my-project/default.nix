{ ... }:
{ lib, ... }:
let
  inherit (lib.caisson.evalDataDirs.flake-pins) dev-dependencies;
in
{
  perSystem =
    { pkgs, ... }:
    {
      packages.default = pkgs.hello;
    };

  # ANCHOR: checks
  # The checks come from the flake-parts configuration `checks`, with
  # the pins of the eval data directory
  # eval-data-dirs/flake-pins/dev-dependencies beside the pins of the
  # flake, so a flake that uses this project locks none of them.
  caisson.children.flake-parts = {
    checks = lib.caisson.flake-parts.mkConfiguration {
      dependencies = lib.caisson.pins.flake-compat dev-dependencies;
    };
  };
  # ANCHOR_END: checks
}
