# Testing

A caisson project can run unit tests of its library with nix-unit,
test itself from the point of view of another flake with nested
flakes, and keep its test-only pins out of its `flake.lock`. The test
suite of the caisson repository, in its `tests/`, does each of these, and this
page describes the conventions and tools it uses.

## Unit tests

`tests/unit/` holds pure evaluation tests, wired into `checks`. The
caisson repository runs them with nix-unit. Anything that can be tested by
evaluating `lib` belongs here.

When nix-unit runs as a flake check, it runs inside a Nix build. The
check is a derivation. The builder of that derivation runs nix-unit,
and nix-unit evaluates the flake that holds the tests.

Nix runs each builder in a sandbox. Inside the sandbox, the builder
can see a path in the Nix store only when the derivation names that
path as a dependency, and the builder has no network access. So Nix
cannot find a flake input that the tests need, and it cannot download
the input either. The check fails with the message `unable to
download`.

The option `nix-unit.inputs` prevents that. It is an attribute set of
input names and store paths. nix-unit reads each input it lists from
the store path given, and the builder can see those store paths. Each
flake input that the tests read has to be in the set.

A flake that the tests use as a caisson project has inputs too. Those
inputs also have to be in the set, under names such as
`caisson/caisson-core`. `lib.caisson.realizeInputs` builds the whole
set from the inputs of the test flake:

```nix
perSystem.nix-unit.inputs = lib.caisson.realizeInputs inputs;
```

With this, the test flake does not need `follows` to point the inputs
of its inputs back to inputs it already lists. The
[reference entry](reference/lib.md#realizeinputs) says when to give
the function fewer inputs.

## Integration tests: using the project from another flake

The strongest test of a framework is what a project that uses it
sees. Integration tests are nested flakes in `tests/integration/`.
Each one takes the project as an input and tests that the project
behaves as documented. They are written as ordinary flakes:

```nix
{
  inputs = {
    # Standalone equivalent (without shared deps infrastructure):
    #   nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    #   flake-parts.url = "github:hercules-ci/flake-parts";
    #   parent.url = "github:example/my-flake";

    deps.url = "path:../../dependencies";
    parent.url = "path:../../..";

    nixpkgs.follows = "deps/nixpkgs";
    flake-parts.follows = "deps/flake-parts";
  };

  outputs = inputs@{ parent, ... }: {
    # consume `parent` the way any downstream flake would
  };
}
```

## tests/dependencies

`tests/dependencies/` is a small flake with a `flake.lock`. It pins
the inputs that the tests and the formatter need, so the main
`flake.lock` has no test-only pins. The checks live in a flake-parts
partition, and the partition takes its inputs as
`(lib.caisson.pins.flake-compat ./tests/dependencies).dependencies`.
`pins.flake-compat` reads the lock file without evaluating the flake.

## Evaluating the nested flakes

To evaluate a nested flake from a check, the check has to call the
outputs function of the nested flake with `self`, which refers back
to those outputs, and with each of its inputs resolved. Doing that by
hand is the hard part, and `callConsumerFlake` does it. In the checks of the parent flake:

```nix
let
  consumerPool = {
    inherit (inputs) flake-parts nixpkgs;
    deps = inputs.self;      # the tests/dependencies flake
    parent = self;           # the flake under test
  };

  minimalConsumer = lib.my-flake.callConsumerFlake {
    path = self.outPath + "/tests/integration/minimal-consumer";
    pool = consumerPool;
  };
in
{
  checks = minimalConsumer.checks.${system};
}
```

`callConsumerFlake` resolves each input that the nested flake declares
by name: from `overrides` first, then through `follows`, then from the
pool. An input that it cannot resolve throws an error that names the
input and says what to do. Nothing is fetched and no lock file is
read, so the test sees exactly the inputs you pass. The outputs of a
nested flake can be passed in the `overrides` of another, so a test
can chain them: a flake that uses a flake that uses the flake under
test.

See [`callConsumerFlake`](reference/lib.md#callconsumerflake) for the
full signature.

## The checks of a caisson top

The caisson top, the outermost configuration of a project, collects
the checks of the configurations nested in it. It publishes them as
its `checks` output, keyed by system and then by name. Each check has
a category and a sentence saying what it checks. The categories are
`build`, `eval`, `unit`, `vm`, `qemu`, `format`, and any category that
a configuration declares in `caisson.checkCategories`.

- A NixOS configuration declares its `toplevel` check by default.
- A `nixos-test` configuration declares its `test` check, of category
  `vm`.
- A `nix-unit` configuration declares its `unit` check, of category
  `unit`.

`caisson.checks` declares or annotates the checks of a configuration.
`caisson.exportedChecks` selects which of the collected checks the
caisson top publishes. `caisson.checkStages` selects the checks that a
stage builds. The [options reference](reference/options.md) describes
these options.

## Gating evaluation cost

Checks can also limit what evaluation costs; see
[Evaluation weight](eval-weight.md).
