# `closure-lib` is the library of acme, so `closure-lib.acme.motd` is
# the function of acme's library overlay in every configuration that
# imports this module. `pkgs.acme.status` is in the package set of the
# configuration that imports it, which applies acme's package overlay.
{ closure-lib, ... }:
{ config, pkgs, ... }:
{
  users.motd = closure-lib.acme.motd config.networking.hostName;
  environment.systemPackages = [ pkgs.acme.status ];
}
