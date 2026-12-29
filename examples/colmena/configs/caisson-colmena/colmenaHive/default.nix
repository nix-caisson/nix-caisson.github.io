{ ... }:
{ lib, ... }:
{
  meta.description = "The machines of the homelab";

  # The nodes of the hive: the NixOS configurations nested in the
  # colmena configuration colmenaHive.
  caisson.children.nixos.laptop = lib.caisson.nixos.mkConfiguration { };
  caisson.children.nixos.server-1 = lib.caisson.nixos.mkConfiguration { };
}
