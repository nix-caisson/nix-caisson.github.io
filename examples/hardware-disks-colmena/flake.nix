{
  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    disko.url = "github:nix-community/disko";
    colmena.url = "github:zhaofengli/colmena";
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
        projects = dependencies: { inherit (dependencies) caisson; };
        defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };
        inherit (caisson.lib.caisson.conventions ./.) configs;

        # `topside upgrade` moves disko to its newest release, and the
        # other dependencies as `nix flake update` moves them.
        upgrades.disko = {
          updater = "release";
        };
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
