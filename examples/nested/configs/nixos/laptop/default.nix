{ ... }:
{ config, lib, ... }:
{
  boot.loader.systemd-boot.enable = true;
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  users.users.alice = {
    isNormalUser = true;
    description = "Alice Liddell";
    extraGroups = [ "wheel" ];
  };

  # The home-manager configuration of alice, registered in
  # configs/home-manager/alice.
  caisson.home-manager.configurations = {
    alice = lib.caisson.home-manager.mkConfiguration { };
  };

  # Every home-manager configuration nested in the laptop's NixOS
  # configuration imports git-identity unless it selects its modules
  # itself.
  caisson.forChildren.extraDefaultModuleImports.homeManager = lib: [
    lib.caisson.modules.homeManager.git-identity
  ];

  # A file that holds the name git records for alice, read from her
  # home-manager configuration. The childless evaluation of this NixOS
  # configuration holds no home-manager configuration to read.
  environment.etc."alice-git-name".text =
    let
      alice = config.caisson.home-manager.configurations.alice.x86_64-linux;
    in
    if lib.caisson.evalManifest.childless then
      ""
    else
      alice.value.config.programs.git.settings.user.name;

  system.stateVersion = "25.11";
}
