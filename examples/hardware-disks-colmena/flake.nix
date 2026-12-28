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
    inputs@{ self, caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        dependencies = caisson.lib.caisson.pins.flake inputs;
        root = caisson.lib.caisson.roots.flake self ./.;
        name = "homelab";
        systems = [ "x86_64-linux" ];
        projects = dependencies: { inherit (dependencies) caisson; };
        defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };
        conventions = caisson.lib.caisson.conventions;

        # `topside upgrade` moves disko to its newest release, and the
        # other dependencies as `nix flake update` moves them.
        upgrades.disko = {
          updater = "release";
        };
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
