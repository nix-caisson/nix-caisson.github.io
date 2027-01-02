# Testing

A caisson project can unit-test its library with nix-unit. The
library is the `lib` that `mkLib` builds for the project, as
[Getting started](getting-started.md#flakenix) shows. A project can
also test itself from the point of view of another flake with nested
flakes, and keep its test-only pins out of its `flake.lock`. The test
suite in the caisson repository, under `tests/`, does each of these
with the conventions and tools below. The last section lists the
checks that caisson declares for a project's configurations.

## Unit tests

`tests/unit/` holds pure evaluation tests, wired into `checks`. The
caisson repository runs them with nix-unit. A test that needs only an
evaluation of `lib` goes in `tests/unit/`.

When nix-unit runs as a flake check, it runs inside a Nix build. The
check is a derivation. Its builder runs nix-unit, and nix-unit
evaluates the flake that holds the tests.

Nix runs each builder in a sandbox. Inside the sandbox, the builder
can see a path in the Nix store only when the derivation names that
path as a dependency, and the builder has no network access. So Nix
cannot find a flake input that the tests need, and it cannot download
the input either. The check fails with the message `unable to
download`.

The `nix-unit.inputs` option prevents that. It is an attribute set of
input names and store paths. nix-unit loads each input it lists from
the store path given, and the builder can see those store paths. Each
flake input that the tests use has to be in the set.

A flake that the tests use as a caisson project has inputs too. Those
inputs also have to be in the set, under names such as
`caisson/caisson-core`. `lib.caisson.realizeInputs` builds the whole
set from the inputs to the test flake:

```nix
perSystem.nix-unit.inputs = lib.caisson.realizeInputs inputs;
```

With this, the test flake does not need `follows` to point the inputs
of its inputs back to inputs it already lists. The
[reference entry](reference/lib-caisson.md#lib.caisson.realizeInputs) says when to give
the function fewer inputs.

## Integration tests

Integration tests check what a flake that uses the project gets from
it. They
are nested flakes in `tests/integration/`.
Each one takes the project as an input and tests that the project
behaves as documented. They are written as ordinary flakes:

```nix
{{#include ../examples/testing/tests/integration/minimal-consumer/flake.nix}}
```

## Test pins

`eval-data-dirs/flake-pins/dev-dependencies/` is a small flake with a
`flake.lock`. It pins the inputs that the tests and the formatter need,
so the main `flake.lock` has no test-only pins. It is an eval data
directory. An eval data directory is a directory under
`eval-data-dirs/<kind>/<name>/` that holds files that evaluation
reads. The library holds each one by kind and name.
[Repository layout](layout.md#eval-data-dirs) describes them. The
library holds this one as
`lib.caisson.evalDataDirs.flake-pins.dev-dependencies`. The checks
are in a flake-parts configuration nested in the top configuration.
It adds those pins to the flake's pins with
`dependencies = lib.caisson.pins.flake-compat lib.caisson.evalDataDirs.flake-pins.dev-dependencies;`,
so a flake that uses the project locks none of them.
`pins.flake-compat` reads the lock file without evaluating the flake.

## Evaluating the nested flakes

To evaluate a nested flake from a check, the check has to call the
`outputs` function in the nested flake with `self`, which refers back
to those outputs, and with each of its inputs resolved.
`lib.caisson.callConsumerFlake` makes that call. In
`examples/testing`, the top configuration of the flake under test
declares a flake-parts configuration nested in it, `checks`:

```nix
{{#include ../examples/testing/configs/flake-parts/my-project/default.nix:checks}}
```

The nested configuration `checks` declares the checks:

```nix
{{#include ../examples/testing/configs/flake-parts/checks/default.nix:checks}}
```

The configuration evaluates the `dev-dependencies` flake from its
source with `callConsumerFlake` too, as `deps`. A nested flake that
declares `nixpkgs.follows = "deps/nixpkgs"` then gets the `nixpkgs`
that the configuration pins. It evaluates the flake under test the
same way, from `lib.caisson.root.path`, and passes it to the nested
flake as `parent`. In a nested configuration, `self` is the flake of
that configuration, so `self` cannot stand for the flake under test.

`lib.caisson.root.path` is the source tree of the flake under test,
and the configuration imports the nested flake from under it. It is
the `./.` that flake.nix gives `roots.flake`, so using it forces
nothing of the flake's outputs. The top configuration gathers the
checks of `checks` into its `checks` output, with `registries` and
`default-package`.

`callConsumerFlake` resolves each input that the nested flake declares
by name: from `overrides` first, then through `follows`, then from the
pool. An input that it cannot resolve throws an error that names the
input and says what to do. Nothing is fetched and no lock file is
read, so the test gets exactly the inputs you pass. The outputs from
a nested flake can be passed in the `overrides` for another. A test
can chain them that way, to test a flake that uses a flake that uses
the flake under test.

See [`callConsumerFlake`](reference/lib-caisson.md#lib.caisson.callConsumerFlake)
for the full signature.

## Checks in a top configuration

A configuration is a file that caisson evaluates with one tool, as
[Configurations and modules](concepts/configurations-and-modules.md)
describes. The top configuration is the outermost configuration, as
the [Overview](overview.md#terms) defines. It collects the checks from
the configurations nested in it, other than a
[deferred configuration](reference/lib.md#deferred-configurations) or
a configuration nested in a deferred configuration. By default, it
publishes them as its `checks` output, keyed by system and then by name. Each check
has a category and a description of what it checks. The categories are
`build`, `eval`, `unit`, `vm`, `qemu`, `format`, and any category that
a configuration declares in `caisson.checkCategories`.

- A NixOS configuration declares its `toplevel` check by default.
- A `nixos-test` configuration declares its `test` check, in the `vm`
  category.
- A `nix-unit` configuration declares its `unit` check, in the `unit`
  category.

`caisson.checks` declares or annotates the checks on a configuration.
`caisson.exportedChecks` selects which of the collected checks the
top configuration publishes. `caisson.checkStages` selects the checks that a
stage builds. The [options reference](reference/options.md) describes
these options.
[Checks, upgrades, and topside](guides/checks-and-topside.md#checks)
shows how to list and build the checks.

## Gating evaluation cost

A check can also fail when evaluation costs more than a committed
baseline. [Evaluation weight](eval-weight.md) describes that check.
