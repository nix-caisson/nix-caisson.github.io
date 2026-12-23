{ ... }:
{ lib, ... }:
{
  # The NixOS configurations declared inside this group, at any depth,
  # get the desktop module by default.
  caisson.forChildren.extraDefaultModuleImports.nixos = lib: [ lib.caisson.modules.nixos.desktop ];

  # The nearest NixOS configurations declared inside this group get the
  # backup module by default. A NixOS configuration declared inside
  # such a configuration does not.
  caisson.forNearestChildren.extraDefaultModuleImports.nixos = lib: [
    lib.caisson.modules.nixos.backup
  ];

  caisson.nixos.configurations.laptop = lib.caisson.nixos.mkConfiguration { };
}
