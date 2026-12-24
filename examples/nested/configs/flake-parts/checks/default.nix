{ ... }:
{ inputs, ... }:
{
  # treefmt-nix is pinned in tests/dependencies, and `inputs` holds it
  # beside the inputs of the flake.
  imports = [ inputs.treefmt-nix.flakeModule ];

  perSystem = {
    treefmt.programs.nixfmt.enable = true;
  };
}
