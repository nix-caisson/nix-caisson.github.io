{ ... }:
{ lib, ... }:
{
  caisson.nixos.configurations.laptop = lib.caisson.nixos.mkConfiguration {
    # Appended to the default selection of the NixOS configuration.
    extraModuleImports = lib: [ lib.caisson.modules.generic.gaming ];
  };
}
