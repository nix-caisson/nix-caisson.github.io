# Getting started

This guide sets up a project that uses caisson: the call to `mkLib`
that composes its library, the directories its registrations are read
from, and the caisson top that evaluates its configuration. The
project here is a flake. caisson does not require flakes, and
[Without flakes](#without-flakes) at the end of this page sets up a
project pinned with npins.

The files on this page are the files of the example in
[`examples/getting-started`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/getting-started)
of the repository of this site. The site's CI evaluates that example
against the main branch of caisson.

## The layout

```
flake.nix
configs/flake-parts/my-project/default.nix
lib-overlays/default/default.nix
modules/flake/default/default.nix
pkg-overlays/default/default.nix
```

Functions of caisson read the directories into registries:

- `modules/<class>/<name>/default.nix` holds modules, by module
  class. `flake` is the class of flake-parts modules.
- `configs/<integration>/<name>/default.nix` holds configurations, by
  the integration that evaluates them.
- `lib-overlays/<name>/default.nix` holds library overlays.
- `pkg-overlays/<name>/default.nix` holds package overlays.

The entries named `default` have a meaning in the registries: they are
what a configuration, a package set or a library selects when it
selects nothing itself. [Repository layout](layout.md) describes the
layout in full.

## flake.nix

```nix
{{#include ../examples/getting-started/flake.nix}}
```

`caisson.lib.caisson.mkLib` composes the library of the project, and
everything else is read from that library.

- `dependencies` and `root` come from a pin reader. `pins.flake` reads
  the inputs of the flake: the inputs become dependencies under their
  names, and `self` becomes the root. A file the project registers
  reads a dependency as `closure-lib.caisson.dependencies.<name>`.
- `name` is the name of the project. The library overlays of the
  project contribute under `lib.<name>`, and the configuration of the
  caisson top is the configuration registered under this name.
- `systems` are the systems that configurations evaluated per system
  are evaluated for, such as the `perSystem` outputs of flake-parts
  and NixOS configurations.
- `projects` lists other caisson projects whose registries join the
  registries of this project. Listing caisson adds its integrations to the library, under
  `lib.caisson.<integration>`, and its modules to the module registry,
  under `caisson/<name>`.
- `defaultEcosystemSrc` selects the source of an ecosystem from the
  dependencies, by the key the integration reads. Here the library of
  nixpkgs, the key `nixpkgs-lib`, comes from the `nixpkgs` input.
  Flake-parts and the package sets read the keys `flake-parts` and
  `nixpkgs`, and these resolve to the inputs of the same name. See
  [Ecosystem sources](concepts/ecosystem-sources.md).
- `modules`, `configs`, `libOverlays` and `pkgOverlays` read the
  directories. `caisson.lib.caisson.defaultDirs ./.` gives all of them,
  each reading the directory of its name under the root, and the call
  inherits them. `defaultDirs` takes no library, so it is called from
  the `lib` output of caisson, as `mkLib` is. The functions it gives
  receive the library being built, because the readers are part of
  that library.
- The call declares no package configs, so `mkLib` declares the
  package config `default`: a package set of the `nixpkgs` source for
  each of the `systems`, with the package overlays named `default`
  applied. A configuration runs on the set of `default` unless it
  selects another. A project declares its package configs with
  `pkgSets` ([Package sets and projects](guides/package-sets-and-projects.md)).

`lib.caisson.flake-parts.mkTopConfiguration { }` evaluates the
flake-parts configuration registered under the name of the project
and returns the outputs of the flake.

## The configuration of the caisson top

`configs/flake-parts/my-project/default.nix`:

```nix
{{#include ../examples/getting-started/configs/flake-parts/my-project/default.nix}}
```

A registered file takes two argument sets. The first is the closure:
`closure-lib`, the library of the project that registered the file,
and `mkModule`, the registration function of its class. The second is
the argument set of the module system that evaluates it. A file that
uses nothing of the closure writes `{ ... }:` for it.
[Closed-over dependencies](concepts/closed-over-dependencies.md)
explains the closure.

The `lib` module argument is the composed library, so `lib.my-project`
holds what the library overlays of the project contribute.

## A library overlay

`lib-overlays/default/default.nix`:

```nix
{{#include ../examples/getting-started/lib-overlays/default/default.nix}}
```

A library overlay adds functions under the name of the project and
keeps what earlier overlays put there, through `prev`. The
registered library overlays apply to the library of the project
unless `libOverlayImports` on `mkLib` selects others.
[Library overlays](concepts/library-overlays.md) explains how overlays
compose.

## A package overlay

`pkg-overlays/default/default.nix`:

```nix
{{#include ../examples/getting-started/pkg-overlays/default/default.nix}}
```

A package overlay is a nixpkgs overlay in the shape of a registry
entry. The package overlays named `default` apply to the sets of a
package config that selects no other overlays, so
`pkgs.my-project.greet` is in the `pkgs` that `perSystem` receives. The overlay reads the library of the
project through `closure-lib`.

## A module

`modules/flake/default/default.nix`:

```nix
{{#include ../examples/getting-started/modules/flake/default/default.nix}}
```

A configuration that passes no `moduleImports` imports the modules of
its class named `default`: here the module above and
`caisson/default`, the default flake-parts module of caisson.
[Module classes](concepts/module-classes.md) covers registration and
selection.

## Building and reading the project

```sh
nix build
nix flake check
nix develop
```

`nix build` builds `packages.x86_64-linux.default`, the `greet`
script. `nix flake check` builds the check `greeting`.

[topside](https://github.com/nix-caisson/topside) prints what the
project composed. It reads the manifest the caisson top publishes:

```console
$ nix run github:nix-caisson/topside -- tree
git+file:///home/me/my-project  (flake-parts)   my-project

package configs
  default   x86_64-linux
$ nix run github:nix-caisson/topside -- selections
git+file:///home/me/my-project  (flake-parts)
  moduleImports   default   modules.flake."caisson/default" modules.flake.default
  default selection here
    modules.flake."caisson/default"   the registry entry named default
    modules.flake.default             the registry entry named default
```

## Without flakes

A project pinned with another tool calls the same `mkLib`. The pins
come from another reader, and the caisson top is a `default.nix` that
Nix evaluates with `--file`. This example pins its dependencies with
[npins](https://github.com/andir/npins) and is
[`examples/without-flakes`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/without-flakes)
of the repository of this site, which CI evaluates with the other
examples.

The pins:

```sh
npins init --bare
npins add github NixOS nixpkgs -b nixos-unstable
npins add github nix-caisson caisson -b main
npins add github NixOS flake-compat -b master
```

`default.nix`:

```nix
{{#include ../examples/without-flakes/default.nix}}
```

- `import ./npins` is the file npins writes, which fetches the pins.
- caisson publishes its library as the `lib` output of its flake.
  [flake-compat](https://github.com/NixOS/flake-compat) evaluates that
  flake from caisson's `flake.lock` with no flake support in Nix.
- `pins.npins ./npins` reads `npins/sources.json` into
  `dependencies`, with the revisions of the pins.
- npins records no revision for the repository that holds the pins,
  so `pins.gitRoot ./.` reads `root` from the git working tree. That
  read needs an impure evaluation, which `--file` evaluations are by
  default.
- `structural` is the integration whose configurations hold other
  configurations and publish them. Its `mkTopConfiguration` returns
  the published outputs, such as `nixosConfigurations`, with the
  manifest under `caisson.manifest`.

The structural configuration of the caisson top,
`configs/structural/my-project/default.nix`, declares a NixOS
configuration:

```nix
{{#include ../examples/without-flakes/configs/structural/my-project/default.nix}}
```

`configs/nixos/laptop/default.nix` is an ordinary NixOS configuration
under the two argument sets:

```nix
{{#include ../examples/without-flakes/configs/nixos/laptop/default.nix}}
```

The tools read the caisson top with their file flags:

```sh
nixos-rebuild build --file . --attr nixosConfigurations.laptop
nix-build -A nixosConfigurations.laptop.config.system.build.toplevel
nix run github:nix-caisson/topside -- --file ./default.nix tree
npins update
```

```console
$ topside --file ./default.nix tree
--file ./default.nix  (structural)   my-project

package configs
  default   x86_64-linux

configurations
  nixos   laptop   x86_64-linux   nixosConfigurations.laptop
```

A project with a `flake.nix` and a `flake.lock` can keep a
`default.nix` beside them that reads the lock with
`pins.flake-compat ./.` in place of `pins.npins ./npins`. The flake and
the `default.nix` then build from the same pinned trees.

## Where next

- [NixOS, home-manager and colmena](guides/nixos-home-manager-colmena.md)
  nests a home-manager configuration inside a NixOS configuration, and
  that NixOS configuration inside a colmena configuration.
- [Modules and default selections](guides/modules.md) registers modules
  and selects them.
- [Package sets and other projects](guides/package-sets-and-projects.md)
  declares package configs and consumes another caisson project.
- [Hardware and disks](guides/hardware-and-disks.md) declares a computer,
  its disk layout and its NixOS configuration.
- [Checks, upgrades and topside](guides/checks-and-topside.md) inspects
  a project, builds its checks and moves its pins.
- [Choosing an integration](guides/integrations.md) lists the
  integrations.
- [Repository layout](layout.md) lists the conventions of the
  directories.
- [Module classes](concepts/module-classes.md) and
  [Library overlays](concepts/library-overlays.md) explain the
  registries.
