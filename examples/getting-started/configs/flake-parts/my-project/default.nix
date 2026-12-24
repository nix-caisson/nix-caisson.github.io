{ ... }:
{ lib, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages.default = pkgs.my-project.greet;
      checks.greeting =
        assert lib.my-project.greeting "Nix" == "Hello, Nix!";
        pkgs.my-project.greet;
    };
}
