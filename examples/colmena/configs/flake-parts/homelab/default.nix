{ ... }:
{ lib, ... }:
{
  # The colmena configuration registered in
  # configs/caisson-colmena/colmenaHive. It is published as
  # configurations.caisson-colmena.colmenaHive, and from there as the
  # colmenaHive output, which colmena evaluates.
  caisson.children.caisson-colmena.colmenaHive =
    lib.caisson.caisson-colmena.mkConfiguration
      { };
}
