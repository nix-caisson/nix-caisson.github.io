# SPDX-License-Identifier: MIT
#
# The pins the examples under examples/ are evaluated against.
# tests/examples/check.sh reads flake.lock and passes the pins to the
# evaluation of an example as --override-input flags, except caisson,
# which it takes from the main branch of caisson unless CAISSON_REF
# names another revision. Nothing evaluates the outputs of this flake.
{
  inputs.caisson.url = "github:nix-caisson/caisson";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.nixpkgs-lib.url = "github:nix-community/nixpkgs.lib";
  inputs.flake-parts.url = "github:hercules-ci/flake-parts";
  inputs.home-manager.url = "github:nix-community/home-manager";
  inputs.colmena.url = "github:zhaofengli/colmena";
  inputs.disko.url = "github:nix-community/disko";
  inputs.topside.url = "github:nix-caisson/topside";
  inputs.git-hooks.url = "github:cachix/git-hooks.nix";
  inputs.git-hooks.flake = false;
  inputs.nixops4.url = "github:nixops4/nixops4";
  inputs.nixops4-nixos.url = "github:nixops4/nixops4-nixos";
  outputs = { ... }: { };
}
