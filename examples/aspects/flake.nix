{
  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    home-manager.url = "github:nix-community/home-manager";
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

        # The lib overlay of caisson that writes aspects. The entry
        # `default` of caisson does not import it.
        extraLibOverlayImports = lib: [
          lib.caisson-core.libManifest.libOverlays."caisson/denish"
        ];

        defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };

        modules = lib: lib.caisson.mkModules ./modules;
        configs = lib: lib.caisson.mkModules ./configs;
        pkgSets = lib: { default = lib.caisson.nixpkgs.mkConfiguration { }; };
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
