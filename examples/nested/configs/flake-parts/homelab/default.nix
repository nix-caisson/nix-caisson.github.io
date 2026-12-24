{ ... }:
{ lib, ... }:
{
  caisson.nixos.configurations = {
    laptop = lib.caisson.nixos.mkConfiguration { };
    server-1 = lib.caisson.nixos.mkConfiguration { };
  };

  # The checks of the project, with pins that only the checks need.
  # tests/dependencies holds them, so the flake.lock of this flake does
  # not.
  caisson.flake-parts.configurations = {
    checks = lib.caisson.flake-parts.mkConfiguration {
      inherit (lib.caisson.pins.flake-compat ../../../tests/dependencies)
        dependencies
        ;
    };
  };
  caisson.flake-parts.exported = _: { };
}
