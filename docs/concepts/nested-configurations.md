# Nested configurations

A configuration declares other configurations in its modules. The
caisson top declares the laptop's NixOS configuration, and the laptop's
NixOS configuration declares alice's home-manager configuration. The
configuration that declares another is its parent, and the declared
configuration is a child of that parent. A child is evaluated with what
its parent gives it: the library and pins of the project, the systems,
the package set, and modules added to its defaults. It can read the
configuration of its parent, and its parent publishes it.

The files below are
[`examples/nested`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/nested)
of the repository of this site, which CI evaluates against the main
branch of caisson. [Configurations and modules](configurations-and-modules.md)
describes a single configuration, which this page builds on.

## Declaring a configuration in another

The caisson top, `configs/flake-parts/homelab/default.nix`, declares
two NixOS configurations and a flake-parts configuration named
`checks`:

```nix
{{#include ../../examples/nested/configs/flake-parts/homelab/default.nix}}
```

The laptop's NixOS configuration, `configs/nixos/laptop/default.nix`,
declares alice's home-manager configuration:

```nix
{{#include ../../examples/nested/configs/nixos/laptop/default.nix}}
```

Each child gets its name from the attribute it is declared under, and
the integration finds its file in the registry under that name:
`configs/home-manager/alice/default.nix` for alice. The directories stay
flat. The nesting is in the declarations, so
`configs/home-manager/alice/` sits beside `configs/nixos/laptop/`, not
under it.

topside prints the tree of configurations:

```console
$ topside tree
...  (flake-parts)   homelab

package configs
  default   x86_64-linux

configurations
  flake-parts      checks
  nixos            laptop     x86_64-linux   nixosConfigurations.laptop
    home-manager   alice      x86_64-linux   homeConfigurations."alice@laptop"
  nixos            server-1   x86_64-linux   nixosConfigurations.server-1
```

## Which configurations a configuration can declare

The option `caisson.<integration>.configurations` exists in an
evaluation when a module of that evaluation imports the
`configurationsModule` of the integration, a module that
`lib.caisson.<integration>` holds. The `core` module of caisson imports
it for every integration of caisson, and every configuration of a
caisson integration imports that `core` module. So a NixOS
configuration can declare home-manager configurations, a home-manager
configuration can declare nvf configurations, and a structural
configuration can declare any of them.

## What a child is evaluated with

### The library

A child is evaluated on the composed library of the project, the same
library as the caisson top. In that library, `lib.caisson.evalManifest`
is the manifest of the evaluation in progress. A manifest is the record
of one evaluation: the integration that made it as `type`, its `name`,
its `parent`, and its `ancestors` from the caisson top down. A module
learns where its configuration sits from it. The default NixOS module
of caisson sets `networking.hostName` to the `name` of the manifest,
which is why the host name of the laptop is `laptop`.

The closure of a registered file is fixed when the file is registered:
`closure-lib` is the library of the project that registered the file,
wherever the configuration that imports the file is declared
([Closed-over dependencies](closed-over-dependencies.md)).

### The pins

The pins of a project are the `dependencies` passed to `mkLib`, read
from `flake.lock` here. Every configuration of the project is evaluated
with them, and each child records the dependencies of its parent in its
manifest.

A flake-parts configuration can add pins for itself and the
configurations declared inside it, with the argument `dependencies`.
The `checks` configuration of the caisson top above does that with the
pins of `tests/dependencies`, a directory holding a `flake.nix` and a
`flake.lock` that `lib.caisson.pins.flake-compat` reads:

```nix
{{#include ../../examples/nested/tests/dependencies/flake.nix}}
```

`configs/flake-parts/checks/default.nix` reads the added pin
`treefmt-nix` from `inputs`, which flake-parts gives every module:

```nix
{{#include ../../examples/nested/configs/flake-parts/checks/default.nix}}
```

In the `checks` configuration, `inputs` holds the pins of `flake.lock`
and the pins of `tests/dependencies` together. A name that the parent
already pins keeps the pin of the parent. `tests/dependencies` pins
`nixpkgs`, and `flake.lock` pins it too, so the `checks` configuration
runs on the nixpkgs of `flake.lock`. The manifest of the `checks`
configuration records the pin it did not use under
`shadowedDependencies.nixpkgs`. An added pin cannot replace a pin of
the caisson top, so a project evaluates with one nixpkgs however deep a
configuration is declared.

A project that uses `homelab` locks the pins of its `flake.lock` and
not those of `tests/dependencies`. `nix flake check` on `homelab` builds
the formatting check `treefmt` from the added pin. The caisson top
refuses `dependencies`, because its pins are the ones passed to
`mkLib`.

### The systems

A NixOS configuration and a home-manager configuration are evaluated
per system: each has an evaluation result for each system. A child of
that kind declared in a configuration that is evaluated once gets an
evaluation result for each of the `systems` on `mkLib`, here
`x86_64-linux`. A child declared in a configuration evaluated per system
gets the system of its parent: alice's home-manager configuration has
an evaluation result for `x86_64-linux` because the laptop's NixOS
configuration has one. A parent that sets
`caisson.forChildren.systems` evaluates its children for the systems it
lists, as a NixOS configuration that holds an image for another
architecture does.

### The package set

A configuration runs on the package set of the package config named
`default`, unless it or a configuration above it selects another. A
configuration selects a set for itself and its children with
`defaultPkgs` on its constructor, and a parent selects one for its
children alone with `caisson.forChildren.defaultPkgs`
([Package sets and other projects](../guides/package-sets-and-projects.md)).

### Default modules

A parent puts configuration into its children by adding registered
modules to their default selection. The laptop's NixOS configuration
above adds the home-manager module `git-identity`:

```nix
caisson.forChildren.extraDefaultModuleImports.homeManager = lib: [
  lib.caisson.modules.homeManager.git-identity
];
```

Every home-manager configuration declared inside the laptop's NixOS
configuration imports `git-identity`, unless it passes `moduleImports`
and selects its modules itself. The option takes a function of the
library of the child that returns modules of the registry, and a module
that is not registered is refused.

caisson adds modules to the defaults of children in the same way. The
default NixOS module of caisson adds the home-manager module
`nixos-parent` to the home-manager configurations declared inside a
NixOS configuration. `nixos-parent` sets the home directory of alice
from `users.users.alice`. The default module of caisson-colmena adds
`colmena-deployment` to the NixOS configurations it deploys.

`caisson.forChildren` reaches the configurations of the class at any
depth inside the parent. `caisson.forNearestChildren` stops at the
nearest configuration of the class, and `caisson.forDirectChildren`
reaches only the configurations declared directly inside the parent.
[Modules and default selections](../guides/modules.md) works through
the three.

## Reading the parent

`modules/homeManager/git-identity/default.nix` sets the name git
records in alice's commits from the account the laptop's NixOS
configuration declares for her:

```nix
{{#include ../../examples/nested/modules/homeManager/git-identity/default.nix}}
```

The home-manager integration passes the options of the nearest NixOS
configuration above a home-manager configuration as `osConfig`, the
argument that the NixOS module of home-manager passes. In alice's
home-manager configuration, `osConfig.users.users.alice.description` is
`"Alice Liddell"`.

A child reads the result of the childless evaluation of its parent.
caisson evaluates a configuration that declares children twice. The
childless evaluation leaves its children out, and the full evaluation
holds them. The full result of the laptop's NixOS configuration holds
alice's home-manager configuration, so alice's home-manager
configuration cannot read it without reading itself. The childless
result holds every option of the laptop's NixOS configuration that does
not depend on a child.

`osConfig` is particular to home-manager. A module of any class reads
the nearest configuration of an integration above it from its
manifest, as `nixos-parent` reads the laptop's NixOS configuration:

```nix
(lib.caisson.integrations.nearestOf [ "nixos" ] lib.caisson.evalManifest).value.config
```

## A parent reading its children

`caisson.<integration>.configurations.<name>` reads back as the
manifest of the child, by system for a configuration evaluated per
system, and `.value.config` holds its options. In the childless
evaluation the children do not exist, so a definition in the parent
that reads a child is guarded with `lib.caisson.evalManifest.childless`.
The laptop's NixOS configuration above writes
`/etc/alice-git-name` from alice's home-manager configuration this way.
A child that read `environment.etc."alice-git-name".text` would see the
empty string of the childless evaluation.

## Configurations that read each other

The children of a parent read its childless result, so one child cannot
read another. `caisson.forChildren.unsafeCrossChildReferences`, set by
class on the parent, gives its children of that class the full result
of the parent in place of the childless one. They can then read each
other, and a loop between them is an infinite recursion that Nix
reports at evaluation time. The upstream-compatible colmena
integration sets `caisson.forNearestChildren.unsafeCrossChildReferences.nixos`,
which is how each node of a hive reads the others as colmena's `nodes`
argument. The [options reference](../reference/options.md) describes
the scopes of the setting.

## What passes up

A parent passes up the configurations declared inside it, and the
caisson top publishes each under the output of its integration:
`nixosConfigurations.laptop`, and alice's home-manager configuration as
`homeConfigurations."alice@laptop"`. A configuration is published under
its name alone when that name is unique in the project. Names that
collide gain the names of the configurations above them that tell them
apart.

`caisson.<integration>.exported` on the parent selects which of its
children of an integration it passes up. The caisson top of
`examples/nested` sets `caisson.flake-parts.exported = _: { };`, which
passes up none of its flake-parts children, so a project that reads
what `homelab` exports evaluates neither the `checks` configuration nor
its pins. The caisson top still gathers the checks of every
configuration declared inside it into its `checks` output, whatever
`exported` selects, so `nix flake check` builds `treefmt`. The
[options reference](../reference/options.md) describes `exported` and
the note that explains a selector.
