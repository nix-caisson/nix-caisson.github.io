{
  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    home-manager.url = "github:nix-community/home-manager";
  };

  outputs =
    inputs@{ caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        inherit (caisson.lib.caisson.pins.flake inputs)
          dependencies
          root
          ;
        name = "homelab";
        systems = [ "x86_64-linux" ];
        projects = { inherit caisson; };

        # The library and the NixOS module collection come from the
        # nixpkgs input.
        defaultEcosystemSrc = dependencies: {
          nixpkgs-lib = dependencies.nixpkgs;
          nixos = dependencies.nixpkgs;
        };

        inherit (caisson.lib.caisson.conventions ./.)
          modules
          configs
          pkgSets
          ;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
