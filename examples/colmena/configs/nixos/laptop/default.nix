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

  caisson.home-manager.configurations = {
    alice = lib.caisson.home-manager.mkConfiguration { };
  };

  # A deployment option of colmena: the laptop can be deployed on
  # itself, with `colmena apply-local`.
  deployment.allowLocalDeployment = true;

  system.stateVersion = "25.11";
}
