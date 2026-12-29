{ ... }:
{ lib, ... }:
{
  caisson.children.caisson-nixops4-resource = {
    nas-1 = lib.caisson.caisson-nixops4-resource.mkConfiguration { };
  };
}
