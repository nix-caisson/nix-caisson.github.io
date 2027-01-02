{ ... }:
# ANCHOR: checks
{ inputs, lib, ... }:
let
  # The dev-dependencies flake, evaluated from its source over the
  # inputs of this configuration. A nested flake follows its inputs as
  # `deps/<name>`.
  deps = lib.caisson.callConsumerFlake {
    path = lib.caisson.evalDataDirs.flake-pins.dev-dependencies;
    pool = inputs;
  };

  consumerPool = {
    inherit (inputs)
      flake-parts
      nixpkgs
      ;
    inherit deps;
    # The flake under test, evaluated from its source over the inputs
    # of this configuration.
    parent = lib.caisson.callConsumerFlake {
      path = lib.caisson.root.path;
      pool = inputs;
    };
  };

  minimalConsumer = lib.caisson.callConsumerFlake {
    path = lib.caisson.root.path + "/tests/integration/minimal-consumer";
    pool = consumerPool;
  };
in
{
  systems = [ "x86_64-linux" ];

  perSystem =
    { system, ... }:
    {
      checks = minimalConsumer.checks.${system};
    };
}
# ANCHOR_END: checks
