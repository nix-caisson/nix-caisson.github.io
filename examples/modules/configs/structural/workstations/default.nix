{ ... }:
{ lib, ... }:
{
  # Every NixOS configuration declared inside workstations, at any
  # depth, imports the desktop module without listing it.
  caisson.forChildren.extraDefaultModuleImports.nixos = lib: [
    lib.caisson.modules.nixos.desktop
  ];

  # The nearest NixOS configurations declared inside workstations
  # import the backup module without listing it. A NixOS configuration
  # declared inside another, such as laptop-installer in laptop, does not.
  caisson.forNearestChildren.extraDefaultModuleImports.nixos = lib: [
    lib.caisson.modules.nixos.backup
  ];

  caisson.nixos.configurations.laptop = lib.caisson.nixos.mkConfiguration { };
}
