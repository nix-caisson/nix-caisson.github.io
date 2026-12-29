# Package configs

In this example, a homelab flake declares the package config that its
package sets are built from. The package config applies two homelab
package overlays and sets a nixpkgs option. The homelab publishes a
package from each overlay:

```console
$ nix eval .#packages.x86_64-linux.tools.name
"homelab-tools"
```

The example is
[`examples/package-configs`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/package-configs),
and CI evaluates it against caisson's main branch.

## What a package config is

A package config describes how caisson imports nixpkgs. It names the
overlays that caisson applies and the `config` that caisson passes.
For each system, caisson builds a package set from the package config.

A project can leave `pkgSets` out of its `mkLib` call. If the call
declares `systems` and a `nixpkgs` source resolves, the project still
gets a package config named `default`. `mkLib` then behaves as if the
call declared this:

```nix
pkgSets = lib: { default = lib.caisson.nixpkgs.mkConfiguration { }; };
```

`mkLib` also declares that package config when `pkgSets` declares no
package config. The `pkgSets` that `conventions` gives declares none
for a project that registers nothing in `configs/nixpkgs`.

## Declaring package configs

The homelab's `flake.nix` calls `mkLib`:

```nix
{{#include ../../examples/package-configs/flake.nix}}
```

The homelab gives `mkLib` a root, so by default `mkLib` takes
`lib.caisson.conventions` as `conventions`. `lib.caisson.conventions`
gives `pkgSets` as `lib: lib.caisson.nixpkgs.mkConfigurations { }`.
`mkConfigurations` declares a package config for each configuration
registered in `configs/nixpkgs`.

`configs/nixpkgs/default/default.nix` is a module whose options are
the options that `import nixpkgs { config = …; }` takes. caisson's
options are under `caisson.nixpkgs`:

```nix
{{#include ../../examples/package-configs/configs/nixpkgs/default/default.nix}}
```

- `caisson.nixpkgs.overlays` selects the package overlays that the
  package sets apply. It defaults to the overlays named `default` and
  `<project>/default`. A definition replaces that default. Here the
  default selects the homelab overlay `default`, which adds
  `pkgs.homelab.status`:

```nix
{{#include ../../examples/package-configs/pkg-overlays/default/default.nix}}
```

- `caisson.nixpkgs.extraOverlays` applies overlays in addition to that
  selection. Here it adds `tools`, a homelab package overlay with a
  name other than `default`:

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

The homelab's caisson top, `configs/flake-parts/homelab/default.nix`,
publishes a package from each overlay. Its `perSystem` module receives
`pkgs`. For each system, `pkgs` is the package set from the package
config named `default`:

```nix
{{#include ../../examples/package-configs/configs/flake-parts/homelab/default.nix}}
```

## Selecting another package set

By default, a configuration runs on the package set from the package
config named `default`. To run on another package set, a
configuration passes `defaultPkgs` to its `mkConfiguration`. A parent
configuration sets the default for its child configurations with
`caisson.forChildren.defaultPkgs`:

```nix
caisson.forChildren.defaultPkgs = pkgSets: pkgSets.stable;
```

## A package config on another nixpkgs revision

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

`configModule = { };` declares the package config with no config
module. Without it, `mkConfiguration` takes the configuration
registered as `configs/nixpkgs/stable`. If none is registered, the
package config is refused when its modules are evaluated.
The [Library](../reference/lib.md) reference describes the functions
in caisson's nixpkgs support.

## Listing the package configs

`topside pkgsets` prints the package configs and the overlays each
one applies:

```console
$ topside pkgsets
...  (flake-parts)
  pkgSets.default   systems x86_64-linux   overlays default tools
  runs on no single set: evaluated once for every system
```
