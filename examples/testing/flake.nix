{
  description = "A project that tests itself from another flake";

  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        inherit (caisson.lib.caisson.pins.flake inputs)
          dependencies
          root
          ;
        name = "my-project";
        systems = [ "x86_64-linux" ];
        projects = dependencies: { inherit (dependencies) caisson; };
        inherit (caisson.lib.caisson.conventions ./.)
          configs
          evalDataDirs
          ;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
