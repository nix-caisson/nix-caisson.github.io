{ ... }:
{ lib, ... }:
{
  # The package overlays named `default` and `<project>/default` apply
  # by default, so the sets hold `pkgs.homelab.status`. The overlay
  # `tools` is applied as well.
  caisson.nixpkgs.extraOverlays = [ lib.caisson.pkgOverlays.tools ];

  # An option of nixpkgs, as `import nixpkgs { config = …; }` takes it.
  allowUnfree = false;
}
