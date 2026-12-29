{ ... }:
{ lib, ... }:
{
  caisson.children.nixos.laptop = lib.caisson.nixos.mkConfiguration {
    extraModuleImports = lib: [ lib.caisson.modules.nixos."acme/motd" ];
  };
}
