{ ... }:
{ pkgs, ... }:
{
  boot.loader.systemd-boot.enable = true;
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  environment.systemPackages = [ pkgs.homelab.tools ];

  system.stateVersion = "25.11";
}
