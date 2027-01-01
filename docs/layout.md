# Repository layout

This page lists a caisson project's directories and what each one
holds. caisson, the other nix-caisson repositories, and the
examples in this documentation use this layout. Someone who knows it
finds things in a new repository where they expect them.

A project that uses this layout registers all of its files by giving
`lib.caisson.mkLib` a `root`, as in
[Getting started](getting-started.md#flakenix). By default, `mkLib`
then calls `lib.caisson.conventions` with `root.path`, the directory
of `flake.nix`. `conventions` returns the registry arguments to
`mkLib`: `modules`, `configs`, `libOverlays`, `pkgOverlays`,
`evalDataDirs`, and `sourceDirs`. Each of them registers the entries
of the directory named after it, such as `eval-data-dirs` for `evalDataDirs`. For each
of these arguments that the call leaves out, `mkLib` takes the one
that `conventions` returns. `conventions`
also gives `pkgSets`, which declares a package config for each
configuration in `configs/nixpkgs`. A directory that does not exist
registers nothing.

caisson accepts any layout, because each registration is a path. A
project with another layout writes its registrations by hand.
`conventions = null` in the `mkLib` call turns the default off (see
[`conventions`](reference/lib-caisson.md#lib.caisson.conventions)).

## flake.nix and default.nix

A project that is a flake has a `flake.nix`, and a project without a
flake has a `default.nix`. A project can have a `flake.nix` and a
`default.nix`. The file calls `mkLib`, and its last expression is a
`mkTopConfiguration` call that evaluates the top configuration, the
outermost configuration. The rest of the project lives in the
directories below.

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
evaluate it.

The top configuration is named after the project: in caisson it is
`configs/flake-parts/caisson/`. Other configurations are named for the
thing they describe, such as the `networking.hostName` of a NixOS
configuration, the user a home-manager configuration is for, or a
deployment.

A configuration nested in another configuration is also a directory
in `configs/<integration>/`: the directories stay flat, and the nesting
is written in the declarations. A NixOS configuration nests alice's
home-manager configuration by declaring
`caisson.children.home-manager.alice`, and its file is
`configs/home-manager/alice/default.nix`.

## lib-overlays/

```
lib-overlays/<overlay>/default.nix
```

Library overlays, by overlay name. We recommend starting with an
overlay named `default`. An overlay file is a function that
takes the arguments caisson passes, `{ closure-lib, ... }:`, and returns
`{ imports ? [ ], overlay }`.
[Library Overlays](concepts/library-overlays.md) describes the fields.
A library overlay holds functions. A module that a function needs
stays in `modules/`, and the overlay refers to it in the module
registry as `closure-lib.caisson.modules.<class>.<name>`.

## pkg-overlays/

```
pkg-overlays/<overlay>/default.nix
```

Package overlays, by overlay name, registered through the
`pkgOverlays` argument to `mkLib`. An overlay file is a function that takes the
arguments caisson passes, `{ closure-lib, ... }:`, and returns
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
In each class, a module named `core` is imported into each evaluation
for that class. The modules named `default` are imported when a
configuration selects no others
(see [Module classes](concepts/module-classes.md)).

`default.nix` is the entry point, and at first it holds the whole
definition. An attribute in the definition can move to a file named
for its attribute path: in caisson,
`modules/nixos/default/caisson/forDirectChildren.nix` defines
`caisson.forDirectChildren` for the NixOS module `default`. When such a
file is split again, it becomes a directory with a `default.nix`,
split by the same rule.

## eval-data-dirs/

```
eval-data-dirs/<kind>/<name>/
```

Each directory two levels down is an entry, which holds files that
evaluation reads. The first level groups the entries by kind, such as
`ssh-keys` or `flake-pins`, and caisson keeps no list of kinds. The
second level is the name of the entry. `conventions` builds the
`evalDataDirs` argument to `mkLib` from the tree. A configuration gets an entry by name, as
`lib.caisson.evalDataDirs.<kind>.<name>`, so the path does not depend
on where the configuration file sits.

A pin reader is a function under `lib.caisson.pins` that turns a set
of pins into the `dependencies` argument to `mkLib`, as `pins.flake`
does with the flake inputs. A kind that holds pins is named after the
format of the pins, followed by `-pins`.
`eval-data-dirs/flake-pins/<name>/` holds a `flake.nix` and a
`flake.lock` that `lib.caisson.pins.flake-compat` reads.
`eval-data-dirs/npins-pins/<name>/` holds the files that
`lib.caisson.pins.npins` reads. Other kinds hold other files that a
configuration reads, such as public keys in
`eval-data-dirs/ssh-keys/<name>/`. Each entry is the directory itself,
not a separate copy, so `nix flake check --no-build` reads it too.

Do not put secrets in `eval-data-dirs/`. An entry is part of the
project source, which is in the Nix store whenever the project is
evaluated as a flake. Every user on the machine can read the Nix
store.

## source-dirs/

```
source-dirs/<kind>/<name>/
```

Each directory two levels down is an entry, which holds files that a
derivation takes as input, such as the source of a package, a
wallpaper, or a web root. The first level groups the entries by kind, such as
`rust-crates`, `go-modules`, or `python-packages`, and the second
level is the name of the entry. `conventions` builds the
`sourceDirs` argument to `mkLib` from the tree. A configuration gets an entry by name, as
`lib.caisson.sourceDirs.<kind>.<name>`.

Each entry is copied to a separate store path. A derivation that takes
it as `src` therefore depends on that directory alone and not on the
whole project. Do not put secrets in `source-dirs/`, because every
user on the machine can read the Nix store.

[`evalDataDirs`, `sourceDirs`](reference/lib.md#evaldatadirs-sourcedirs)
describes both registries.

## tests/

```
tests/unit/           # pure evaluation tests, wired into checks
tests/integration/    # nested flakes that use this flake as an input
```

Unit tests are pure Nix expressions, evaluated as a check. Integration
tests are nested flakes that take the project as an input and test
that it behaves as documented when another flake uses it.
The inputs that the tests and the formatter use are pinned in the eval
data directory `eval-data-dirs/flake-pins/dev-dependencies/`, so the
main `flake.lock` has no test-only pins. That directory holds a
`flake.nix` and a `flake.lock`. The checks read its pins with
`pins.flake-compat`.
The [Testing](./testing.md) page covers how the nested flakes are
evaluated.

## Other directories

`examples/` holds worked examples, and `docs/` holds documentation,
in repositories that have them.
