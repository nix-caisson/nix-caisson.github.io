{
  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    # The source of git-hooks.nix. The integration imports its modules
    # and evaluates them, so it needs none of the inputs of its flake.
    git-hooks.url = "github:cachix/git-hooks.nix";
    git-hooks.flake = false;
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

        defaultEcosystemSrc = dependencies: {
          git-hooks = dependencies.git-hooks;
        };

        inherit (caisson.lib.caisson.conventions ./.)
          modules
          configs
          libOverlays
          ;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
