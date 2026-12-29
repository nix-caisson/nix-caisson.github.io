{ ... }:
{ lib, ... }:
{
  # ANCHOR: root
  caisson.children.caisson-nixops4-composite = {
    nixops4 = lib.caisson.caisson-nixops4-composite.mkConfiguration { };
  };
  # ANCHOR_END: root
}
