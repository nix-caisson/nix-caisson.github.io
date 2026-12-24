let
  # The trees npins pins, fetched by the default.nix npins writes.
  sources = import ./npins;

  # The value of the default.nix of caisson: what caisson exports, with
  # its composed library as `lib` and its manifest as
  # `caisson.manifest`.
  caisson = import sources.caisson;

  lib = caisson.lib.caisson.mkLib {
    # The pinned dependencies, read from npins/sources.json.
    inherit (caisson.lib.caisson.pins.npins ./npins) dependencies;

    # npins does not record the revision of this repository, so the root
    # is read from the git working tree.
    root = caisson.lib.caisson.pins.gitRoot ./.;

    name = "my-project";
    systems = [ "x86_64-linux" ];
    projects = dependencies: { caisson = import dependencies.caisson; };

    # The library and the NixOS module collection come from the nixpkgs
    # pin. The package sets resolve to the pin named nixpkgs.
    defaultEcosystemSrc = dependencies: {
      nixpkgs-lib = dependencies.nixpkgs;
      nixos = dependencies.nixpkgs;
    };

    inherit (caisson.lib.caisson.conventions ./.) configs;
  };
in
# The structural configuration registered under the name of the
# project, configs/structural/my-project.
lib.caisson.structural.mkTopConfiguration { }
