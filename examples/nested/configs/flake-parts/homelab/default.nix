{ ... }:
{ lib, ... }:
let
  inherit (lib.caisson.evalDataDirs.flake-pins) dev-dependencies;
in
{
  caisson.nixos.configurations = {
    laptop = lib.caisson.nixos.mkConfiguration { };
    server-1 = lib.caisson.nixos.mkConfiguration { };
  };

  # The checks of the project, with pins that only the checks need.
  # The eval data directory eval-data-dirs/flake-pins/dev-dependencies
  # holds them, so the flake.lock of this flake does not.
  caisson.flake-parts.configurations = {
    checks = lib.caisson.flake-parts.mkConfiguration {
      inherit (lib.caisson.pins.flake-compat dev-dependencies) dependencies;
    };
  };
}
