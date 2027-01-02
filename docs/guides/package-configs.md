# Package configs

A flake usually calls `import nixpkgs { overlays = …; config = …; }`
for each system, and passes the result to each NixOS configuration
and each `perSystem` module. In a caisson project, a package config
declares that call once. A package config describes how caisson
imports nixpkgs. It names the overlays that caisson applies and the
`config` that caisson passes. For each system, caisson builds a
package set from the package config. Each configuration in the
project, such as a NixOS configuration, runs on one of those package
sets. A configuration is a file under `configs/` that caisson
evaluates with one tool, as
[Configurations and modules](../concepts/configurations-and-modules.md)
describes. A package config is expected to be a configuration of the
`nixpkgs` integration, the part of caisson that evaluates package
configs. `mkLib` registers a package config without checking its
integration.

This guide builds a homelab flake that declares the package config
its package sets come from. The homelab has a package in `packages/`,
as [Getting started](../getting-started.md#a-package) shows, and a
package overlay, a file under `pkg-overlays/<name>/` that holds a
nixpkgs overlay. The package config applies the overlay and sets a
nixpkgs option. The flake publishes the package:

```console
$ nix eval .#packages.x86_64-linux.status.name
"homelab-status"
```

The example is
[`examples/package-configs`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/package-configs),
and CI evaluates it against caisson's main branch.

## The default package config

The `pkgSets` argument to `mkLib` declares a project's package
configs. A project can leave `pkgSets` out of its `mkLib` call. If
the call declares `systems` and a `nixpkgs` source resolves, the
project still gets a package config named `default`.
`lib.caisson.conventions` declares it where `configs/nixpkgs`
registers nothing, and `lib.caisson.mkLib` declares it for a call
with no `conventions`. Either behaves as if the call declared this:

```nix
pkgSets = lib: { default = lib.caisson.nixpkgs.mkConfiguration { }; };
```

A call that gives `pkgSets` gets the package configs it declares and
no others, so `pkgSets = lib: { };` declares none.

## Declaring package configs

The homelab's `flake.nix` calls `mkLib`:

```nix
{{#include ../../examples/package-configs/flake.nix}}
```

The homelab gives `mkLib` a root, so by default `mkLib` takes
`lib.caisson.conventions` as `conventions`. `conventions` gives the
`mkLib` arguments that the directory layout decides, as
[Getting started](../getting-started.md#flakenix) describes.
The `pkgSets` that `lib.caisson.conventions` gives calls
`lib.caisson.nixpkgs.mkConfigurations { }`. `mkConfigurations`
declares a package config for each configuration registered in
`configs/nixpkgs`. For a project that registers nothing in
`configs/nixpkgs`, `lib.caisson.conventions` declares the `default`
package config above.

`configs/nixpkgs/default/default.nix` is a module whose options are
the options that `import nixpkgs { config = …; }` takes. caisson's
options are under `caisson.nixpkgs`:

```nix
{{#include ../../examples/package-configs/configs/nixpkgs/default/default.nix}}
```

- `caisson.nixpkgs.overlays` selects the package overlays that the
  package sets apply. It defaults to the overlays named `default`
  and, for each project listed in `projects` on `mkLib`, the overlay
  named `<project>/default`. A definition replaces that default. Here
  the default selects the homelab overlay `default`, which caisson
  makes from the homelab's `packages/`. It adds
  `pkgs.homelab.status`, from `packages/status/package.nix`:

```nix
{{#include ../../examples/package-configs/packages/status/package.nix}}
```

- `caisson.nixpkgs.extraOverlays` applies overlays in addition to that
  selection. Here it adds `tools`, a homelab package overlay with a
  name other than `default`. It adds `pkgs.homelab.tools` to the sets
  of the package configs that select it:

```nix
{{#include ../../examples/package-configs/pkg-overlays/tools/default.nix}}
```

- `caisson.nixpkgs.systems` defaults to the `systems` argument to
  `mkLib`.

nixpkgs keeps a name that its `config` does not declare as a
free-form value. caisson refuses a name under `caisson` that it does not
declare. A misspelled `caisson.nixpkgs.extraOverlay` is an error that
suggests `caisson.nixpkgs.extraOverlays`.

## The packages

The flake's `packages` output holds each package in `packages/`,
taken from the package set of the package config named `default`, so
`packages.x86_64-linux.status` is `pkgs.homelab.status`. The homelab's
top configuration, `configs/flake-parts/homelab/default.nix`, lists no
package. The top configuration is the outermost configuration, as the
[Overview](../overview.md#terms) defines. Its `perSystem` module
receives `pkgs`, the package set from the package config named
`default` for each system, which holds `pkgs.homelab.tools` as well.
The `tools` overlay is not in `packages/`, so the `packages` output
does not hold it.

## Selecting another package set

By default, a configuration runs on the package set from the package
config named `default`. To run on another package set, a
configuration passes `defaultPkgs` to its `mkConfiguration`. A
configuration sets the default for the configurations nested in it
with `caisson.forChildren.defaultPkgs`:

```nix
caisson.forChildren.defaultPkgs = pkgSets: pkgSets.stable;
```

## Other nixpkgs revisions

To declare a package config on another nixpkgs revision, add it to
`pkgSets` beside the package configs that `mkConfigurations` declares:

```nix
pkgSets =
  lib:
  lib.caisson.nixpkgs.mkConfigurations { }
  // {
    stable = lib.caisson.nixpkgs.mkConfiguration {
      ecosystemSrc = dependencies: dependencies.nixpkgs-stable;
      configModule = { };
    };
  };
```

`ecosystemSrc` is a function of the dependencies passed to `mkLib`
that returns the nixpkgs source tree the package config imports, here
the `nixpkgs-stable` dependency.
[Ecosystem sources](../concepts/ecosystem-sources.md) describes how
caisson picks a source when `ecosystemSrc` is left out.
`configModule = { };` declares the package config with no config
module. Without it, `mkConfiguration` takes the configuration
registered as `configs/nixpkgs/stable`. If none is registered, the
package config is refused when its modules are evaluated.
The [Library](../reference/lib.md) reference describes the functions
in caisson's nixpkgs support.

## Listing the package configs

[topside](../reference/topside.md) is the command-line tool for a
caisson project. `topside pkgset list` prints the package configs and
the overlays each one applies:

```console
$ topside pkgset list
{{#include ../../tests/examples/topside/package-configs-pkgset-list.txt}}
```
