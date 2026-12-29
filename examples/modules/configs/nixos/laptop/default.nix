{ ... }:
{ lib, ... }:
{
  boot.loader.systemd-boot.enable = true;
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  users.users.alice = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };

  caisson.children.home-manager = {
    alice = lib.caisson.home-manager.mkConfiguration {
      # Imported on top of the modules alice imports by default.
      extraModuleImports = lib: [ lib.caisson.modules.homeManager.dev-tools ];
    };
  };

  # An installer for the laptop, nested in the laptop's NixOS
  # configuration.
  caisson.children.nixos = {
    laptop-installer = lib.caisson.nixos.mkConfiguration { };
  };

  system.stateVersion = "25.11";
}
