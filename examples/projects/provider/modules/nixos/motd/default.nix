# `closure-lib` is the library of acme. In every configuration that
# imports this module, `closure-lib.acme.motd` is the function of
# acme's library overlay. `pkgs.acme.status` is in the package set of
# the configuration that imports this module. That configuration
# applies acme's package overlay.
{ closure-lib, ... }:
{ config, pkgs, ... }:
{
  users.motd = closure-lib.acme.motd config.networking.hostName;
  environment.systemPackages = [ pkgs.acme.status ];
}
