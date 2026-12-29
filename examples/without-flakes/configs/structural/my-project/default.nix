{ ... }:
{ lib, ... }:
{
  caisson.children.nixos.laptop = lib.caisson.nixos.mkConfiguration { };
}
