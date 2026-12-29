{ ... }:
{ lib, ... }:
{
  # The colmena configuration registered in
  # configs/caisson-colmena/colmenaHive. A colmena configuration named
  # colmenaHive is published as the colmenaHive output, which colmena
  # reads.
  caisson.children.caisson-colmena.colmenaHive =
    lib.caisson.caisson-colmena.mkConfiguration
      { };
}
