{ ... }:
{ inputs, ... }:
{
  # treefmt-nix is pinned in the eval data directory
  # eval-data-dirs/flake-pins/dev-dependencies, and `inputs` holds it
  # beside the inputs of the flake.
  imports = [ inputs.treefmt-nix.flakeModule ];

  perSystem = {
    treefmt.programs.nixfmt.enable = true;
  };
}
