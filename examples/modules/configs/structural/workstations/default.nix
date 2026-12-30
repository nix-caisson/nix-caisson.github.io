{ ... }:
{ lib, ... }:
{
  # Every NixOS configuration nested in workstations, at any depth,
  # imports the desktop module without listing it.
  caisson.forChildren.extraDefaultModuleImports.nixos = lib: [
    lib.caisson.modules.nixos.desktop
  ];

  # The nearest NixOS configurations nested in workstations import the
  # backup module without listing it. A NixOS configuration that another
  # NixOS configuration declares, such as laptop-installer in laptop,
  # does not.
  caisson.forNearestChildren.extraDefaultModuleImports.nixos = lib: [
    lib.caisson.modules.nixos.backup
  ];

  # Every NixOS configuration nested in workstations, at any depth, has
  # the tag workstation.
  caisson.forChildren.extraDefaultTags.nixos = [ "workstation" ];

  caisson.children.nixos.laptop = lib.caisson.nixos.mkConfiguration { };
}
