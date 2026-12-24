{ closure-lib, ... }:
closure-lib.caisson.denish.mkAspect {
  # The part for the NixOS configuration that selects the aspect.
  nixos =
    { ... }:
    {
      programs.gamemode.enable = true;
    };
  # The part for the child home-manager configurations of that NixOS
  # configuration, registered as modules/homeManager/gaming.
  homeManager = closure-lib.caisson.modules.homeManager.gaming;
}
