{ ... }:
{ lib, ... }:
{
  boot.loader.systemd-boot.enable = true;
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  users.users.alice.isNormalUser = true;
  users.users.bob.isNormalUser = true;

  caisson.home-manager.configurations = {
    # Takes the default selection, which holds the home-manager part
    # of the aspect.
    alice = lib.caisson.home-manager.mkConfiguration { };
    # Selects its modules itself, and so does not get it.
    bob = lib.caisson.home-manager.mkConfiguration {
      moduleImports = lib: [
        lib.caisson.modules.homeManager."caisson/default"
        lib.caisson.modules.homeManager."caisson/nixos-parent"
      ];
    };
  };

  system.stateVersion = "25.11";
}
