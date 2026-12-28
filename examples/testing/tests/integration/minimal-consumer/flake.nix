{
  inputs = {
    # Standalone equivalent (without shared deps infrastructure):
    #   nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    #   flake-parts.url = "github:hercules-ci/flake-parts";
    #   parent.url = "github:example/my-flake";

    deps.url = "path:../../../eval-data-dirs/flake-pins/dev-dependencies";
    parent.url = "path:../../..";

    nixpkgs.follows = "deps/nixpkgs";
    flake-parts.follows = "deps/flake-parts";
  };

  # The flake uses `parent` the way any flake that depends on it does.
  outputs =
    { parent, ... }:
    {
      checks.x86_64-linux.package = parent.packages.x86_64-linux.default;
    };
}
