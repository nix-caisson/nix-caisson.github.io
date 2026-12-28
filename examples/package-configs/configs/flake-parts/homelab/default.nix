{ ... }:
{ ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages.status = pkgs.homelab.status;
      packages.tools = pkgs.homelab.tools;
    };
}
