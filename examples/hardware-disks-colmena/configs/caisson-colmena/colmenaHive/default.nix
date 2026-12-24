{ ... }:
{ lib, ... }:
{
  # The hardware configuration box-1 declares the disk layout box-1,
  # and the disk layout declares the NixOS configuration box-1. That
  # NixOS configuration is the node box-1 of the hive.
  caisson.caisson-facter.configurations = {
    box-1 = lib.caisson.caisson-facter.mkConfiguration { };
  };
}
