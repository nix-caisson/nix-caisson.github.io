{ ... }:
{ lib, ... }:
{
  # The NixOS configurations nested in the workstations group, at any
  # depth, get the desktop module by default.
  caisson.forChildren.extraDefaultModuleImports.nixos = lib: [ lib.caisson.modules.nixos.desktop ];

  # The nearest NixOS configurations in the workstations group get the
  # backup module by default. A NixOS configuration nested in another
  # NixOS configuration, such as laptop-installer in laptop, does not.
  caisson.forNearestChildren.extraDefaultModuleImports.nixos = lib: [
    lib.caisson.modules.nixos.backup
  ];

  caisson.nixos.configurations.laptop = lib.caisson.nixos.mkConfiguration { };
}
