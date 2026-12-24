{ ... }:
{ pkgs, ... }:
{
  # home.username is alice, the name the home-manager configuration is
  # declared under, and home.homeDirectory comes from users.users.alice
  # of the NixOS configuration.
  home.packages = [ pkgs.ripgrep ];

  programs.git = {
    enable = true;
    settings.user.name = "Alice";
  };

  home.stateVersion = "25.11";
}
