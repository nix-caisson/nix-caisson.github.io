{ ... }:
{ config, lib, ... }:
let
  hooks = config.caisson.git-hooks.configurations.default;
in
{
  caisson.git-hooks.configurations.default =
    lib.caisson.git-hooks.mkConfiguration
      { };

  perSystem =
    { pkgs, system, ... }:
    {
      # The development shell installs the hooks. The childless
      # evaluation of the caisson top holds no git-hooks configuration.
      devShells.default = pkgs.mkShell (
        if lib.caisson.evalManifest.childless then
          { }
        else
          {
            inherit (hooks.${system}.outputs) shellHook;
            packages = hooks.${system}.outputs.enabledPackages;
          }
      );
    };
}
