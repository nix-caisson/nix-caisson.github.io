{
  description = "A caisson project whose library, packages and NixOS module other projects consume";

  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        inherit (caisson.lib.caisson.pins.flake inputs)
          dependencies
          root
          ;
        name = "acme";
        systems = [ "x86_64-linux" ];
        projects = { inherit caisson; };
        defaultEcosystemSrc = dependencies: { nixpkgs-lib = dependencies.nixpkgs; };
        inherit (caisson.lib.caisson.conventions ./.)
          modules
          configs
          libOverlays
          pkgOverlays
          ;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
