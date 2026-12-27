{ ... }:
{ inputs, lib, ... }:
{
  imports = [ inputs.flake-parts.flakeModules.partitions ];

  perSystem =
    { pkgs, ... }:
    {
      packages.default = pkgs.hello;
    };

  # The checks come from the partition `checks`, so a flake that uses
  # this project locks none of the pins of tests/dependencies.
  partitionedAttrs.checks = "checks";

  # ANCHOR: checks
  partitions.checks = {
    extraInputs =
      (lib.caisson.pins.flake-compat ../../../tests/dependencies).dependencies;
    module =
      { inputs, self, ... }:
      let
        # The tests/dependencies flake, evaluated from its source over
        # the inputs of the partition. A nested flake follows its
        # inputs as `deps/<name>`.
        deps = lib.caisson.callConsumerFlake {
          path = self.outPath + "/tests/dependencies";
          pool = inputs;
        };

        consumerPool = {
          inherit (inputs)
            flake-parts
            nixpkgs
            ;
          inherit deps;
          parent = self; # the flake under test
        };

        minimalConsumer = lib.caisson.callConsumerFlake {
          path = self.outPath + "/tests/integration/minimal-consumer";
          pool = consumerPool;
        };
      in
      {
        perSystem =
          { system, ... }:
          {
            checks = minimalConsumer.checks.${system};
          };
      };
  };
  # ANCHOR_END: checks
}
