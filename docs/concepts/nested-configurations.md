# Nested configurations

Without caisson, each tool nests one evaluation in another
differently. A home-manager configuration inside a NixOS system goes
through home-manager's NixOS module and gets extra arguments from
`home-manager.extraSpecialArgs`. A NixOS system deployed by colmena
goes through colmena's hive. Each tool has different options for
arguments, package sets, and shared modules. In a caisson project,
nesting works the same way for every tool.

One configuration is nested in another when the other sets it as a
value of its `caisson.children` option. The top configuration sets the
laptop's NixOS configuration there, and the laptop's NixOS
configuration sets alice's home-manager configuration. The
configuration that sets another in `caisson.children` is its parent,
and the configuration it sets is a child of that parent.
A child is evaluated with what its parent gives it: the project's
library and pins, the systems, the package set, and modules added to
its defaults. The child's modules can use the parent's settings, and
by default the parent publishes the child.

The files below are
[`examples/nested`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/nested)
in this site's repository, which CI evaluates against caisson's main
branch. [Configurations and modules](configurations-and-modules.md)
describes a single configuration.

## Declaring a child

A configuration declares a child in its modules. The top configuration,
`configs/flake-parts/homelab/default.nix`, declares the NixOS
configurations `laptop` and `server-1` and a flake-parts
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
declares it as `caisson.children.home-manager.alice`, and the
integration finds its file in the registry under that name:
`configs/home-manager/alice/default.nix`. The directories stay
flat. The nesting is in the declarations, so
`configs/home-manager/alice/` sits beside `configs/nixos/laptop/`, not
under it.

[topside](../reference/topside.md) draws the configuration tree:

```console
$ topside configuration tree
{{#include ../../tests/examples/topside/nested-configuration-tree.txt}}
```

## Nesting across integrations

A configuration of any caisson integration can declare configurations
of every caisson integration. A NixOS configuration can declare
home-manager configurations. A home-manager configuration can declare
configurations of [nvf](https://github.com/NotAShelf/nvf), a Neovim
distribution built from modules. A structural configuration can
declare configurations of any caisson integration too. An integration
that a project adds from a library overlay is in `lib.caisson` too, so
its configurations can be declared in the same places, as
[Writing an integration](../guides/writing-an-integration.md) shows.

The `caisson.children.<integration>` option exists in an
evaluation when a module in that evaluation declares it. caisson's
options module, `lib.caisson.modules.generic."caisson/caisson"`,
imports a module that declares the option for every integration in
`lib.caisson`. The `generic` class holds modules that any class may
import. Every configuration of a caisson integration other than a
package config imports the options module. The integration adds
caisson's `core` module for the class to each evaluation, and that
`core` module imports the options module. For a class that has no
`core` module in caisson, the integration adds the options module
directly, through `frameworkModules`. A package config has no
`caisson.children` option. Its children are its package sets, one
for each system.

## Parent contributions

A parent gives each child the project's library and pins. It also
gives the child the systems the child is evaluated for, a package
set, and modules added to the child's default selection.

### The library

A child is evaluated on the project's composed library, the same
library as the top configuration. In that library, `lib.caisson.evalManifest`
is the manifest of the evaluation in progress. The manifest records
the integration that made the evaluation as `type`. It also records
the evaluation's `name`, its `parent`, and its `ancestors` from the
top configuration down. A module takes from the manifest the place of its
configuration in the tree. caisson's default NixOS module sets
`networking.hostName` to `name` from the manifest, so the laptop's
host name is `laptop`.

`closure-lib` in a file's closure is the library of the project that
registered the file. It stays that library wherever the configuration
that imports the file is declared. A module from another project
therefore keeps using the library and pins of the project that
registered it
([Closed-over dependencies](closed-over-dependencies.md)).

### Pins for nested configurations

The pins are the `dependencies` that a project passes to `mkLib`,
taken from `flake.lock` here. Every configuration in the project is
evaluated with them, and each child records its parent's dependencies
in its manifest.

A flake-parts configuration can add pins for itself and the
configurations nested in it, with the `dependencies` argument. The
`checks` configuration that the top configuration above declares does that
with the pins in `eval-data-dirs/flake-pins/dev-dependencies`. That is
an eval data directory, a directory of files that evaluation reads
([Repository layout](../layout.md#eval-data-dirs)). It holds a
`flake.nix` and a `flake.lock`. The top configuration refers to it as
`lib.caisson.evalDataDirs.flake-pins.dev-dependencies`,
and `lib.caisson.pins.flake-compat` loads it:

```nix
{{#include ../../examples/nested/eval-data-dirs/flake-pins/dev-dependencies/flake.nix}}
```

`configs/flake-parts/checks/default.nix` uses the added `treefmt-nix`
pin from `inputs`, which flake-parts gives every module:

```nix
{{#include ../../examples/nested/configs/flake-parts/checks/default.nix}}
```

In the `checks` configuration, `inputs` holds the pins from
`flake.lock` and from `dev-dependencies` together. A name that the
parent already pins keeps the parent's pin. `dev-dependencies` pins
`nixpkgs`, and `flake.lock` pins it too, so the `checks` configuration
runs on the nixpkgs from `flake.lock`. Its manifest records the pin it
did not use under `shadowedDependencies.nixpkgs`. An added pin cannot
replace a pin from the top configuration, so a project evaluates with a
single nixpkgs however deep a configuration is declared.

A project that uses `homelab` as an input locks the pins that
`homelab` records in `flake.lock`, and not those in
`dev-dependencies`. `nix flake check` on `homelab` builds the
`treefmt` formatting check from the added pin. The top configuration refuses
`dependencies`, because its pins are the ones passed to `mkLib`.

### Systems for nested configurations

A NixOS configuration and a home-manager configuration are evaluated
per system: each has an evaluation result for each system. A child of
that kind declared in a configuration that is evaluated once gets an
evaluation result for each of the `systems` on `mkLib`, here
`x86_64-linux`. A child declared in a configuration evaluated per system
gets its parent's system: alice's home-manager configuration has
an evaluation result for `x86_64-linux` because the laptop's NixOS
configuration has one. A parent that sets
`caisson.forChildren.systems` evaluates its children for the systems
it lists, in place of the system the parent is evaluated for. A NixOS
configuration for `x86_64-linux` that declares a NixOS configuration
for a Raspberry Pi sets `caisson.forChildren.systems = [ "aarch64-linux" ];`,
so the Raspberry Pi configuration is evaluated for
`aarch64-linux`. The package config it runs on has to build a package
set for `aarch64-linux`, so its `caisson.nixpkgs.systems` has to list
`aarch64-linux`. That option defaults to the `systems` on `mkLib`.

### Package sets for nested configurations

A package config is a nixpkgs package set that a project declares on
`mkLib`, by name, with its overlays and settings. When a project
declares none, `mkLib` declares one named `default`. A configuration
runs on the package set from the package config named `default`, unless
it or a configuration above it selects another. A
configuration selects a set for itself and its children with
`defaultPkgs` on its constructor, and a parent selects one for its
children alone with `caisson.forChildren.defaultPkgs`
([Package configs](../guides/package-configs.md)).

### Modules for nested configurations

A parent puts configuration into its children by adding registered
modules to their default selection. The laptop's NixOS configuration
above adds the `git-identity` home-manager module:

```nix
caisson.forChildren.extraDefaultModuleImports.homeManager = lib: [
  lib.caisson.modules.homeManager.git-identity
];
```

Every home-manager configuration nested in the laptop's NixOS
configuration imports `git-identity`, unless it passes `moduleImports`
and selects its modules itself. The option takes a function of the
child's library that returns modules from the registry, and a module
that is not registered is refused. A module registered in another class
is refused too, such as a NixOS module added for the `homeManager`
class. The message names the module's registry key, its class, and the
class the option adds to. A module of the `generic` class states no
class, and every class takes it.

caisson adds modules to default selections in the same way. caisson's
default NixOS module adds the `nixos-parent` home-manager module to the
home-manager configurations that a NixOS configuration declares,
through `caisson.forDirectChildren`, described below. So a
home-manager configuration gets the parent module of the NixOS,
nix-darwin, or system-manager configuration that it is declared in,
and none from a system configuration further up.
`nixos-parent` sets alice's home directory from `users.users.alice`.
The caisson-colmena default module adds `colmena-deployment` to the
NixOS configurations it deploys.

`forChildren`, `forNearestChildren`, and `forDirectChildren` add
modules this way, and they differ in which
configurations get the modules. Take a NixOS configuration `laptop` that
declares a structural configuration `users`, which declares the
home-manager configuration `alice`, and let `laptop` set each option
for the `homeManager` class:

- `caisson.forChildren.extraDefaultModuleImports.homeManager` adds
  its modules to every home-manager configuration nested in `laptop`, at
  any depth, so `alice` gets them.
- `caisson.forNearestChildren.extraDefaultModuleImports.homeManager`
  adds its modules to the nearest home-manager configurations below
  `laptop`. It
  passes through configurations of other classes, such as `users`, so
  `alice` gets its modules too. A configuration of the `homeManager`
  class nested in `alice` would not get them.
- `caisson.forDirectChildren.extraDefaultModuleImports.homeManager`
  adds its modules only to the direct children of `laptop`: the first
  configuration on each path down that is not structural. `users` is
  structural, so it passes the modules on, and `alice` gets them. A
  home-manager configuration that `alice` declared would not get
  them, and neither would one declared in a configuration of another
  integration, such as a NixOS configuration nested in `laptop`.

[Modules and default selections](../guides/modules.md) works through
`forChildren` and `forNearestChildren` with NixOS configurations nested
in NixOS configurations.

## Parent settings

A child's modules can use the settings of the configurations above it.
`modules/homeManager/git-identity/default.nix` sets the name git
records in alice's commits from the account the laptop's NixOS
configuration declares for her:

```nix
{{#include ../../examples/nested/modules/homeManager/git-identity/default.nix}}
```

The home-manager integration passes the options of the nearest NixOS
configuration above a home-manager configuration as `osConfig`, the
argument that home-manager's NixOS module passes. In alice's
home-manager configuration, `osConfig.users.users.alice.description` is
`"Alice Liddell"`.

caisson evaluates a configuration that declares children twice. The
childless evaluation is the evaluation with its children left out, and
the full evaluation holds them. A child gets the result of its
parent's childless evaluation. The full result of the laptop's NixOS
configuration holds
alice's home-manager configuration, so alice's home-manager
configuration cannot use it without depending on itself. The childless
result holds every option of the laptop's NixOS configuration that does
not depend on a child.

`osConfig` is particular to home-manager. A module of any class gets
the settings of a configuration above it from its manifest with
`nearestOf`, which takes a list of integrations and finds the nearest
configuration above whose integration is one of them. A module that passes
`[ "nixos" ]` gets the settings of the laptop's NixOS configuration:

```nix
let
  parent =
    lib.caisson.integrations.nearestOf [ "nixos" ] lib.caisson.evalManifest;
in
parent.value.config
```

## Child settings

A module in the parent that refers to
`config.caisson.children.<integration>.<name>` gets the child's
manifest. For a configuration evaluated per system it gets an
attribute set of manifests by system, so alice's manifest is
`config.caisson.children.home-manager.alice.x86_64-linux`. The
options are under `.value.config` in that manifest. In the childless
evaluation the children do not exist, so a definition in the parent
that uses a child's settings is guarded with
`lib.caisson.evalManifest.childless`.
The laptop's NixOS configuration above writes
`/etc/alice-git-name` from alice's home-manager configuration this way.
A child that used the value of `environment.etc."alice-git-name".text`
would get `""`, which the `then` branch of the guard in the laptop's
file sets for the childless evaluation.

## Sibling settings

A parent gives its children its childless result, so a child cannot
use another child's settings.
`caisson.forChildren.unsafeCrossChildReferences`, set by class on the
parent, gives its children of that class the parent's full result
beside the childless one, as
`lib.caisson.evalManifest.crossChildLevel`. `osConfig`,
`nearestOf`, `parent`, and the other readers of a configuration's
ancestors give the childless result. The children of other classes do
not get the full result. A child declared as a plain function of
`{ name, parent }` does not get it either. Only a configuration that an
integration's `mkConfiguration` returns, or a deferred configuration,
gets the full result. The children that get it can use each other's
settings. A loop between them is an infinite recursion that
Nix reports at evaluation time. The `colmena` integration takes a
colmena hive in the form colmena documents, which makes it an
[upstream-compatible integration](../reference/integrations.md#native-and-upstream-compatible-integrations).
It builds colmena's `nodes` argument in the colmena configuration's
full evaluation, from the NixOS configurations that the colmena
configuration declares. It hands `nodes` to each node, which is how
each node in a hive refers to the other nodes' settings. The
[options reference](../reference/options.md) describes the scopes the
setting takes.

## Publishing children

By default, a configuration exports its child configurations to its
parent, which exports them in turn. The top configuration publishes each of
them in its `configurations` output, under the integration that
declares it and then under its name. The `modules` output holds
modules under their class and name in the same way. The NixOS
configuration `laptop` is `configurations.nixos.laptop`, and alice's
home-manager configuration is
`configurations.home-manager."alice@laptop"`.

The top configuration derives a compatibility output from
`configurations` for each integration whose ecosystem's tools use one,
such as `nixosConfigurations`, which `nixos-rebuild` evaluates. The integration
declares the output's name. The laptop is also published as
`nixosConfigurations.laptop`, and alice's configuration as
`homeConfigurations."alice@laptop"`. Each is the same value as its
entry in `configurations`. Some compatibility outputs hold a single
value, such as `colmenaHive` and `formatter`. Such an output takes the
one configuration exported to it, whatever its name. It refuses a
second one, from the same integration or from another integration
that maps to the same output. `caisson.exported.<integration>` chooses
the one to export. An integration whose ecosystem's tools use no output
publishes its configurations in `configurations` alone.

A configuration is published under its name alone when that name is
unique in the project. Names that
collide gain the path segments that tell them apart, from the segment
nearest the top configuration. A segment is the name of a
configuration above or the system of an evaluation. A NixOS
configuration `web` declared in the top configuration and another declared
in the structural configuration `group` are published as
`x86_64-linux/web` and `group/web`. Their paths differ at the first
segment. That segment is the system for the `web` in the top configuration
and `group` for the `web` in `group`. A path that ends where the paths
fork keeps its name alone. A NixOS configuration `laptop` declared in
the top configuration and a NixOS configuration `laptop` nested in it are
published as `laptop` and `laptop/laptop`. Their paths fork beneath
the outer `laptop`, where its path ends. A segment is written as
`type/name` where configurations of two types hold its name at that
point, or where its name alone would make two published names equal. [`elide`](../reference/lib-caisson.md#lib.caisson.elide) states the rule.

`caisson.exported.<integration>` on the parent selects which of the
parent's children of that integration the parent exports. By default
the parent exports every child. A flake-parts or structural
configuration is published under no name, since neither integration
has an output to publish it to.
For such a child, `caisson.exported.<integration>` decides only whether
the configurations nested in it are passed up. In `examples/nested`,
the top configuration publishes no output for its flake-parts configuration
`checks`. The top configuration gathers checks from every configuration
nested in it, at any depth, other than a package config, a
[deferred configuration](../reference/lib.md#deferred-configurations),
or a configuration nested in a deferred configuration. It gathers
them into its `checks` output, whatever
`caisson.exported.<integration>` selects.
`caisson.exportedChecks` can leave them out. `nix flake check`
therefore builds `treefmt`. The
[options reference](../reference/options.md) describes
`caisson.exported.<integration>`. It also describes
`caisson.exportNote.<integration>`, which holds a sentence that says
what a selector does to the configurations it exports.

[Evaluating nested configurations](../deep-dives/how-nested-configurations-are-evaluated.md)
follows this example through caisson's code, from a child's
declaration to its published output. It covers a parent's two
evaluations, the systems a child is evaluated for, which outputs an
error in a child fails, and `unsafeCrossChildReferences`.
