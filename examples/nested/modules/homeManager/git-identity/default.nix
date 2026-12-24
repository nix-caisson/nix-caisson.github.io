{ ... }:
# `osConfig` holds the options of the NixOS configuration that the
# home-manager configuration is declared inside.
{ config, osConfig, ... }:
{
  programs.git.settings.user.name =
    osConfig.users.users.${config.home.username}.description;
}
