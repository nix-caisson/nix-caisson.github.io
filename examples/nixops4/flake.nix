{
  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The library comes from the nixpkgs input.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    # The source of NixOps4's component modules.
    nixops4.url = "github:nixops4/nixops4";
    # The source of the `apply` NixOS module, which builds the script
    # that a resource runs on its machine to switch to its configuration.
    nixops4-nixos.url = "github:nixops4/nixops4-nixos";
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

        # The NixOS module collection comes from the nixpkgs input.
        defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };

        conventions = caisson.lib.caisson.conventions;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
