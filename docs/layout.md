# Repository Layout

With this layout, a project registers all of its files with the line
`conventions = caisson.lib.caisson.conventions;` in its `mkLib` call.
`mkLib` calls `conventions` with `root.path`, the directory of
`flake.nix`. The result holds the `modules`, `configs`, `libOverlays`,
`pkgOverlays`, `evalDataDirs`, and `sourceDirs` arguments. `mkLib`
takes from it each argument that the call leaves out. Each of them
reads the directory named after it, such as `eval-data-dirs` for
`evalDataDirs`. `conventions` also gives `pkgSets`, which declares a
package config for each configuration in `configs/nixpkgs`. A
directory that does not exist registers nothing (see
[`conventions`](reference/lib.md#conventions)).

caisson accepts any layout, because each registration is a path. A
project with another layout writes its registrations by hand. We
recommend this layout because someone who knows it finds things in a
new repository where they expect them. caisson, the other nix-caisson
repositories, and the examples in this documentation use it.

## flake.nix and default.nix

A project that is a flake has a `flake.nix`, and a project without a
flake has a `default.nix`. A project can have a `flake.nix` and a
`default.nix`. The file calls `mkLib`, and its last expression is a
`mkTopConfiguration` call that evaluates the caisson top, the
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
read it.

The caisson top is named after the project: in caisson it is
`configs/flake-parts/caisson/`. Other configurations are named for the
thing they describe, such as the `networking.hostName` of a NixOS
configuration, the user a home-manager configuration is for, or a
deployment.

A configuration nested in another configuration is also a directory
in `configs/<integration>/`: the directories stay flat, and the nesting
is written in the declarations. A NixOS configuration nests alice's
home-manager configuration by declaring
`caisson.home-manager.configurations.alice`, and its file is
`configs/home-manager/alice/default.nix`.

## lib-overlays/

```
lib-overlays/<overlay>/default.nix
```

Library overlays, by overlay name. We recommend starting with an
overlay named `default`. An overlay file is a function that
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
argument to `mkLib`. An overlay file is a function that takes the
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
The names `core` and `default` mean something in each class. A `core`
module is imported into each evaluation for its class, and the
`default` modules are imported when a configuration selects no others
(see [Module classes](concepts/module-classes.md)).

`default.nix` is the entry point, and at first it holds the whole
definition. An attribute in the definition can move to a file named
for its attribute path: in caisson,
`modules/nixos/default/caisson/forChildren.nix` defines
`caisson.forChildren` for the NixOS module `default`. When such a
file is split again, it becomes a directory with a `default.nix`,
split by the same rule.

## eval-data-dirs/ and source-dirs/

```
eval-data-dirs/<kind>/<name>/
source-dirs/<kind>/<name>/
```

Directories of files, by kind and then by name, read into the
`evalDataDirs` and `sourceDirs` arguments to `mkLib`. A configuration
reaches an entry by name, as `lib.caisson.evalDataDirs.<kind>.<name>`
or `lib.caisson.sourceDirs.<kind>.<name>`, so the path does not depend
on where the configuration file sits. The first level is a kind, and
caisson keeps no list of kinds. Each entry is a directory, whatever it
holds.

`eval-data-dirs/` entries are read during evaluation. A kind that
holds pins is named after the pin reader that reads them.
`eval-data-dirs/flake-pins/<name>/` holds a `flake.nix` and a
`flake.lock` that `lib.caisson.pins.flake-compat` reads.
`eval-data-dirs/npins-pins/<name>/` holds the files that
`lib.caisson.pins.npins` reads. Other kinds hold other files that a
configuration reads, such as public keys in
`eval-data-dirs/ssh-keys/<name>/`. Each entry is the directory itself,
not a copy in the store, so `nix flake check --no-build` reads it too.

Files meant to end up in the store, such as the source of a package,
a wallpaper, or a web root, go in `source-dirs/`, under kinds such as
`rust-crates`, `go-modules`, and `python-packages`. Each entry is
copied to a separate store path. A derivation that takes it as `src`
therefore depends on that directory alone and not on the whole
project.

Nothing in either directory is for secrets: an entry of `source-dirs/`
is copied into the store, and an entry of `eval-data-dirs/` is in the
store whenever the tree that holds it is.
[`evalDataDirs`, `sourceDirs`](reference/lib.md#evaldatadirs-sourcedirs-mkevaldatadir-mksourcedir)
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
