{ ... }:
{ lib, ... }:
{
  # The node box-1 is the NixOS configuration declared inside the
  # layout declared inside this hardware configuration.
  caisson.caisson-facter.configurations.box-1 = lib.caisson.caisson-facter.mkConfiguration { };
}
