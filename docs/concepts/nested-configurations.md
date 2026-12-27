# Nested configurations

A configuration declares other configurations in its modules. The
caisson top declares the laptop's NixOS configuration, and the laptop's
NixOS configuration declares alice's home-manager configuration. The
configuration that declares another is its parent, and the declared
configuration is a child of that parent. A child is evaluated with what
its parent gives it: the library and pins of the project, the systems,
the package set, and modules added to its defaults. Its modules can use
the settings of its parent, and its parent publishes it.

The files below are
[`examples/nested`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/nested)
of the repository of this site, which CI evaluates against the main
branch of caisson. [Configurations and modules](configurations-and-modules.md)
describes a single configuration.

## Declaring one configuration inside another

The caisson top, `configs/flake-parts/homelab/default.nix`, declares
the NixOS configurations `laptop` and `server-1` and a flake-parts
configuration named `checks`:

```nix
{{#include ../../examples/nested/configs/flake-parts/homelab/default.nix}}
```

The laptop's NixOS configuration, `configs/nixos/laptop/default.nix`,
declares alice's home-manager configuration:

```nix
{{#include ../../examples/nested/configs/nixos/laptop/default.nix}}
```

alice's home-manager configuration is named `alice` because the laptop
declares it at `caisson.home-manager.configurations.alice`, and the
integration finds its file in the registry under that name:
`configs/home-manager/alice/default.nix`. The directories stay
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

## Any configuration can contain configurations of any integration of caisson

A configuration of any integration of caisson can declare
configurations of every integration of caisson.
The option `caisson.<integration>.configurations` exists in an
evaluation when a module of that evaluation declares it. The module of
caisson's options, `lib.caisson.modules.generic.caisson`, imports a
module that declares the option for every integration in
`lib.caisson`, the project's library. Every configuration of a caisson
integration imports the module of caisson's options. The `core` module
of its class imports it, and a class that has no `core` module in
caisson gets it from `frameworkModules`. So a NixOS
configuration can declare home-manager configurations, and a
home-manager configuration can declare configurations of
[nvf](https://github.com/NotAShelf/nvf), a Neovim distribution built
from modules. A structural configuration evaluates no tool's modules:
it groups the configurations declared in it, and it can declare
configurations of any integration of caisson. An integration that a
project adds from a library overlay is in `lib.caisson` too, so its
configurations can be declared in the same places, as
[Writing an integration](../guides/writing-an-integration.md) shows.

## What a nested configuration gets from its parent

### Nested configurations use the library of the project

A child is evaluated on the composed library of the project, the same
library as the caisson top. In that library, `lib.caisson.evalManifest`
is the manifest of the evaluation in progress. A manifest is an attribute
set that describes an evaluation: the integration that made it as `type`, its `name`,
its `parent`, and its `ancestors` from the caisson top down. A module
learns where its configuration sits from it. The default NixOS module
of caisson sets `networking.hostName` to the `name` of the manifest,
which is why the host name of the laptop is `laptop`.

Each file a project registers takes a first argument set from caisson,
before the arguments of the module system. In it, `closure-lib` is the
library of the project that registered the file. It stays that library
wherever the configuration that imports the file is declared, so a
module of another project keeps using the library and pins of the
project that registered it ([Closed-over dependencies](closed-over-dependencies.md)).

### Which pins a nested configuration uses, and how to add pins for one

The pins of a project are the `dependencies` passed to `mkLib`, taken
from `flake.lock` here. Every configuration of the project is evaluated
with them, and each child records the dependencies of its parent in its
manifest.

A flake-parts configuration can add pins for itself and the
configurations nested in it, with the argument `dependencies`.
The `checks` configuration of the caisson top above does that with the
pins of `tests/dependencies`, a directory holding a `flake.nix` and a
`flake.lock` that `lib.caisson.pins.flake-compat` loads:

```nix
{{#include ../../examples/nested/tests/dependencies/flake.nix}}
```

`configs/flake-parts/checks/default.nix` uses the added pin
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
the caisson top, so a project evaluates with a single nixpkgs however deep a
configuration is declared.

A project that uses `homelab` as an input locks the pins of the
`flake.lock` of `homelab` and not those of `tests/dependencies`. `nix flake check` on `homelab` builds
the formatting check `treefmt` from the added pin. The caisson top
refuses `dependencies`, because its pins are the ones passed to
`mkLib`.

### Which systems a nested configuration is evaluated for

A NixOS configuration and a home-manager configuration are evaluated
per system: each has an evaluation result for each system. A child of
that kind declared in a configuration that is evaluated once gets an
evaluation result for each of the `systems` on `mkLib`, here
`x86_64-linux`. A child declared in a configuration evaluated per system
gets the system of its parent: alice's home-manager configuration has
an evaluation result for `x86_64-linux` because the laptop's NixOS
configuration has one. A parent that sets
`caisson.forChildren.systems` evaluates its children for the systems
it lists, in place of the system the parent is evaluated for. A NixOS
configuration for `x86_64-linux` that declares a NixOS configuration
for a Raspberry Pi sets `caisson.forChildren.systems = [ "aarch64-linux" ];`,
so the configuration of the Raspberry Pi is evaluated for
`aarch64-linux`. The package config it runs on has to build a package
set for `aarch64-linux`, so its `caisson.nixpkgs.systems` has to list
`aarch64-linux`. That option defaults to the `systems` on `mkLib`.

### Which package set a nested configuration uses

A package config is a nixpkgs package set that a project declares on
`mkLib`, by name, with its overlays and settings. When a project
declares none, `mkLib` declares one named `default`. A configuration
runs on the package set of the package config named `default`, unless
it or a configuration above it selects another. A
configuration selects a set for itself and its children with
`defaultPkgs` on its constructor, and a parent selects one for its
children alone with `caisson.forChildren.defaultPkgs`
([Package sets and other projects](../guides/package-sets-and-projects.md)).

### Adding modules to the configurations nested in a parent

A parent puts configuration into its children by adding registered
modules to their default selection. The laptop's NixOS configuration
above adds the home-manager module `git-identity`:

```nix
caisson.forChildren.extraDefaultModuleImports.homeManager = lib: [
  lib.caisson.modules.homeManager.git-identity
];
```

Every home-manager configuration nested in the laptop's NixOS
configuration imports `git-identity`, unless it passes `moduleImports`
and selects its modules itself. The option takes a function of the
library of the child that returns modules of the registry, and a module
that is not registered is refused. A module registered in another class
is refused too, such as a NixOS module added for the class
`homeManager`. The message names the registry key of the module, its
class, and the class the option adds to. A module of the class
`generic` states no class, and every class takes it.

caisson adds modules to the defaults of children in the same way. The
default NixOS module of caisson adds the home-manager module
`nixos-parent` to the home-manager configurations that a NixOS
configuration declares. `nixos-parent` sets the home directory of alice
from `users.users.alice`. The default module of caisson-colmena adds
`colmena-deployment` to the NixOS configurations it deploys.

`forChildren`, `forNearestChildren`, and `forDirectChildren` add
modules this way, and they differ in which
configurations get the modules. Take a NixOS configuration `laptop` that
declares a structural configuration `users`, which declares the
home-manager configuration `alice`, and let `laptop` set each option
for the class `homeManager`:

- `caisson.forChildren.extraDefaultModuleImports.homeManager` adds
  its modules to every home-manager configuration nested in `laptop`, at
  any depth, so `alice` gets them.
- `caisson.forNearestChildren.extraDefaultModuleImports.homeManager`
  adds its modules to the nearest home-manager configurations below
  `laptop`. It
  passes through configurations of other classes, such as `users`, so
  `alice` gets its modules too. A configuration of the class
  `homeManager` nested in `alice` would not get them.
- `caisson.forDirectChildren.extraDefaultModuleImports.homeManager`
  adds its modules only to the configurations that `laptop` declares
  itself.
  `users` declares `alice`, so `alice` gets none of its modules.

[Modules and default selections](../guides/modules.md) works through
`forChildren` and `forNearestChildren` with NixOS configurations nested
in NixOS configurations.

## Using settings from the parent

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

caisson evaluates a configuration that declares children twice. The
childless evaluation is the evaluation with its children left out, and
the full evaluation holds them. A child gets the result of the
childless evaluation of its parent. The full result of the laptop's NixOS configuration holds
alice's home-manager configuration, so alice's home-manager
configuration cannot use it without depending on itself. The childless
result holds every option of the laptop's NixOS configuration that does
not depend on a child.

`osConfig` is particular to home-manager. A module of any class gets
the settings of a configuration above it from its manifest with
`nearestOf`, which takes a list of integrations and finds the nearest
configuration above of one of them. `nixos-parent` passes `[ "nixos" ]`,
so it gets the settings of the laptop's NixOS configuration:

```nix
let
  parent =
    lib.caisson.integrations.nearestOf [ "nixos" ] lib.caisson.evalManifest;
in
parent.value.config
```

## Using a nested configuration's settings in its parent

A module of the parent that refers to
`config.caisson.<integration>.configurations.<name>` gets the manifest
of the child. For a configuration evaluated per system it gets an
attribute set of manifests by system, so alice's manifest is
`config.caisson.home-manager.configurations.alice.x86_64-linux`. The
options of the child are under `.value.config` of its manifest. In the childless
evaluation the children do not exist, so a definition in the parent
that uses the settings of a child is guarded with
`lib.caisson.evalManifest.childless`.
The laptop's NixOS configuration above writes
`/etc/alice-git-name` from alice's home-manager configuration this way.
A child that used the value of `environment.etc."alice-git-name".text`
would get `""`, which the `then` branch of the guard in the laptop's
file sets for the childless evaluation.

## Using settings across sibling configurations

The children of a parent get its childless result, so a child cannot
use the settings of another child. `caisson.forChildren.unsafeCrossChildReferences`, set by
class on the parent, gives its children of that class the full result
of the parent in place of the childless one. They can then use the
settings of each other, and a loop between them is an infinite recursion that Nix
reports at evaluation time. The integration `colmena` takes a colmena
hive in the form colmena documents, which makes it an
[upstream-compatible integration](../guides/integrations.md#native-and-upstream-compatible-integrations).
It sets `caisson.forNearestChildren.unsafeCrossChildReferences.nixos`,
which is how each node of a hive refers to the settings of the others
through colmena's `nodes` argument. The [options reference](../reference/options.md) describes
the scopes of the setting.

## What a parent publishes from the configurations nested in it

A configuration exports its child configurations to its parent,
which exports them in turn, and the caisson top publishes each under
the output of its integration:
`nixosConfigurations.laptop`, and alice's home-manager configuration as
`homeConfigurations."alice@laptop"`. A configuration is published under
its name alone when that name is unique in the project. Names that
collide gain the segments of their paths that tell them apart, from
the segment nearest the caisson top. A segment is the name of a
configuration above or the system of an evaluation. A NixOS
configuration `web` declared in the caisson top and another declared
in the structural configuration `group` are published as
`x86_64-linux/web` and `group/web`. Their paths differ at the first
segment. That segment is the system for the `web` in the caisson top
and `group` for the `web` in `group`. A path that ends where the paths
fork keeps its name alone. A NixOS configuration `laptop` declared in
the caisson top and a NixOS configuration `laptop` nested in it are
published as `laptop` and `laptop/laptop`. Their paths fork beneath
the outer `laptop`, where its path ends. A segment is written as
`type/name` where configurations of two types hold its name at that
point, or where its name alone would let two published names read the
same. [`elide`](../reference/lib.md#elide) states the rule.

`caisson.<integration>.exported` on the parent selects which of its
children of an integration it exports. By default it exports every
child, so the caisson top of `examples/nested` publishes its `checks`
configuration. The caisson top gathers the checks of every
configuration nested in it, at any depth, into its `checks` output, whatever
`exported` selects. `nix flake check` therefore builds `treefmt`. The
[options reference](../reference/options.md) describes `exported`, and
`caisson.<integration>.exportNote`, a sentence that says what a
selector does to the configurations it exports.
