{ ... }:
{ lib, ... }:
{
  caisson.children.structural = {
    workstations = lib.caisson.structural.mkConfiguration { };
  };
  caisson.children.nixos = {
    server-1 = lib.caisson.nixos.mkConfiguration {
      # This list replaces the modules server-1 would import by default:
      # server-1 imports caisson's default NixOS module and not the module
      # named `default` of this project.
      moduleImports = lib: [ lib.caisson.modules.nixos."caisson/default" ];
      tags = [ "server" ];
    };
  };
}
