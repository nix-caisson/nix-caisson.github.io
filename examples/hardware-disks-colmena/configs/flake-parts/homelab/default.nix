{ ... }:
{ lib, ... }:
{
  caisson.children.caisson-colmena.colmenaHive =
    lib.caisson.caisson-colmena.mkConfiguration
      { };
}
