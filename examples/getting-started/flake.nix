{
  description = "A first project that uses caisson";

  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        # The pinned dependencies of the project and its identity, read
        # from the inputs of the flake.
        inherit (caisson.lib.caisson.pins.flake inputs) dependencies root;

        # The name of the project: the namespace its lib overlays
        # contribute to (`lib.my-project`) and the name of the
        # configuration registered in configs/flake-parts/my-project.
        name = "my-project";

        # The systems the configurations are evaluated for.
        systems = [ "x86_64-linux" ];

        # The integrations of caisson join the library under
        # `lib.caisson`, and its modules join the module registry under
        # `caisson/<name>`.
        projects = { inherit caisson; };

        # The library of nixpkgs comes from the nixpkgs input. The
        # other ecosystems resolve to the input of their name.
        defaultEcosystemSrc = dependencies: { nixpkgs-lib = dependencies.nixpkgs; };

        # The registrations, read from the directories.
        modules = lib: lib.caisson.mkModules ./modules;
        configs = lib: lib.caisson.mkModules ./configs;
        libOverlays = lib: lib.caisson.mkLibOverlays ./lib-overlays;
        pkgOverlays = lib: lib.caisson.mkPkgOverlays ./pkg-overlays;

        # The package config named `default`, whose sets apply the
        # package overlays named `default`.
        pkgSets = lib: { default = lib.caisson.nixpkgs.mkConfiguration { }; };
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
