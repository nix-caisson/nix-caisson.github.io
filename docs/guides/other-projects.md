# Using another caisson project

One caisson project can use the library functions, packages, and
modules that another caisson project registers. The project that
uses them lists the other project in the `projects` argument to
`mkLib`. What the other project exports joins the registries of the
project that lists it. The registry `lib.caisson.modules.nixos`, for
example, holds the NixOS modules in the project's `modules/nixos/`
directory and the NixOS modules that the projects it lists export.
The [Overview](../overview.md#terms) defines registries.
[Getting started](../getting-started.md#the-files) introduces the
directories.

This guide builds two projects. `acme` provides a library function,
a package, and a NixOS module. A homelab flake uses all three. The
homelab's package sets apply acme's package overlay. The laptop's
NixOS configuration gets a message of the day from the module that
acme registers:

```console
$ nix eval .#nixosConfigurations.laptop.config.users.motd
"Welcome to laptop, managed by acme."
```

The example is
[`examples/projects`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/projects),
and CI evaluates it against caisson's main branch. Its `provider/`
directory is the `acme` project, and its root directory is the
`homelab` project, which uses `acme`. The examples are flakes.
[Without flakes](../getting-started.md#without-flakes) shows `mkLib`
pinned with npins, and a project pinned that way lists `acme` in
`projects` in the same way.

## The provider: acme

`provider/flake.nix` is a caisson project like the project in
[Getting started](../getting-started.md):

```nix
{{#include ../../examples/projects/provider/flake.nix}}
```

acme registers a library overlay, a package, and a NixOS module. A
library overlay adds functions to `lib`, as
[Library overlays](../concepts/library-overlays.md) describes. A
package in `packages/` is placed under `pkgs.acme`, and caisson
registers the overlay that places it as acme's package overlay
`default`.

The library overlay, `provider/lib-overlays/default/default.nix`, adds
the `lib.acme.motd` function to the library:

```nix
{{#include ../../examples/projects/provider/lib-overlays/default/default.nix}}
```

The package, `provider/packages/status/package.nix`, is
`pkgs.acme.status`:

```nix
{{#include ../../examples/projects/provider/packages/status/package.nix}}
```

The NixOS module, `provider/modules/nixos/motd/default.nix`, uses
the library function and the package. It takes the function from
`closure-lib`, acme's library. `closure-lib` is in the closure, the
first argument set that caisson passes to each registered file,
before the arguments the module system gives.
[Closed-over dependencies](../concepts/closed-over-dependencies.md)
describes the closure. The module takes the package from `pkgs`, the
package set that comes from the configuration importing the module:

```nix
{{#include ../../examples/projects/provider/modules/nixos/motd/default.nix}}
```

## acme's exports

By default, a project exports the library overlays, package overlays,
and modules it registers. The exports are recorded in the manifest
that the top configuration publishes. The top configuration is the
outermost configuration. The manifest is the data caisson records
about each configuration. The [Overview](../overview.md#terms) defines
both. acme's top configuration is
`provider/configs/flake-parts/acme/default.nix`. In a project that
uses acme, `mkLib` takes the exports from that manifest.
caisson's flake-parts support also publishes the exports as flake
outputs:

- `modules.<class>.<name>` has the exported modules, here
  `modules.nixos.motd`. A NixOS configuration built without caisson
  imports it and applies `overlays.default` to its package set. That
  overlay gives it `pkgs.acme.status`.
- `overlays.<name>` has the exported package overlays as plain
  nixpkgs overlays, here `overlays.default`, for a flake that does not
  use caisson.
- The library overlays have no flake output. To use them, a project
  lists acme in `projects`.

For each registry, a selector option chooses what the project exports.
By default, the selector returns the entries the project registers,
without the entries it took from projects it uses. acme's top configuration
writes out the selector for NixOS modules, which returns the same
module as the default:

```nix
{{#include ../../examples/projects/provider/configs/flake-parts/acme/default.nix}}
```

`caisson.libOverlays.exported` selects the exported library overlays,
and `caisson.pkgOverlays.exported` selects the exported package
overlays.

An entry from another project is exported only when the selector names
it, so a project that uses acme does not publish `acme/motd` again. The
selectors on the top configuration decide what the project exports. A
configuration nested in the top configuration, such as a NixOS configuration
that keeps the modules under test, exports none of the registry entries.
The [Options](../reference/options.md) reference describes the
selectors. It also describes `caisson.exported.<integration>`, which
selects the nested configurations that a configuration passes up to
its parent, for the top configuration to publish.

## The homelab

The homelab's `flake.nix` uses acme:

```nix
{{#include ../../examples/projects/flake.nix}}
```

`projects = dependencies: { inherit (dependencies) caisson acme; }`
adds acme's entries to the homelab's registries, each named
`acme/<name>`. A call that leaves `projects` out lists caisson alone,
as acme's call does. A `projects` that the call gives replaces that
default, so the homelab lists caisson beside acme.

- The `acme/default` library overlay applies to the homelab's
  library, so `lib.acme.motd` is available.
- The `acme/default` package overlay joins the package overlay
  registry.
- The `acme/motd` module joins the NixOS module registry.

`libOverlayImports` on `mkLib` selects which library overlays apply.
Each configuration selects its modules from the registry.

A package config describes how caisson imports nixpkgs for each
system, with the overlays it applies. `lib.caisson.conventions`
declares the homelab's package config `default`. By default, that package config applies the
`acme/default` package overlay.
[Package configs](package-configs.md) shows how a package config
selects its overlays.

[topside](../reference/topside.md) is the command-line tool for a
caisson project. `topside dependency list` lists the pins, acme among
them:

```console
$ topside dependency list
{{#include ../../tests/examples/topside/projects-dependency-list.txt}}
```

acme is a `path:` input, so it has no revision.

## The laptop

The homelab's top configuration, `configs/flake-parts/homelab/default.nix`,
adds the module `acme/motd` to the laptop's NixOS configuration:

```nix
{{#include ../../examples/projects/configs/flake-parts/homelab/default.nix}}
```

`topside selection show` shows where each module in the laptop's
NixOS configuration came from:

```console
$ topside selection show nixosConfigurations.laptop
{{#include ../../tests/examples/topside/projects-selection-show-laptop.txt}}
```

`caisson/default` is caisson's default NixOS module, and the
homelab registers no NixOS module named `default`. So the laptop
imports `caisson/default` alone when it lists no modules. The
`extraModuleImports` on line number 5 of the top configuration appends
`acme/motd` to those modules.

The laptop's NixOS configuration, `configs/nixos/laptop/default.nix`,
declares the boot loader and the root file system:

```nix
{{#include ../../examples/projects/configs/nixos/laptop/default.nix}}
```

The laptop's NixOS configuration gets `users.motd` from acme's module
and library function, and the `acme-status` command from acme's
package `status`:

```console
$ nix eval .#nixosConfigurations.laptop.config.users.motd
"Welcome to laptop, managed by acme."
```
