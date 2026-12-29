# Using another caisson project

One caisson project can use the library functions, packages, and
modules that another caisson project registers. The project that
uses them lists the other project in the `projects` argument to
`mkLib`, and the files that the other project exports join the
registries of the project that lists it.

This guide builds two projects. `acme` provides a library function,
a package, and a NixOS module. A homelab flake uses all three. The
package sets of the homelab apply the package overlay from acme. The
laptop's NixOS configuration gets a message of the day from the
module that acme registers:

```console
$ nix eval .#nixosConfigurations.laptop.config.users.motd
"Welcome to laptop, managed by acme."
```

The guide uses these caisson terms:

- A registry is an attribute set of the files a project registers
  from one directory, keyed by name. caisson keeps one for library
  overlays, one for package overlays, and one for the modules of
  each module class.
  [Getting started](../getting-started.md#the-files) introduces the
  directories.
- A library overlay adds functions to `lib`, and a package overlay
  adds packages to `pkgs`.
  [Library overlays](../concepts/library-overlays.md) describes how
  library overlays combine.
- The closure is the first argument set that caisson passes to each
  registered file. Its `closure-lib` is the library of the project
  that registered the file.
  [Closed-over dependencies](../concepts/closed-over-dependencies.md)
  describes the closure.
- The caisson top is the outermost configuration, which caisson
  evaluates into the flake's outputs. The manifest is the data
  caisson records about each configuration, and the caisson top
  publishes it.
  [Getting started](../getting-started.md#the-caisson-top-configsflake-partsmy-project)
  introduces both.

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
that the caisson top publishes. acme's caisson top is
`provider/configs/flake-parts/acme/default.nix`. In a project that
uses acme, `mkLib` reads the exports from that manifest.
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
without the entries it took from projects it uses. acme's caisson top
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
selectors on the caisson top decide what the project exports. A
configuration nested in the caisson top, such as a NixOS configuration
that keeps the modules under test, exports none of the registry entries.
The [Options](../reference/options.md) reference describes the
selectors. It also describes `caisson.<integration>.exported`, which
selects the nested configurations that a configuration passes up to
its parent, for the caisson top to publish.

## Using acme from the homelab

The homelab's `flake.nix`:

```nix
{{#include ../../examples/projects/flake.nix}}
```

`projects = dependencies: { inherit (dependencies) caisson acme; }`
adds acme's entries to the homelab's registries, each named
`acme/<name>`.

- The `acme/default` library overlay applies to the homelab's
  library, so `lib.acme.motd` is available.
- The `acme/default` package overlay joins the package overlay
  registry.
- The `acme/motd` module joins the NixOS module registry.

`libOverlayImports` on `mkLib` selects which library overlays apply.
Each configuration selects its modules from the registry.

A package config describes how caisson imports nixpkgs for each
system, with the overlays it applies. `mkLib` declares the homelab's
package config `default`. By default, that package config applies the
`acme/default` package overlay.
[Package configs](package-configs.md) shows how a package config
selects its overlays.

[topside](checks-and-topside.md) is the command-line tool for a
caisson project. `topside dependencies` lists the pins, acme among
them:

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

## The laptop

The homelab's caisson top, `configs/flake-parts/homelab/default.nix`,
adds the module `acme/motd` to the laptop's NixOS configuration:

```nix
{{#include ../../examples/projects/configs/flake-parts/homelab/default.nix}}
```

`topside selections` shows where each module in the laptop's NixOS
configuration came from:

```console
$ topside selections nixosConfigurations.laptop
children.system.x86_64-linux.children.nixos.laptop  (nixos)
  moduleImports   appended   modules.nixos."caisson/default" modules.nixos."acme/motd"   homelab: configs/flake-parts/homelab/default.nix:5
  default selection here
    modules.nixos."caisson/default"   the registry entry named default
  ...
```

`caisson/default` is caisson's default NixOS module, and the
homelab registers no NixOS module named `default`. So the laptop
imports `caisson/default` alone when it lists no modules. The
`extraModuleImports` on line number 5 of the caisson top appends
`acme/motd` to those modules.

The laptop's NixOS configuration, `configs/nixos/laptop/default.nix`,
declares the boot loader and the root file system:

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
