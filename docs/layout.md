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
`evalDataDirs`, `sourceDirs`, and `packages`. Each of them registers
the entries of the directory named after it, such as `eval-data-dirs`
for `evalDataDirs`. For each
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

## packages/

```
packages/<attr.path>/package.nix
```

The project's packages, one directory per package.
`lib.caisson.mkPackages` builds the `packages` argument to `mkLib`
from the directory.
A `package.nix` takes the closure as its first argument list, as a
module file does, and returns the function that `callPackage` calls,
as a `package.nix` in nixpkgs is:

```nix
{ closure-lib, ... }:
{ rustPlatform }:
rustPlatform.buildRustPackage {
  pname = "topside";
  version = "0.1.0";
  src = closure-lib.caisson.sourceDirs.rust-crates.topside;
  cargoLock.lockFile =
    closure-lib.caisson.sourceDirs.rust-crates.topside + "/Cargo.lock";
}
```

`closure-lib` is the project's library, so a package uses
`closure-lib.caisson.sourceDirs` and the project's library functions
in any package set the project's overlay is applied to. It is bound
when caisson imports the file, so it is no argument of `callPackage`,
and `.override` cannot replace it. `lib` is the `lib` of the package
set. A package that uses nothing from the closure starts with
`{ ... }:`.

The directory name is the attribute path of the package, split on
dots. A segment that holds a dot is written in double quotes, as in
Nix: `nodePackages."foo.js"`. The path places the package in the
package set:

| Directory | Package |
| --- | --- |
| `packages/topside/` | `pkgs.topside.topside` |
| `packages/kdePackages.qtTopside/` | `pkgs.topside.kdePackages.topside-kdePackages.qtTopside` |
| `packages/tools.x/` | `pkgs.topside.tools.topside-tools.x` |

The table is for a project named `topside`.

- `pkgs.<project>` is a `makeScope` scope that holds the root
  packages.
- A package at `L.<name>` is in the subscope `<project>-<last segment
  of L>`. Where nixpkgs has a scope at `L`, `pkgs.<project>.L` is that
  scope with the subscope added through its `overrideScope`, or its
  `extend` where it has no `overrideScope`, as in Haskell package
  sets. Where nixpkgs has no scope at `L`, the subscope is a fresh
  `makeScope` scope. A misspelled scope name is therefore a scope of
  the project alone, and the package's dependencies on the scope's
  members fail at build time.
- A segment that is not a scope, such as `haskell` and
  `haskell.packages` in `haskell.packages.ghc96`, adds no subscope
  when no package lies directly under it.

`callPackage` in a subscope is built from the `callPackage` of the
scope it is in, so `mkDerivation` in a Haskell package set works as in
nixpkgs. It looks
a name up in this order, and the first match wins:

1. the project's packages at `L`;
2. the nixpkgs scope at `L`;
3. the same lookup for the parent of `L`;
4. the project's root packages;
5. the package set.

For `kdePackages`, a package gets the other members of
`topside-kdePackages`, then the members of `kdePackages`, then
topside's root packages, so `topside` is the package, then the
top level of nixpkgs. A package of nixpkgs never gets a package of
the project as an argument, so its derivation does not change. A project's package
shadows a nixpkgs package of the same name for the project's
packages, and caisson refuses no collision.

caisson registers the overlay that places the packages as the package
overlay `default`, so every package config that applies the overlays
named `default` holds them, and a project that lists this one does
too. A `pkg-overlays/default/` that the project writes takes the
place of that overlay. The flake's `packages.<system>` output holds
every package, keyed by its attribute path, such as
`packages.x86_64-linux."kdePackages.qtTopside"`, taken from the
package set. `nix build '.#"kdePackages.qtTopside"'` builds it.

A project with many packages shards the directory as nixpkgs' by-name
does: `packages/<shard>/<attr.path>/package.nix`, where the shard is
the first two characters of the last segment, lowercased, as in
`packages/qt/kdePackages.qtTopside/`. The project passes the sharded
reader in its `conventions`:

```nix
conventions =
  root:
  caisson.lib.caisson.conventions root
  // {
    packages = lib: lib.caisson.mkShardedPackages (root + "/packages");
  };
```

The reader does not check the shard. A package under the wrong shard
gets the attribute path of its directory name.

## pkg-overlays/

```
pkg-overlays/<overlay>/default.nix
```

Package overlays, by overlay name, registered through the
`pkgOverlays` argument to `mkLib`. An overlay file is a function that takes the
arguments caisson passes, `{ closure-lib, ... }:`, and returns
`{ imports ? [ ], overlay }`, where `overlay` is a nixpkgs overlay. A
package config that selects no overlays applies the overlays named
`default`. A package belongs in `packages/`. An overlay changes what
the package set holds, such as a nixpkgs package built with other
options, or adds packages that a package config selects, as the
`tools` overlay in [Package configs](guides/package-configs.md) does.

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
so its files can be read under `nix flake check --no-build` too.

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

Each entry is the directory itself. A derivation that takes it as
`src` depends on that directory alone, not on the whole project.
`lib.fileset.toSource` takes an entry as `root`, to narrow it to the
files a build reads. Do not put secrets in `source-dirs/`, because
every user on the machine can read the Nix store.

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
