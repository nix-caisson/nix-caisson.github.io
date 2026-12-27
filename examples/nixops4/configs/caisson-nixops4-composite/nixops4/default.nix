{ ... }:
{ lib, ... }:
{
  caisson.caisson-nixops4-resource.configurations = {
    nas-1 = lib.caisson.caisson-nixops4-resource.mkConfiguration { };
  };
}
