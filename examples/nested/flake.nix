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
    inputs@{ caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        inherit (caisson.lib.caisson.pins.flake inputs)
          dependencies
          root
          ;
        name = "homelab";
        systems = [ "x86_64-linux" ];
        projects = dependencies: { inherit (dependencies) caisson; };

        # The NixOS module collection comes from the nixpkgs input.
        defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };

        inherit (caisson.lib.caisson.conventions ./.)
          modules
          configs
          evalDataDirs
          pkgSets
          ;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
