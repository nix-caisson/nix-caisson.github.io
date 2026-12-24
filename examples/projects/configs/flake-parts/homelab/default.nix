{ ... }:
{ lib, ... }:
{
  caisson.nixos.configurations.laptop = lib.caisson.nixos.mkConfiguration {
    extraModuleImports = lib: [ lib.caisson.modules.nixos."acme/motd" ];
  };

  perSystem =
    { pkgs, ... }:
    {
      packages.tools = pkgs.homelab.tools;
    };
}
