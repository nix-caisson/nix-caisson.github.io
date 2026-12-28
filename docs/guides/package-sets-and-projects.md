# Using another caisson project and declaring package configs

In this example, a homelab flake uses a library function, a
package, and a NixOS module from another caisson project called
`acme`. The homelab's package set applies acme's package overlay and
a homelab overlay, and the laptop's NixOS configuration gets a
message of the day from acme's module:

```console
$ nix eval .#nixosConfigurations.laptop.config.users.motd
"Welcome to laptop, managed by acme."
```

The example is
[`examples/projects`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/projects),
and CI evaluates it against caisson's main branch. Its `provider/`
directory is the `acme` project, and its root directory is the
`homelab` project, which uses `acme`. The examples are flakes, but
caisson works without flakes too:
[Without flakes](../getting-started.md#without-flakes) shows `mkLib`
pinned with npins, and a project pinned that way lists `acme` in
`projects` in the same way.

## The provider: acme

`provider/flake.nix` is a caisson project like the project in
[Getting started](../getting-started.md):

```nix
{{#include ../../examples/projects/provider/flake.nix}}
```

acme registers a library overlay, a package overlay, and a NixOS
module.

The library overlay, `provider/lib-overlays/default/default.nix`, adds
the `lib.acme.motd` function to the library:

```nix
{{#include ../../examples/projects/provider/lib-overlays/default/default.nix}}
```

The package overlay, `provider/pkg-overlays/default/default.nix`, adds
the `pkgs.acme.status` package:

```nix
{{#include ../../examples/projects/provider/pkg-overlays/default/default.nix}}
```

The NixOS module, `provider/modules/nixos/motd/default.nix`, uses
the library function and the package. It reads the function from
`closure-lib`, acme's library, which the module receives before the
arguments the module system gives. It reads the package from `pkgs`,
the package set that comes from the configuration importing the
module:

```nix
{{#include ../../examples/projects/provider/modules/nixos/motd/default.nix}}
```

## What acme exports

By default, a project exports the library overlays, package overlays,
and modules it registers. The exports are recorded in the manifest
that the caisson top publishes. The manifest is the data caisson
keeps about a configuration, and the caisson top is the outermost
configuration, here `provider/configs/flake-parts/acme/default.nix`.
In a project
that uses acme, `mkLib` reads the exports from that manifest.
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
The default selection is the entries the project registers, without
the entries it took from projects it uses. acme's caisson top writes
out the selector for NixOS modules, which returns the same module as
the default:

```nix
{{#include ../../examples/projects/provider/configs/flake-parts/acme/default.nix}}
```

`caisson.libOverlays.exported` selects the exported library overlays,
and `caisson.pkgOverlays.exported` selects the exported package
overlays.

An entry from another project is exported only when the selector names
it, so a project that uses acme does not publish `acme/motd` again. The
selectors on the caisson top decide what the project exports. A
configuration nested in the caisson top, such as a NixOS configuration
that keeps the modules under test, exports none of the registry entries.
The [Options](../reference/options.md) reference describes the selectors.
It also describes `caisson.<integration>.exported`, which selects the
child configurations that a configuration exports to its parent, for
the caisson top to publish.

## Using acme from the homelab

The homelab's `flake.nix`:

```nix
{{#include ../../examples/projects/flake.nix}}
```

`projects = dependencies: { inherit (dependencies) caisson acme; }`
adds acme's entries to the homelab's registries, each named
`acme/<name>`:

- the `acme/default` library overlay applies to the homelab's
  library, so `lib.acme.motd` is available;
- the `acme/default` package overlay joins the package overlay
  registry;
- the `acme/motd` module joins the NixOS module registry.

`libOverlayImports` on `mkLib` selects which library overlays apply.
Each configuration selects its modules from the registry.

`topside dependencies` lists the pins, acme among them:

```console
$ topside dependencies
pins from flake   (refs in flake.nix, revisions in flake.lock)
root   homelab   ...   no revision
  acme          native   path:./provider                       rev null                                       narHash null
  caisson       native   github:nix-caisson/caisson            rev 4d2e343f3fd4a117349fe1a9242ee9243cf7587a   narHash sha256-…
  flake-parts   native   github:hercules-ci/flake-parts        rev 31729ca8cbdb4fa927b34e5f4353e6a83f39e993   narHash sha256-…
  nixpkgs       native   github:NixOS/nixpkgs/nixos-unstable   rev 20b1ddd1aa5ace70c9468305030aa4f9ef79671b   narHash sha256-…
  nixpkgs-lib   native   github:NixOS/nixpkgs/nixos-unstable   rev 20b1ddd1aa5ace70c9468305030aa4f9ef79671b   narHash sha256-…   (follows [ "nixpkgs" ])
```

acme is a `path:` input, so it has no revision.

## A package config

A package config describes how caisson imports nixpkgs: the overlays
it applies and the `config` it passes. caisson builds a package set
from the package config for each system.

A project that leaves `pkgSets` out of its `mkLib` call still gets a
package config named `default`, provided the call declares `systems`
and a `nixpkgs` source resolves. `mkLib` then behaves as if the call
declared this:

```nix
pkgSets = lib: { default = lib.caisson.nixpkgs.mkConfiguration { }; };
```

The homelab declares its package configs. The homelab's `flake.nix`
passes `lib.caisson.conventions` to `mkLib`, and `pkgSets` comes from
it as `lib: lib.caisson.nixpkgs.mkConfigurations { }`. That function
declares a package config for each file in `configs/nixpkgs`.

`configs/nixpkgs/default/default.nix` is a module whose options are
the options that `import nixpkgs { config = …; }` takes. caisson's
options are under `caisson.nixpkgs`:

```nix
{{#include ../../examples/projects/configs/nixpkgs/default/default.nix}}
```

- `caisson.nixpkgs.overlays` selects the package overlays that the
  package sets apply. It defaults to the overlays named `default` and
  `<project>/default`, here `acme/default`. A definition replaces that
  default.
- `caisson.nixpkgs.extraOverlays` applies overlays in addition to that
  selection. Here it adds `tools`, a homelab package overlay with a
  name other than `default`:

```nix
{{#include ../../examples/projects/pkg-overlays/tools/default.nix}}
```

- `caisson.nixpkgs.systems` defaults to the `systems` argument to
  `mkLib`.

nixpkgs keeps a name its `config` does not declare as a free-form
value. caisson refuses a name under `caisson` that it does not
declare. A misspelled `caisson.nixpkgs.extraOverlay` is an error that
suggests `caisson.nixpkgs.extraOverlays`.

By default, a configuration runs on the package set from the package
config named `default`. To run on another package set, a
configuration passes `defaultPkgs` to its `mkConfiguration`. A parent
configuration sets the default for its child configurations with
`caisson.forChildren.defaultPkgs`:

```nix
caisson.forChildren.defaultPkgs = pkgSets: pkgSets.stable;
```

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
registered as `configs/nixpkgs/stable`. When none is registered, the
package config is refused when its modules are evaluated.
The [Library](../reference/lib.md) reference describes the functions
in caisson's nixpkgs support.

`topside pkgsets` prints the package configs and the overlays each
one applies:

```console
$ topside pkgsets
...  (flake-parts)
  pkgSets.default   systems x86_64-linux   overlays acme/default tools
  runs on no single set: evaluated once for every system
```

## The laptop

The homelab's caisson top, `configs/flake-parts/homelab/default.nix`,
adds the module `acme/motd` to the laptop's NixOS configuration and
publishes the package `tools`:

```nix
{{#include ../../examples/projects/configs/flake-parts/homelab/default.nix}}
```

`topside selections` shows where each module in the laptop's NixOS
configuration came from:

```console
$ topside selections nixosConfigurations.laptop
children.system.x86_64-linux.children.nixos.laptop  (nixos)
  moduleImports   appended   modules.nixos."caisson/default" modules.nixos."acme/motd"   configs/flake-parts/homelab/default.nix:5
  default selection here
    modules.nixos."caisson/default"   the registry entry named default
  ...
```

`caisson/default` is caisson's default NixOS module, and the
homelab registers no NixOS module named `default`. `extraModuleImports`
at line number 5 of the caisson top appends `acme/motd` to the
modules the laptop imports by default. Here the laptop imports
`caisson/default` alone by default.

The laptop's NixOS configuration, `configs/nixos/laptop/default.nix`,
installs `pkgs.homelab.tools` from the `tools` overlay:

```nix
{{#include ../../examples/projects/configs/nixos/laptop/default.nix}}
```

The laptop's NixOS configuration gets `users.motd` from acme's module
and library function, and the `acme-status` command from acme's
package overlay:

```console
$ nix eval .#nixosConfigurations.laptop.config.users.motd
"Welcome to laptop, managed by acme."
```
