{ ... }:
{ lib, ... }:
{
  caisson.structural.configurations.workstations = lib.caisson.structural.mkConfiguration { };
  caisson.nixos.configurations.server-1 = lib.caisson.nixos.mkConfiguration {
    # A selection replaces the default: server-1 gets caisson's default
    # NixOS module and none of the entries named `default` of this
    # project.
    moduleImports = modules: [ modules."caisson/default" ];
  };
}
