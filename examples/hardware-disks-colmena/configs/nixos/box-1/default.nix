{ ... }:
{ ... }:
{
  # The file systems come from the disk layout, and the hardware
  # settings from the report.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  services.openssh.enable = true;

  system.stateVersion = "25.11";
}
