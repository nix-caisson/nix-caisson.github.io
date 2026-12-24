{ ... }:
# `osConfig` holds the options of the NixOS configuration that declares
# the home-manager configuration.
{ config, osConfig, ... }:
{
  programs.git.settings.user.name =
    osConfig.users.users.${config.home.username}.description;
}
