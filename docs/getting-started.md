# Getting started

The example project is a flake with a library function
`lib.my-project.greeting`, a package `greet` built from it, a check
that tests the function, and a development shell. Each of these sits
in a separate file, and caisson finds the file by its path. [Without flakes](#without-flakes) builds the same project without
flakes, pinned with npins.

The files below are the
[`examples/getting-started`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/getting-started)
example in the repository of this site. CI evaluates the example
against the main branch of caisson.

## The files

```
flake.nix
configs/flake-parts/my-project/default.nix
lib-overlays/default/default.nix
modules/flake/default/default.nix
pkg-overlays/default/default.nix
```

caisson reads each directory into a registry: an attribute set of
entries, keyed by the name of the directory that holds each entry.

- `configs/<integration>/<name>/default.nix` is a configuration. The
  first directory says which integration evaluates it:
  `configs/flake-parts/` holds flake-parts configurations,
  `configs/nixos/` holds NixOS configurations, and so on.
- `modules/<class>/<name>/default.nix` is a module. The first
  directory is the module class: `modules/nixos/` holds NixOS modules,
  and `modules/flake/` holds flake-parts modules.
- `lib-overlays/<name>/default.nix` is a library overlay, which adds
  functions to `lib`.
- `pkg-overlays/<name>/default.nix` is a package overlay, which adds
  packages to `pkgs`.

An entry named `default` is what caisson uses when nothing else is
selected. A NixOS configuration imports the NixOS modules named
`default`, for example, unless it asks for others.
[Repository layout](layout.md) has the full set of conventions, and
[Configurations and modules](concepts/configurations-and-modules.md)
explains how a configuration and a module differ.

## flake.nix

```nix
{{#include ../examples/getting-started/flake.nix}}
```

`caisson.lib.caisson.mkLib` builds the library of the project. The
rest of `flake.nix` reads from that library.

- `dependencies` and `root` come from `pins.flake`, which reads the
  inputs of the flake. Each input becomes a dependency under its input
  name, and `self` becomes `root`. A file of the project reads a
  dependency as `closure-lib.caisson.dependencies.<name>`.
- `name` is the name of the project, `my-project`. The library
  overlays of the project add their functions under
  `lib.my-project`. The outermost configuration of the project is
  `configs/flake-parts/my-project/default.nix`, the flake-parts
  configuration with the same name. A `name` with no configuration
  registered under it is refused, and the error lists the
  configurations that are registered. Leaving `name` out is refused
  too, with the same list, when `configs/flake-parts` holds a
  configuration.
- `systems` lists the systems that caisson evaluates per-system
  configurations for, such as the `perSystem` outputs of flake-parts
  and NixOS configurations.
- `projects` is a function of the dependencies that the pin reader
  returned. It returns the other caisson projects whose registries join
  the registries of this project. Under `pins.flake` a dependency is
  the flake input itself. Listing caisson adds its integrations to
  the library, as `lib.caisson.<integration>`, and its modules to the
  module registry, as `caisson/<name>`.
- `modules`, `configs`, `libOverlays`, and `pkgOverlays` read the
  directories above. `caisson.lib.caisson.conventions ./.` returns the
  arguments of `mkLib` that the layout decides, so `flake.nix` does not
  write them by hand: `modules`, `configs`, `libOverlays`,
  `pkgOverlays`, and `pkgSets`. The `mkLib` call inherits the ones it
  uses. Each of them is a function that takes the library being built,
  and each but `pkgSets` reads the directory of its name. The library does not exist yet when `flake.nix` calls
  `conventions`, so `flake.nix` reads `conventions` from the `lib`
  output of the `caisson` input, as it reads `mkLib`.

An ecosystem is an upstream project that caisson evaluates code from,
such as nixpkgs or flake-parts. caisson takes the source of each
ecosystem from the dependency of the same name: flake-parts from the
input `flake-parts`, and the package sets from the input `nixpkgs`.
The library of nixpkgs, with the module system, `lib.types`, and the
rest, is the ecosystem `nixpkgs-lib`. The line
`nixpkgs-lib.follows = "nixpkgs";` in the inputs declares an input
named `nixpkgs-lib` that is the `nixpkgs` input under a second name.
The library then comes from the same nixpkgs checkout as the package
sets. See [Ecosystem sources](concepts/ecosystem-sources.md).

A package config describes how nixpkgs is instantiated for each
system: the nixpkgs source, the overlays, and the nixpkgs settings.
The call above declares no package configs, so `mkLib` declares a
package config named `default`. It builds a package set from the
`nixpkgs` source for each of the `systems` and applies the package
overlays named `default`. A configuration uses the package set of
`default` unless it selects another. A project declares its package
configs with the `pkgSets` argument of `mkLib`, which `conventions`
also returns, as
[Package sets and projects](guides/package-sets-and-projects.md)
shows.

The last line of `flake.nix`,
`lib.caisson.flake-parts.mkTopConfiguration { }`, evaluates
`configs/flake-parts/my-project/default.nix` and returns the outputs
of the flake.

## The caisson top: configs/flake-parts/my-project

`configs/flake-parts/my-project/default.nix` is a flake-parts
configuration. It is the outermost configuration of the project, and
caisson calls it the caisson top. A NixOS configuration, or any other
configuration of the project, is declared in this file or nested in a
configuration that this file declares. In this project, the file
defines a package and a check:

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

caisson calls the first argument set the closure. `closure-lib` is the library of
the project that registered the file, and `mkModule` is the function
that registers a module of the file's class. A file that uses neither
writes `{ ... }:` for it, as the files of this example do.
[Closed-over dependencies](concepts/closed-over-dependencies.md)
explains the closure.

The second argument set is the one flake-parts passes to any module.
Its `lib` is the library that `mkLib` built, so `lib.my-project.greeting`
is the function from the library overlay below.

## Running topside on the project

[topside](https://github.com/nix-caisson/topside) is the command-line
tool for a caisson project. It lists the configurations of a project,
shows where each module of a configuration came from, and lists the
pinned dependencies. It also builds the checks and moves the pins
forward. What it prints comes from the manifest that the caisson top
publishes. The manifest is the data caisson records about each
configuration.

Run `topside tree` in the directory of the project:

```console
$ nix run github:nix-caisson/topside -- tree
...  (flake-parts)   my-project

package configs
  default   x86_64-linux
```

The first line starts with the reference of the flake, cut to `...`
here. The integration of the caisson top, `flake-parts`, follows in
parentheses. The line ends with the name of the caisson top,
`my-project`. A package config is a
nixpkgs package set that a project declares on `mkLib`, and a project
that declares none gets one named `default`. As the project declares
NixOS or home-manager configurations, `tree` lists them under
`configurations`, with the flake output each is published under.

topside finds the project in the nearest directory upward that has a
`flake.nix`, and otherwise uses the `default.nix` of the current
directory. `--flake <ref>` names a flake, and `--file <path>` names a
Nix file. topside passes `--override-input` on to Nix. The commands on
the rest of this site write `topside` for
`nix run github:nix-caisson/topside --`. `topside --help` lists the
verbs, and the
[README of topside](https://github.com/nix-caisson/topside#readme)
describes each verb.

## A library overlay

`lib-overlays/default/default.nix`:

```nix
{{#include ../examples/getting-started/lib-overlays/default/default.nix}}
```

The overlay adds `greeting` under `lib.my-project`. It keeps what
earlier overlays put under `lib.my-project` by reading `prev`. The
library of the project applies the library overlays named `core`. It
also applies those named `default` unless `libOverlayImports` on
`mkLib` selects others.
[Library overlays](concepts/library-overlays.md) explains how overlays
combine.

## A package overlay

`pkg-overlays/default/default.nix`:

```nix
{{#include ../examples/getting-started/pkg-overlays/default/default.nix}}
```

The file takes the closure and returns `{ overlay }`, where `overlay`
is a nixpkgs overlay. It calls the library function through
`closure-lib`. The `default` package config applies the package
overlays named `default`, so `pkgs.my-project.greet` is in the `pkgs`
that `perSystem` receives.

## A module

`modules/flake/default/default.nix`:

```nix
{{#include ../examples/getting-started/modules/flake/default/default.nix}}
```

The module defines the development shell. A configuration that passes
no `moduleImports` imports the modules of its class named `default`.
For the flake-parts configuration that means the module above and
`caisson/default`, the default flake-parts module that caisson
registers. `moduleImports` is a function of the lib that returns the
modules to import, `lib: [ lib.caisson.modules.flake.default ]`, as
`libOverlayImports` is.
[Module classes](concepts/module-classes.md) covers registering and
selecting modules.

`topside selections` shows which modules the caisson top imports, and
where each came from:

```console
$ topside selections
...  (flake-parts)
  moduleImports   default   modules.flake."caisson/default" modules.flake.default
  default selection here
    modules.flake."caisson/default"   the registry entry named default
    modules.flake.default             the registry entry named default
  ...
```

Each entry under `default selection here` says "the registry entry
named default", and the names of the entries tell them apart.
`modules.flake.default` has no prefix, so this project registers it.
It is the file above. `modules.flake."caisson/default"` has the prefix
`caisson/`. `caisson` is the name under which the project lists
caisson in `projects`, so caisson registers that module.
Without a path, topside shows the caisson top.

## Building and inspecting the project

```sh
nix build
nix flake check
nix develop
```

`nix build` builds `packages.x86_64-linux.default`, the `greet`
script. `nix flake check` builds the check `greeting`. `nix develop`
enters the shell with `nixfmt`.

## Without flakes

A project pinned with another tool calls the same `mkLib`, with its
pins read by a different function. A `default.nix` takes the place of
`flake.nix`: it calls `mkLib`, evaluates the caisson top, and is read
by Nix with `--file`. This example pins its dependencies with
[npins](https://github.com/andir/npins). It is
[`examples/without-flakes`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/without-flakes)
in the repository of this site, and CI evaluates it with the other
examples.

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
- `import sources.caisson` evaluates the `default.nix` of caisson. It
  returns the library of caisson as `lib`, the same library that the
  flake of caisson publishes as its `lib` output.
- `pins.npins ./npins` reads `npins/sources.json` into
  `dependencies`, with the revision of each pin.
- Under `pins.npins` a dependency is the source tree that npins
  fetched. The tree carries no manifest, so `mkLib` would find no
  exports in it. The `projects` function imports the tree, and the
  project is the value of the `default.nix` of caisson.
- npins records no revision for the repository that holds the pins,
  so `pins.gitRoot ./.` reads `root` from the git working tree. That
  read needs an impure evaluation, and `--file` evaluations are impure
  by default.
- npins has nothing like the `follows` of a flake input, so
  `defaultEcosystemSrc` names the `nixpkgs` pin under the `nixpkgs-lib`
  key, and under the `nixos` key for the NixOS module collection.
- `structural` is the integration for configurations that declare
  other configurations and publish them, without flake-parts. Its
  `mkTopConfiguration` returns the published outputs, such as
  `nixosConfigurations`. It also returns the manifest under
  `caisson.manifest` and the library of the project as `lib`. The
  manifest lists the configurations, and topside reads it.

Here the caisson top is a structural configuration,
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

The tools read `default.nix` with their file flags:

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

- [NixOS, home-manager, and colmena](guides/nixos-home-manager-colmena.md)
  nests a home-manager configuration in a NixOS configuration, and
  that NixOS configuration in a colmena configuration.
- [Modules and default selections](guides/modules.md) registers modules
  and selects them.
- [Package sets and other projects](guides/package-sets-and-projects.md)
  declares package configs and uses another caisson project.
- [Hardware and disks](guides/hardware-and-disks.md) declares a computer,
  its disk layout, and its NixOS configuration.
- [Checks, upgrades, and topside](guides/checks-and-topside.md) inspects
  a project, builds its checks, and updates its pins.
- [Choosing an integration](guides/integrations.md) lists the
  integrations.
- [Repository layout](layout.md) lists the conventions for the
  directories.
- [Configurations and modules](concepts/configurations-and-modules.md)
  says what a configuration evaluates, and
  [Nested configurations](concepts/nested-configurations.md) says what
  a configuration gives the configurations nested in it.
- [Module classes](concepts/module-classes.md) and
  [Library overlays](concepts/library-overlays.md) explain the
  registries.
