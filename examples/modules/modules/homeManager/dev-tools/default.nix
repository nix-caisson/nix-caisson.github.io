{ ... }:
{ pkgs, ... }:
{
  home.packages = [
    pkgs.jq
    pkgs.ripgrep
  ];
}
