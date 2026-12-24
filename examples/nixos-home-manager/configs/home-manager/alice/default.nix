{ ... }:
{ pkgs, ... }:
{
  # home.username is alice, from the attribute name in
  # caisson.home-manager.configurations.alice, and home.homeDirectory
  # comes from users.users.alice of the NixOS configuration.
  home.packages = [ pkgs.ripgrep ];

  programs.git = {
    enable = true;
    settings.user.name = "Alice";
  };

  home.stateVersion = "25.11";
}
