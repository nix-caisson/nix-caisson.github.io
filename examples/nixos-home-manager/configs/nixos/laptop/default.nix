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

  # The home-manager configuration of alice, registered in
  # configs/home-manager/alice. This NixOS configuration activates it.
  caisson.home-manager.configurations = {
    alice = lib.caisson.home-manager.mkConfiguration { };
  };

  system.stateVersion = "25.11";
}
