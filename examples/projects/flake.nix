{
  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    # Another caisson project. Here it is the flake in ./provider; in
    # practice it is a repository, such as github:acme/acme.
    acme.url = "path:./provider";
  };

  outputs =
    inputs@{
      self,
      caisson,
      acme,
      ...
    }:
    let
      lib = caisson.lib.caisson.mkLib {
        dependencies = caisson.lib.caisson.pins.flake inputs;
        root = caisson.lib.caisson.roots.flake self ./.;
        name = "homelab";
        systems = [ "x86_64-linux" ];

        # The registries of caisson and acme join the registries of this
        # project, their entries under `caisson/<name>` and `acme/<name>`.
        projects = dependencies: { inherit (dependencies) caisson acme; };

        defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };
        # The `pkgSets` of `conventions` declares a package config for
        # each configuration registered in configs/nixpkgs, here
        # `default`.
        conventions = caisson.lib.caisson.conventions;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
