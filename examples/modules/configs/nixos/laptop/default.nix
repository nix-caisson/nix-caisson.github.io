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

  caisson.home-manager.configurations.alice = lib.caisson.home-manager.mkConfiguration {
    # Appended to the default selection, which stays.
    extraModuleImports = modules: [ modules.dev-tools ];
  };

  # An installer for the laptop, nested in the laptop's NixOS
  # configuration.
  caisson.nixos.configurations.laptop-installer = lib.caisson.nixos.mkConfiguration { };

  system.stateVersion = "25.11";
}
