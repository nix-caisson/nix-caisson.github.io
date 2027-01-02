# Getting started

The example project is a flake with a library function
`lib.my-project.greeting`, a package `greet` built from it, a check
that tests the function, and a development shell. Each of these sits
in a separate file, and caisson registers the file under the name
that its path gives.
[Without flakes](#without-flakes) builds the same project without
flakes, pinned with npins. The page uses the terms that the
[Overview](overview.md#terms) defines, such as
configuration, integration, and module class.

The files below are the
[`examples/getting-started`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/getting-started)
example in the site repository. CI evaluates the example against
caisson's main branch.

## The files

```
flake.nix
configs/flake-parts/my-project/default.nix
lib-overlays/default/default.nix
modules/flake/default/default.nix
packages/greet/package.nix
```

caisson fills a registry from each directory. A registry is an
attribute set, keyed by name, of a project's modules of one class, its
configurations of one integration, its library overlays, its package
overlays, its evaluation data directories (`evalDataDirs`), or its
source directories (`sourceDirs`). Each entry is keyed by the name of the directory
that holds it. Under `configs/` and `modules/`, the first directory level is the
**registry key**, and the entries are grouped under it.

- `configs/<integration>/<name>/default.nix` is a configuration. The
  first directory says which integration evaluates it:
  `configs/flake-parts/` holds flake-parts configurations,
  `configs/nixos/` holds NixOS configurations, and so on.
- `modules/<class>/<name>/default.nix` is a module. The first
  directory is the module class: `modules/nixos/` holds NixOS modules,
  and `modules/flake/` holds flake-parts modules.
- `lib-overlays/<name>/default.nix` is a library overlay. It holds a
  Nix overlay, a `final: prev:` function. The overlay adds functions
  to the project's library, `lib`.
- `packages/<name>/package.nix` is a package. It holds the function
  that `callPackage` calls, as a `package.nix` in nixpkgs does. The
  package is `pkgs.<project>.<name>` in the project's package sets and
  `packages.<system>.<name>` in the flake's outputs.

An entry named `default` is what caisson uses when nothing else is
selected. A NixOS configuration imports the NixOS modules named
`default`, for example, unless its `moduleImports` selects others.
[Repository layout](layout.md), the next page, lists every directory
that caisson registers entries from.

## flake.nix

```nix
{{#include ../examples/getting-started/flake.nix}}
```

`caisson.lib.caisson.mkLib` builds the project's library, `lib`. The
library holds the project's functions, the functions of the caisson
projects it lists, and the registries. The rest of `flake.nix` uses
that library. The call gives `mkLib` these arguments:

- `dependencies` comes from `pins.flake`, which takes the flake
  inputs. Each input but `self` becomes a dependency under its input
  name. caisson calls the dependencies the project's pins. A file in
  the project refers to them through the
  [closure](#the-top-configuration-configsflake-partsmy-project), which a
  section below defines.
- `root` comes from `roots.flake inputs ./.`. It identifies the
  project and says where it is. `root.path` is `./.`, the directory of
  `flake.nix`. The revision fields and `outPath` come from
  `inputs.self`, which Nix adds to a flake's inputs.
  [`roots`](reference/lib.md#roots) says why the location comes from
  the path and not from `self`.
- `name` is the project name, `my-project`. The library overlays add
  their functions under `lib.my-project`. The top configuration is
  `configs/flake-parts/my-project/default.nix`, the flake-parts
  configuration with the same name.
- `systems` lists the systems that caisson evaluates per-system
  configurations for, such as NixOS configurations and the
  `perSystem` outputs in flake-parts.

`mkLib` also takes `projects`, a function of the dependencies that
returns the other caisson projects whose registries join this
project's registries. caisson calls them listed projects. Under
`pins.flake` a dependency is the flake input itself. The call leaves
`projects` out, so `mkLib` lists caisson, the input named `caisson`.
Listing caisson adds its integrations to the library, as
`lib.caisson.<integration>`, and its modules to the module registry,
as `caisson/<name>`.

The call names no directories. Because it gives a `root`, `mkLib`
fills the registries from the directories under `root.path` by
default. It registers the modules in `modules/`, the configurations in
`configs/`, the library overlays in `lib-overlays/`, the package
overlays in `pkg-overlays/`, and the packages in `packages/`. The
function that decides this is
`lib.caisson.conventions`. An argument that the call gives, such as
`modules`, takes the place of the one from `conventions`.
[Repository layout](layout.md) lists every directory that
`conventions` registers, and
[`conventions`](reference/lib-caisson.md#lib.caisson.conventions) says how to turn it off.

A `name` with no configuration registered under it is refused, and
the error lists the configurations that are registered. Leaving
`name` out is refused too, with the same list, when
`configs/flake-parts` holds a configuration.

An ecosystem is an upstream project that caisson evaluates code from,
such as nixpkgs or flake-parts. Its ecosystem source is the source
tree that caisson evaluates it from. Each source has a key, such as
`nixpkgs` or `flake-parts`. By default, caisson takes each
ecosystem source from the dependency with the same name as its key.
flake-parts comes from the `flake-parts` input, and the package sets
come from the `nixpkgs` input.
The nixpkgs library, with the module system, `lib.types`, and the
rest, is the `nixpkgs-lib` ecosystem. The line
`nixpkgs-lib.follows = "nixpkgs";` in the inputs declares an input
named `nixpkgs-lib` that is the `nixpkgs` input under a second name.
The library then comes from the same nixpkgs checkout as the package
sets. [Ecosystem sources](concepts/ecosystem-sources.md) covers the
keys and how to name a source.

A package config describes how nixpkgs is instantiated for each
system. It names the nixpkgs source, the package overlays, and the
nixpkgs settings. The project registers nothing in `configs/nixpkgs`,
so `lib.caisson.conventions` declares a package config named
`default`. It builds a package set
from the `nixpkgs` source for each of the `systems` and applies the
package overlays named `default`, which include the overlay that
places the project's packages. A configuration uses the `default`
package set unless it selects another.
[Package configs](guides/package-configs.md) shows how a project
declares its package configs.

The last line of `flake.nix`,
`lib.caisson.flake-parts.mkTopConfiguration { }`, evaluates
`configs/flake-parts/my-project/default.nix` and returns the flake
outputs.

## The top configuration: configs/flake-parts/my-project

`configs/flake-parts/my-project/default.nix` is a flake-parts
configuration, and it is this project's top configuration. A NixOS
configuration, or any other configuration in the project, is declared
in this file or nested in a configuration that this file declares. In
this project, the file defines a package and a check:

```nix
{{#include ../examples/getting-started/configs/flake-parts/my-project/default.nix}}
```

A configuration file or a module file is a function that takes the
arguments caisson passes, then the usual module arguments, and returns
a module:

```nix
{ closure-lib, mkModule, ... }:   # the arguments caisson passes in
{ config, lib, pkgs, ... }:       # the usual module arguments
{
  # an ordinary module
}
```

caisson calls the first argument set the closure. The word does not
mean a Nix store closure here. A module's closure holds two values:

- `closure-lib` is the library that `mkLib` builds for the project
  that registered the file. The file refers to that project's pins as
  `closure-lib.caisson.dependencies.<name>`, so it gets the same pins
  when another project imports it.
- `mkModule` turns a file written in this two-argument shape into a
  module, by applying the closure to it. It is bound to the registry
  key that the file is registered under, such as `flake-parts` for a
  file under `configs/flake-parts`. A file that registers further
  modules uses it ([`mkModule`](reference/lib-caisson.md#lib.caisson.mkModule)).

A file that uses neither value writes `{ ... }:` for the closure, as
the files in this example do.
[Closed-over dependencies](concepts/closed-over-dependencies.md)
explains the closure.

The second argument set is the one flake-parts passes to any module.
Its `lib` is the library that `mkLib` built, so
`lib.my-project.greeting` is the function from the library overlay
below.

## Running topside

[topside](reference/topside.md) lists the configurations, shows where
each module in a configuration came from, and lists the pinned
dependencies. It also builds the checks and moves the pins forward.
What it prints comes from the manifest that the top configuration
publishes. A topside command is a noun and a verb, such as
`configuration tree`.

Run `topside configuration tree` in the project directory:

```console
$ nix run github:nix-caisson/topside -- configuration tree
{{#include ../tests/examples/topside/getting-started-configuration-tree.txt}}
```

The line starts with `my-project`, the name of the top configuration. The
integration that evaluates the top configuration, `flake-parts`, follows in
parentheses. The line ends with the flake reference, whose directory,
`lastModified`, and `narHash` are cut to `…` here. When the project
declares NixOS or home-manager configurations, `configuration tree`
draws them under the top configuration, each with the flake output it is
published under.

topside finds the project in the nearest directory upward that has a
`flake.nix`, and otherwise uses `default.nix` in the current
directory. `--flake <ref>` names a flake, and `--file <path>` names a
Nix file. For a flake, topside passes `--override-input` on to Nix.
The commands on
the rest of this site write `topside` for
`nix run github:nix-caisson/topside --`. `topside --help` lists the
commands, and the [topside reference](reference/topside.md) describes
each command and how to install topside.

## A library overlay

`lib-overlays/default/default.nix`:

```nix
{{#include ../examples/getting-started/lib-overlays/default/default.nix}}
```

The overlay adds `greeting` under `lib.my-project`. It keeps what
earlier overlays put under `lib.my-project` by extending
`prev.my-project`. As
with modules, the library applies every library overlay named
`core`. It also applies those named `default`, unless the
`libOverlayImports` argument to `mkLib` names others.
[Library overlays](concepts/library-overlays.md) explains how overlays
combine.

## A package

`packages/greet/package.nix`:

```nix
{{#include ../examples/getting-started/packages/greet/package.nix}}
```

The file takes the closure, as a module file does, and returns the
function that `callPackage` calls. It calls the library function
through `closure-lib`, the project's library. Its `lib` is the `lib`
of the package set, the nixpkgs library. caisson registers each
package in `packages/` in the `packages` registry and places it
under `pkgs.my-project`, so `pkgs.my-project.greet` is in the `pkgs`
that `perSystem` receives. The flake publishes it as
`packages.x86_64-linux.greet`.
[Repository layout](layout.md#packages) says how a directory name
places a package deeper in the package set, such as in
`kdePackages`.

## A module

`modules/flake/default/default.nix`:

```nix
{{#include ../examples/getting-started/modules/flake/default/default.nix}}
```

The module defines the development shell. The top configuration passes no
`moduleImports`, so its default selection is the flake-parts modules
named `default`. Those are the module above and `caisson/default`,
the default flake-parts module that caisson registers. To select other
modules, a configuration passes `moduleImports`, a function of the
library that returns the modules to import, such as
`lib: [ lib.caisson.modules.flake.default ]`. `libOverlayImports`
takes the same shape.
[Module classes](concepts/module-classes.md) covers registering and
selecting modules.

`topside selection show` shows which modules the top configuration imports,
and where each came from:

```console
$ topside selection show
{{#include ../tests/examples/topside/getting-started-selection-show.txt}}
```

Each entry under `default selection here` says "the registry entry
named default", and the entry names tell them apart.
`modules.flake.default` has no prefix, so this project registers it.
It is the file above. `modules.flake."caisson/default"` has the prefix
`caisson/`. `caisson` is the name under which `mkLib` lists caisson
by default, so caisson registers that module.
Without a path, topside shows the top configuration.

## Building and inspecting the project

```sh
nix build
nix flake check
nix develop
```

`nix build` builds `packages.x86_64-linux.default`, the `greet`
script, which the top configuration names as the default package.
`nix flake check` builds the `greeting` check. `nix develop` enters
the shell with `nixfmt`.

## Without flakes

A project pinned with another tool calls the same `mkLib`, with its
pins read by a different function. A `default.nix` takes the place of
`flake.nix`: it calls `mkLib` and evaluates the top configuration, and
the tools evaluate it with `--file`. This example pins its dependencies with
[npins](https://github.com/andir/npins). It is
[`examples/without-flakes`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/without-flakes)
in the site repository, and CI evaluates it with the other examples.

The pins:

```sh
npins init --bare
npins add github NixOS nixpkgs -b nixos-unstable
npins add github nix-caisson caisson -b main
```

`default.nix`:

```nix
{{#include ../examples/without-flakes/default.nix}}
```

- `import ./npins` loads the file npins writes, which fetches the pins.
- `import sources.caisson` evaluates `default.nix` in the caisson
  source. It returns the caisson library as `lib`, the same library
  that the caisson flake publishes as its `lib` output.
- `pins.npins ./npins` reads `npins/sources.json` into
  `dependencies`, with the revision each pin is at.
- Under `pins.npins` a dependency is the source tree that npins
  fetched. The tree carries no manifest, so `mkLib` refuses it as a
  project. The `projects` function imports the tree, and the
  project is what that `default.nix` evaluates to.
- npins records no revision for the repository that holds the pins,
  so `roots.git ./.` takes `root` from the git working tree.
  `root.path` is the directory of `default.nix`. Fetching the working
  tree needs an impure evaluation. `--file` evaluations are impure by default.
- By default, `mkLib` registers the directories under `root.path`, as
  in the flake above. This project has only `configs`.
- `defaultEcosystemSrc` is a function of the dependencies that
  returns an ecosystem source for each key it names. npins has nothing
  like `follows` on a flake input, so `defaultEcosystemSrc` names the
  `nixpkgs` pin under the `nixpkgs-lib` key. It also names that pin
  under the `nixos` key, the key for the NixOS module collection.
- `structural` is the integration for configurations that declare
  other configurations and publish them, without flake-parts. Its
  `mkTopConfiguration` returns the published outputs. One is
  `configurations`, which holds every published configuration by
  integration and name. The others are the outputs that the tools of
  each ecosystem use, such as `nixosConfigurations`. It also returns
  the manifest under `caisson.manifest` and the library as `lib`. The
  manifest lists the configurations, and topside reads it.

Here the top configuration is a structural configuration,
`configs/structural/my-project/default.nix`. It declares a NixOS
configuration, `laptop`:

```nix
{{#include ../examples/without-flakes/configs/structural/my-project/default.nix}}
```

`configs/nixos/laptop/default.nix` takes the closure and the module
arguments and returns an ordinary NixOS module:

```nix
{{#include ../examples/without-flakes/configs/nixos/laptop/default.nix}}
```

The tools evaluate `default.nix` with their file flags:

```sh
nixos-rebuild build --file . --attr nixosConfigurations.laptop
nix-build -A nixosConfigurations.laptop.config.system.build.toplevel
nix run github:nix-caisson/topside -- --file ./default.nix configuration tree
npins update
```

```console
$ topside --file ./default.nix configuration tree
{{#include ../tests/examples/topside/without-flakes-configuration-tree.txt}}
```

A project with a `flake.nix` and a `flake.lock` can keep a
`default.nix` beside them that reads the lock with
`pins.flake-compat ./.` in place of `pins.npins ./npins`. The flake and
the `default.nix` then build from the same pinned trees.

## Next steps

The next page, [Repository layout](layout.md), lists the directories
that caisson registers entries from. The concept pages follow it.
[Configurations and modules](concepts/configurations-and-modules.md)
says what a configuration evaluates.
[Module classes](concepts/module-classes.md) covers registering and
selecting modules, and
[Nested configurations](concepts/nested-configurations.md) says what a
configuration gives the configurations nested in it.

To go on from this project with a worked example, start with one of
the guides:

- [colmena, NixOS, and home-manager](guides/nixos-home-manager-colmena.md)
  nests a home-manager configuration in a NixOS configuration, and
  that NixOS configuration in a colmena configuration.
- [Modules and default selections](guides/modules.md) registers modules
  and selects them.
- [Package configs](guides/package-configs.md) declares package
  configs and the overlays they apply.
- [Using another caisson project](guides/other-projects.md) uses
  another caisson project's library, packages, and modules.
- [Hardware and disks](guides/hardware-and-disks.md) declares a computer,
  its disk layout, and its NixOS configuration.
- [Checks, upgrades, and topside](guides/checks-and-topside.md) inspects
  a project, builds its checks, and updates its pins.
- [Integrations](reference/integrations.md) lists the
  integrations.
