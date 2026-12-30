# SPDX-License-Identifier: MIT
{

  description = "The website of caisson and the nix-caisson projects";

  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs.lib mirror. The package sets
    # take nixpkgs.
    nixpkgs-lib.url = "github:nix-community/nixpkgs.lib";
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs-lib";
  };

  outputs =
    inputs@{ caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        dependencies = caisson.lib.caisson.pins.flake inputs;
        root = caisson.lib.caisson.roots.flake inputs ./.;
        # The repository, which packages/site/package.nix builds the
        # website from.
        sourceDirs = lib: { websites.nix-caisson-site = lib.caisson.mkSourceDir ./.; };
        name = "nix-caisson-site";
        systems = [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ];
        projects = dependencies: {
          inherit (dependencies) caisson;
        };
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };

}
