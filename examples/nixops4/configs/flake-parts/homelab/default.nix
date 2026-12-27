{ ... }:
{ lib, ... }:
{
  # ANCHOR: root
  caisson.caisson-nixops4-composite.configurations = {
    nixops4 = lib.caisson.caisson-nixops4-composite.mkConfiguration { };
  };
  # ANCHOR_END: root
}
