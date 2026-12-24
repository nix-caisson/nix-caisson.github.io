# Package sets and other projects

This guide declares a package config, applies package overlays to its
sets, and consumes the library, packages and modules of another caisson
project.

The example is
[`examples/projects`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/projects)
of the repository of this site, which CI evaluates against the main
branch of caisson. It holds two flakes: `provider/`, a project named
`acme`, and the project `homelab` that consumes it. caisson does not
require flakes: [Without flakes](../getting-started.md#without-flakes)
sets up `mkLib` with npins, and a project pinned that way lists the
other project in `projects` as well.

## The project that is consumed

`provider/flake.nix` is a caisson project like the one of
[Getting started](../getting-started.md):

```nix
{{#include ../../examples/projects/provider/flake.nix}}
```

It registers a library overlay, a package overlay and a NixOS module.

`provider/lib-overlays/default/default.nix`:

```nix
{{#include ../../examples/projects/provider/lib-overlays/default/default.nix}}
```

`provider/pkg-overlays/default/default.nix`:

```nix
{{#include ../../examples/projects/provider/pkg-overlays/default/default.nix}}
```

`provider/modules/nixos/motd/default.nix`:

```nix
{{#include ../../examples/projects/provider/modules/nixos/motd/default.nix}}
```

## What a project exports

A project exports the entries it registers: its library overlays,
package overlays and modules. The exports are in the manifest of the
caisson top, which `mkLib` reads for each entry of `projects`. The
flake-parts integration also publishes them as flake outputs:

- `modules.<class>.<name>` holds the exported modules, here
  `modules.nixos.motd`.
- `overlays.<name>` holds the exported package overlays as plain
  nixpkgs overlays, here `overlays.default`, for a flake that does not
  use caisson.
- The library overlays have no output. A project that consumes them
  lists the project in `projects`.

A selector chooses what a registry exports. It defaults to the entries
registered by the project, without the entries it consumed. The
configuration of the caisson top of `acme`,
`provider/configs/flake-parts/acme/default.nix`, writes the selector of
the class `nixos` out:

```nix
{{#include ../../examples/projects/provider/configs/flake-parts/acme/default.nix}}
```

`caisson.libOverlays.exported` and `caisson.pkgOverlays.exported` select
the library overlays and package overlays.

An entry that came from another project is exported only when the
selector names it, so a project that consumes `acme` does not
republish `acme/motd`. The [Options](../reference/options.md)
reference describes the selectors and `caisson.<integration>.exported`,
which selects the configurations a configuration passes up to the
caisson top.

## Consuming the project

`flake.nix` of `homelab`:

```nix
{{#include ../../examples/projects/flake.nix}}
```

`projects = { inherit caisson acme; }` adds the entries of `acme` to
the registries of `homelab`, each under `acme/<name>`:

- the library overlays of `acme` apply to the library of `homelab`, so
  `lib.acme.motd` is there;
- the package overlay `acme/default` joins the package overlay
  registry;
- the module `acme/motd` joins the registry of the class `nixos`.

`libOverlayImports` on `mkLib` selects which library overlays apply,
and each configuration selects its modules from the registry.

## A package config

A `mkLib` call without `pkgSets` that declares `systems` and resolves
a `nixpkgs` source has the package config `default`, as if it declared
`pkgSets = lib: { default = lib.caisson.nixpkgs.mkConfiguration { }; };`.

`pkgSets = lib: lib.caisson.nixpkgs.mkConfigurations { };` declares a
package config for each configuration registered in `configs/nixpkgs`.
`configs/nixpkgs/default/default.nix` is a module of the options that
`import nixpkgs { config = …; }` takes, with the options of caisson
under `caisson.nixpkgs`:

```nix
{{#include ../../examples/projects/configs/nixpkgs/default/default.nix}}
```

- `caisson.nixpkgs.overlays` selects the package overlays the sets
  apply. It defaults to the entries named `default` and
  `<project>/default`, here `acme/default`, and a definition replaces
  that default.
- `caisson.nixpkgs.extraOverlays` applies entries in addition to that
  selection. Here it adds `tools`, a package overlay of `homelab` that
  is not named `default`:

```nix
{{#include ../../examples/projects/pkg-overlays/tools/default.nix}}
```

- `caisson.nixpkgs.systems` defaults to the `systems` of `mkLib`.

A configuration runs on the package set of the config named `default`.
A configuration selects another set with `defaultPkgs` on its
`mkConfiguration`, and a configuration sets the default of the
configurations declared inside it with `caisson.forChildren.defaultPkgs`:

```nix
caisson.forChildren.defaultPkgs = pkgSets: pkgSets.stable;
```

A package config on another revision of nixpkgs is declared in
`pkgSets` with
`lib.caisson.nixpkgs.mkConfiguration { ecosystemSrc = dependencies: dependencies.nixpkgs-stable; }`.
The [Library](../reference/lib.md) reference describes the nixpkgs
integration.

topside prints the package configs and the overlays of each:

```console
$ topside pkgsets
...  (flake-parts)
  pkgSets.default   systems x86_64-linux   overlays acme/default tools
  runs on no single set: evaluated once for every system
```

## Using what was consumed

The configuration of the caisson top selects the module `acme/motd`
for the NixOS configuration and publishes the package `tools`:

```nix
{{#include ../../examples/projects/configs/flake-parts/homelab/default.nix}}
```

`configs/nixos/laptop/default.nix` uses a package of the overlay
`tools`:

```nix
{{#include ../../examples/projects/configs/nixos/laptop/default.nix}}
```

The NixOS configuration gets `users.motd` from the module and the
library of `acme`, and `acme-status` from its package overlay:

```console
$ nix eval .#nixosConfigurations.laptop.config.users.motd
"Welcome to laptop, managed by acme."
```
