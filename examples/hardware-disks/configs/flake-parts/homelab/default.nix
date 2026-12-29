{ ... }:
{ lib, ... }:
{
  # The hardware of the computer box-1, registered in
  # configs/caisson-facter/box-1.
  caisson.children.caisson-facter = {
    box-1 = lib.caisson.caisson-facter.mkConfiguration { };
  };
}
