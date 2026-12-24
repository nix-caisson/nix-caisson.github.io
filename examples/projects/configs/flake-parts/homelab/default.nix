{ ... }:
{ lib, ... }:
{
  caisson.nixos.configurations.laptop = lib.caisson.nixos.mkConfiguration {
    extraModuleImports = modules: [ modules."acme/motd" ];
  };

  perSystem =
    { pkgs, ... }:
    {
      packages.tools = pkgs.homelab.tools;
    };
}
