# Repository Layout

caisson mandates nothing about layout: registration takes paths, and
any arrangement evaluates. We recommend the conventions below because
they have proven to work for us, they resolve ambiguity about where a
thing belongs, and they make it easier for someone new to a repository
to come up to speed. A repository that keeps them registers by naming
the directories, as in `modules = lib: lib.caisson.mkModules ./modules;`.
A repository with another layout writes its registrations by hand. This repository and its
integrations use them, and the documentation and the
`examples/literate-flake` example assume them.

## flake.nix

Wiring only: `mkLib` and `lib.caisson.flake-parts.mkTopConfiguration`. The substance lives in the
directories below.

## configs/

```
configs/<integration>/<config>/
```

Configurations, grouped by the integration that evaluates them and
named for **what they configure**. Modules are grouped by class, and
configurations by integration, because integrations share classes: a
configuration under `configs/nixos-minimal/` is a NixOS configuration
of nixos-minimal, and nixos does not take it. A flake-parts config
configures the flake itself, so there is typically exactly one, named
after the flake (this repository uses `configs/flake-parts/caisson/`)
or `default`. In other integrations,
a config is named for the thing it describes, such as the host name
of a NixOS configuration, the user of a home-manager configuration or
a deployment.

## lib-overlays/

```
lib-overlays/<overlay>/
```

Library overlays by overlay name; most flakes start with a single
overlay called `default`. Each is a file taking the closure arg list
and returning `{ imports ? [ ], overlay }`; see
[Library Overlays](concepts/library-overlays.md).

## modules/

```
modules/<class>/<module>/default.nix
modules/<class>/<module>/<flake-name>/*.nix
```

Reusable modules, keyed first by module class (directory names are the
class names: `flake`, `nixos`, `homeManager`, and `generic` for a
module any class may import), then by the module's name. The names
`core` and `default` carry meaning in every class: `core` is forced
into every evaluation of the class, and `default` is the default
default (see
[Module classes](concepts/module-classes.md)); the conventional
exported module is `modules/<class>/default/`. `default.nix` is the
module's entry point, and its implementation files sit under a
directory named for the defining flake, grouped by the option
namespace they declare, in this repository,
`modules/generic/core/caisson/lib.nix` declares the `caisson.lib.*`
options.

## pkgs/

```
pkgs/<package>/            # or, in flakes with many packages:
pkgs/<flake-name>/<package>/
```

Package definitions. How package sets are built is the domain of the
`nixpkgs` integration, and package overlays are registered through the
`pkgOverlays` argument of `mkLib` (see [Library Overlays](concepts/library-overlays.md));
`pkgs/` is the conventional home for package expressions.

## Package overlays

Package overlays follow the same safety ideas as library overlays
(namespacing, input closure, declared dependencies), with their entries
registered through `mkLib`'s `pkgOverlays` argument and read from the
`pkgOverlays` registry. See
[Library Overlays](concepts/library-overlays.md) for the
shared principles.

## tests/

```
tests/unit/           # pure evaluation tests, wired into checks
tests/integration/    # nested flakes that consume this flake
tests/dependencies/   # a small flake whose lock pins test-only inputs
```

Unit tests are pure Nix expressions evaluated as a check. Integration
tests are nested flakes that take the project as an input and assert
that composition behaves as documented: consumption tested from the
outside, the way a consumer would experience it. `tests/dependencies/`
is a lock-bearing flake that pins inputs used only by the test and
formatter machinery, so the main `flake.lock` stays free of
test-only pins (it feeds the checks partition via
`pins.flake-compat`). The [Testing](./testing.md) page covers how the
nested flakes are evaluated.

## Other directories

`examples/` (worked examples; `examples/literate-flake/` here) and
`docs/` (these pages) appear where a repository has use for them.
