{ ... }:
{ ... }:
{
  boot.loader.systemd-boot.enable = true;
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  services.openssh.enable = true;

  deployment.targetHost = "server-1.example.org";
  deployment.tags = [ "servers" ];

  system.stateVersion = "25.11";
}
