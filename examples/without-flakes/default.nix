let
  # The trees npins pins, fetched by the default.nix npins writes.
  sources = import ./npins;

  # The flake outputs of caisson, evaluated by flake-compat from the
  # flake.lock of caisson, so that `caisson.lib` is the library caisson
  # publishes.
  caisson = (import sources.flake-compat { src = sources.caisson; }).outputs;

  lib = caisson.lib.caisson.mkLib {
    # The pinned dependencies, read from npins/sources.json.
    inherit (caisson.lib.caisson.pins.npins ./npins) dependencies;

    # npins does not record the revision of this repository, so the root
    # is read from the git working tree.
    root = caisson.lib.caisson.pins.gitRoot ./.;

    name = "my-project";
    systems = [ "x86_64-linux" ];
    projects = { inherit caisson; };

    # The library and the NixOS module collection come from the nixpkgs
    # pin. The package sets resolve to the pin named nixpkgs.
    defaultEcosystemSrc = dependencies: {
      nixpkgs-lib = dependencies.nixpkgs;
      nixos = dependencies.nixpkgs;
    };

    # The configurations, and the package configs: with no
    # configuration in configs/nixpkgs, the package config named
    # `default`, which the NixOS configuration runs on.
    inherit (caisson.lib.caisson.conventions ./.) configs pkgSets;
  };
in
# The structural configuration registered under the name of the
# project, configs/structural/my-project.
lib.caisson.structural.mkTopConfiguration { }
