{ ... }:
{ lib, ... }:
{
  # The report `nixos-facter` writes on the computer.
  facter.reportPath = ./facter.json;

  # The disk layout of the computer, registered in
  # configs/caisson-disko under the same name.
  caisson.caisson-disko.configurations.${lib.caisson-core.evalManifest.name} =
    lib.caisson.caisson-disko.mkConfiguration
      { };
}
