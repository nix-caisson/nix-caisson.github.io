{
  description = "A project that declares its package configs";

  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        dependencies = caisson.lib.caisson.pins.flake inputs;
        # Given a root, mkLib takes `lib.caisson.conventions` by
        # default. Its `pkgSets` declares a package config for each
        # configuration registered in configs/nixpkgs, here `default`.
        root = caisson.lib.caisson.roots.flake inputs ./.;
        name = "homelab";
        systems = [ "x86_64-linux" ];
        projects = dependencies: { inherit (dependencies) caisson; };
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
