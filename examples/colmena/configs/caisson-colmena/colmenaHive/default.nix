{ ... }:
{ lib, ... }:
{
  meta.description = "The machines of the homelab";

  # The nodes: the NixOS configurations declared inside the colmena
  # configuration.
  caisson.nixos.configurations.laptop = lib.caisson.nixos.mkConfiguration { };
  caisson.nixos.configurations.server-1 = lib.caisson.nixos.mkConfiguration { };
}
