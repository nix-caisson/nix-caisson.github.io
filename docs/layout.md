# Repository Layout

With this layout, a project registers all of its files with the
expression `caisson.lib.caisson.conventions ./.` in `flake.nix`, which
returns the `modules`, `configs`, `libOverlays`, and `pkgOverlays`
arguments of `mkLib`. Each of them reads the directory of that name.
It also returns `pkgSets`, which declares a package config for each
configuration in `configs/nixpkgs`. A directory that does not exist
registers nothing (see [`conventions`](reference/lib.md#conventions)).

caisson accepts any layout, because each registration is a path. A
project with another layout writes its registrations by hand. We
recommend this layout because someone who knows it finds things in a
new repository where they expect them. caisson, the other repositories
of nix-caisson, and the examples in this documentation use it.

## flake.nix and default.nix

A project that is a flake has a `flake.nix`, and a project without a
flake has a `default.nix`. A project can have a `flake.nix` and a `default.nix`. The file calls
`mkLib`, and its last expression is a `mkTopConfiguration` call that
evaluates the caisson top, the outermost configuration of the project.
The rest of the project lives in the directories below.

## configs/

```
configs/<integration>/<config>/default.nix
```

Configurations, grouped by the integration that evaluates them.
`configs/nixos/` holds NixOS configurations, `configs/home-manager/`
holds home-manager configurations, and so on. Configurations are
grouped by integration, and modules by module class, because
integrations can share a module class: a configuration in
`configs/nixos-minimal/` is evaluated by the nixos-minimal
integration with NixOS modules, and the nixos integration does not
read it.

The caisson top is named after the project: in caisson it is
`configs/flake-parts/caisson/`. Other configurations are named for the
thing they describe, such as the `networking.hostName` of a NixOS
configuration, the user of a home-manager configuration, or a
deployment.

A configuration nested in another configuration is also a directory
of `configs/<integration>/`: the directories stay flat, and the nesting
is written in the declarations. A NixOS configuration nests alice's
home-manager configuration by declaring
`caisson.home-manager.configurations.alice`, and the file of that
configuration is `configs/home-manager/alice/default.nix`.

## lib-overlays/

```
lib-overlays/<overlay>/default.nix
```

Library overlays, by overlay name. We recommend starting with an
overlay named `default`. The file of an overlay is a function that
takes the arguments caisson passes, `{ closure-lib, ... }:`, and returns
`{ imports ? [ ], overlay }`. [Library Overlays](concepts/library-overlays.md)
describes the fields. A library overlay holds functions. A module that
a function needs stays in `modules/`, and the overlay reads it from the
module registry as `closure-lib.caisson.modules.<class>.<name>`.

## pkg-overlays/

```
pkg-overlays/<overlay>/default.nix
```

Package overlays, by overlay name, read into the `pkgOverlays`
argument of `mkLib`. The file of an overlay is a function that takes
the arguments caisson passes, `{ closure-lib, ... }:`, and returns
`{ imports ? [ ], overlay }`, where `overlay` is a nixpkgs overlay. A
package config that selects no overlays applies the overlays named
`default`. The package definitions that an overlay calls go beside it,
as `pkg-overlays/default/packages/<package>/default.nix`.

## modules/

```
modules/<class>/<module>/default.nix
modules/<class>/<module>/<attribute>.nix
```

Modules, by module class and then by module name. The class
directories are named after the classes: `flake`, `nixos`,
`homeManager`, and `generic` for a module that any class can import.
The names `core` and `default` mean something in each class. A `core`
module is imported into each evaluation of its class, and the
`default` modules are imported when a configuration selects no others
(see [Module classes](concepts/module-classes.md)).

`default.nix` is the entry point of the module, and at first it holds
the whole definition. An attribute of the definition can move to a
file named for its attribute path: in caisson,
`modules/nixos/default/caisson/forChildren.nix` defines
`caisson.forChildren` for the NixOS module `default`. When such a file is split again, it
becomes a directory with a `default.nix`, split by the same rule.

## tests/

```
tests/unit/           # pure evaluation tests, wired into checks
tests/integration/    # nested flakes that use this flake as an input
tests/dependencies/   # a small flake whose lock pins test-only inputs
```

Unit tests are pure Nix expressions, evaluated as a check. Integration
tests are nested flakes that take the project as an input and test
that it behaves as documented when another flake uses it.
`tests/dependencies/` holds a `flake.nix` and a `flake.lock` that pin
the inputs that the tests and the formatter use, so the `flake.lock`
of the project has no test-only pins. The checks read those pins with
`pins.flake-compat`. The [Testing](./testing.md) page covers how the
nested flakes are evaluated.

## Other directories

`examples/` holds worked examples, and `docs/` holds documentation,
in repositories that have them.
