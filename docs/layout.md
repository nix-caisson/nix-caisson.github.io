# Repository Layout

caisson mandates no layout: registration takes paths, and any
arrangement evaluates. We recommend the conventions below. They say
where a thing belongs, and someone new to a repository that keeps them
finds things where the other repositories put them. A repository that
keeps them registers by naming its root. `lib.caisson.conventions ./.`
gives the `modules`, `configs`, `libOverlays` and `pkgOverlays`
arguments of `mkLib`, each reading the directory of that name. It
also gives `pkgSets`, which declares a package config for each
configuration in `configs/nixpkgs`. A directory that does not exist
registers nothing (see
[`conventions`](reference/lib.md#conventions)). A repository with
another layout writes its registrations by hand. caisson, the
repositories of nix-caisson and the examples of this documentation
keep them.

## The caisson top

`flake.nix` for a project that is a flake, `default.nix` for a project
without a flake, or both. The file holds the call to `mkLib` and the
`mkTopConfiguration` of the configuration it evaluates, and the
substance lives in the directories below.

## configs/

```
configs/<integration>/<config>/default.nix
```

Configurations, grouped by the integration that evaluates them and
named for what they configure. Modules are grouped by class, and
configurations by integration, because integrations share classes: a
configuration under `configs/nixos-minimal/` is a NixOS configuration
of nixos-minimal, and nixos does not take it. The configuration of a
caisson top is registered under the name of the project
(`configs/flake-parts/caisson/` in caisson). In other integrations, a
configuration is named for the thing it describes, such as the
`networking.hostName` of a NixOS configuration, the user of a home-manager
configuration or a deployment.

A configuration declared inside another configuration is registered
under `configs/<integration>/<config>/` as well: the directories are flat, and the
nesting is in the declarations. A NixOS configuration declares the
home-manager configuration `alice`, registered in
`configs/home-manager/alice/`, by name.

## lib-overlays/

```
lib-overlays/<overlay>/default.nix
```

Library overlays by overlay name. We recommend starting with a single
overlay called `default`. The file of an overlay takes the closure
argument set and returns `{ imports ? [ ], overlay }`; see
[Library Overlays](concepts/library-overlays.md). A library overlay
holds functions, and a module a function needs stays under `modules/`,
where the overlay reads it from the registry of its closure
(`closure-lib.caisson.modules.<class>.<name>`).

## pkg-overlays/

```
pkg-overlays/<overlay>/default.nix
```

Package overlays by overlay name, read into the `pkgOverlays` registry
of `mkLib`. The file of an overlay takes the closure argument set and
returns
`{ imports ? [ ], overlay }`, where `overlay` is a nixpkgs overlay. The
overlays named `default` apply to a package config that selects no
others. The package definitions an overlay calls sit beside it, as
`pkg-overlays/default/packages/<package>/default.nix`.

## modules/

```
modules/<class>/<module>/default.nix
modules/<class>/<module>/<attribute>.nix
```

Modules, keyed first by module class and then by the name of the
module. The class directories are the class names: `flake`, `nixos`,
`homeManager`, and `generic` for a module any class may import. The
names `core` and `default` carry meaning in every class: `core` is
forced into every evaluation of the class, and `default` is the
default selection (see [Module classes](concepts/module-classes.md)).

`default.nix` is the entry point of the module and holds its whole
definition at first. An attribute of the definition can move to a file
named for its attribute path: in caisson,
`modules/generic/core/caisson/lib.nix` defines the `caisson.lib`
options of the module `core`. When such a file is split again, it
becomes a directory with a `default.nix`, split by the same rule.

## tests/

```
tests/unit/           # pure evaluation tests, wired into checks
tests/integration/    # nested flakes that consume this flake
tests/dependencies/   # a small flake whose lock pins test-only inputs
```

Unit tests are pure Nix expressions evaluated as a check. Integration
tests are nested flakes that take the project as an input and assert
that composition behaves as documented, from the side of a consumer.
`tests/dependencies/` holds a `flake.nix` and a `flake.lock` that pin
the inputs that the tests and the formatter use, so the
`flake.lock` of the project holds no test-only pins. The checks read
those pins with `pins.flake-compat`. The [Testing](./testing.md) page
covers how the nested flakes are evaluated.

## Other directories

`examples/` (worked examples) and `docs/` (documentation) appear where
a repository has use for them.
