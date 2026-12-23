{ ... }:
{ ... }:
{
  boot.loader.systemd-boot.enable = true;
  fileSystems."/" = {
    device = "tmpfs";
    fsType = "tmpfs";
  };
  system.stateVersion = "25.11";
}
