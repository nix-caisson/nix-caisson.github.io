{ ... }:
{ lib, ... }:
{
  meta.description = "The machines of the homelab";

  # The nodes of the hive: the NixOS configurations nested in the
  # colmena configuration colmenaHive.
  caisson.nixos.configurations.laptop = lib.caisson.nixos.mkConfiguration { };
  caisson.nixos.configurations.server-1 = lib.caisson.nixos.mkConfiguration { };
}
