{ ... }:
{ lib, ... }:
{
  # The colmena configuration registered in
  # configs/caisson-colmena/colmenaHive. A colmena configuration named
  # colmenaHive is published as the colmenaHive output, which colmena
  # reads.
  caisson.caisson-colmena.configurations.colmenaHive =
    lib.caisson.caisson-colmena.mkConfiguration
      { };
}
