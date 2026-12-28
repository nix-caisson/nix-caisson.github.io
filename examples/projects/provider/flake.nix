{
  description = "A library, packages, and a NixOS module for other projects";

  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ self, caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        dependencies = caisson.lib.caisson.pins.flake inputs;
        root = caisson.lib.caisson.roots.flake self ./.;
        name = "acme";
        systems = [ "x86_64-linux" ];
        projects = dependencies: { inherit (dependencies) caisson; };
        conventions = caisson.lib.caisson.conventions;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
