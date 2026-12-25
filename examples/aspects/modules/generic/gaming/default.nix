{ closure-lib, ... }:
closure-lib.caisson.denish.mkAspect {
  # The part for the NixOS configuration that selects the aspect,
  # registered as modules/nixos/gaming.
  nixos = closure-lib.caisson.modules.nixos.gaming;
  # The part for the child home-manager configurations of that NixOS
  # configuration, registered as modules/homeManager/gaming.
  homeManager = closure-lib.caisson.modules.homeManager.gaming;
}
