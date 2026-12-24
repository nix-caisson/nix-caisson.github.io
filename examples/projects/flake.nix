{
  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    # Another caisson project. Here it is the flake in ./provider; in
    # practice it is a repository, such as github:acme/acme.
    acme.url = "path:./provider";
  };

  outputs =
    inputs@{ caisson, acme, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        inherit (caisson.lib.caisson.pins.flake inputs) dependencies root;
        name = "homelab";
        systems = [ "x86_64-linux" ];

        # The registries of caisson and acme join the registries of this
        # project, their entries under `caisson/<name>` and `acme/<name>`.
        projects = { inherit caisson acme; };

        defaultEcosystemSrc = dependencies: {
          nixpkgs-lib = dependencies.nixpkgs;
          nixos = dependencies.nixpkgs;
        };
        configs = lib: lib.caisson.mkModules ./configs;
        pkgOverlays = lib: lib.caisson.mkPkgOverlays ./pkg-overlays;

        # A package config for each configuration registered in
        # configs/nixpkgs, here `default`.
        pkgSets = lib: lib.caisson.nixpkgs.mkConfigurations { };
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
