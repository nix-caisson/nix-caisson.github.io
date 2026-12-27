{
  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    # The source of NixOps4's component modules.
    nixops4.url = "github:nixops4/nixops4";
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

        inherit (caisson.lib.caisson.conventions ./.) configs;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
