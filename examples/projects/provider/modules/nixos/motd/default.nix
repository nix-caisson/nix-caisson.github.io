# `lib.acme` is in the library of the configuration that imports this
# module, because a project that consumes acme composes the lib overlays
# of acme into its library.
{ ... }:
{
  config,
  lib,
  pkgs,
  ...
}:
{
  users.motd = lib.acme.motd config.networking.hostName;
  environment.systemPackages = [ pkgs.acme.status ];
}
