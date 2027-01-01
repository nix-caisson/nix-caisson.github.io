# Modules and default selections

A flake with several NixOS and home-manager configurations usually
has modules that many of them share. Listing those modules in the
imports of every configuration repeats the list in each file.
caisson lets each configuration import shared modules without
listing them. It also lets a configuration give modules to every
configuration declared inside it.

This guide builds a homelab flake that keeps its NixOS and
home-manager modules in `modules/`. Its configurations import them
as follows:

- The NixOS configurations `laptop` and `laptop-installer` import the
  project's `default` module without listing it. They also import
  `desktop`, because a configuration that groups them gives it to
  them.
- `laptop` also imports `backup`.
- `server-1` lists its modules itself and leaves out the project's
  `default` module.
- alice's home-manager configuration adds `dev-tools` to the modules
  it imports without listing them.

The project is
[`examples/modules`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/modules),
and CI evaluates it against caisson's main branch. It is a flake.
[Without flakes](../getting-started.md#without-flakes) shows the same
`mkLib` call pinned with npins.

## Module registration

A module in caisson is a module of a module system, such as a NixOS
module, that configurations import. Each is registered from a file
under `modules/`. A configuration is one evaluation of a module
system, such as one NixOS system, declared in a file under
`configs/`.
[Configurations and modules](../concepts/configurations-and-modules.md)
explains how the two differ.

The `mkLib` call in `flake.nix` gives a `root`, which says where the
project is. By default, `mkLib` then fills registries from the files
in `modules/` and `configs/` under the root. A registry is an
attribute set, keyed by name, of a project's modules of one class, its
configurations of one integration, its library overlays, its package
overlays, its evaluation data directories (`evalDataDirs`), or its
source directories (`sourceDirs`):

```nix
{{#include ../../examples/modules/flake.nix}}
```

Each module is a file named `modules/<class>/<name>/default.nix`.
The class is the name of the module system the module is written for, such as
`nixos` or `homeManager`.
[Module classes](../concepts/module-classes.md) lists the classes.
This project has these modules:

```
modules/nixos/default/default.nix
modules/nixos/desktop/default.nix
modules/nixos/backup/default.nix
modules/homeManager/default/default.nix
modules/homeManager/dev-tools/default.nix
```

Like a configuration file, a module file is a function that takes the
arguments caisson passes and returns the module:

```nix
{ closure-lib, mkModule, ... }:
{ config, lib, pkgs, ... }:
{
  # NixOS options go here.
}
```

caisson calls the first argument set the closure. It holds
`closure-lib`, the library of the project that registered the file.
[Closed-over dependencies](../concepts/closed-over-dependencies.md)
explains these arguments. The modules in this example don't use them,
so they write `{ ... }:`. `modules/nixos/default/default.nix`:

```nix
{{#include ../../examples/modules/modules/nixos/default/default.nix}}
```

`modules/nixos/desktop/default.nix`:

```nix
{{#include ../../examples/modules/modules/nixos/desktop/default.nix}}
```

Inside a configuration, a registered module is
`lib.caisson.modules.<class>.<name>`, such as
`lib.caisson.modules.nixos.desktop`. The functions that select
modules, shown below, receive the lib the evaluation runs on as their
argument and name modules the same way.

The `projects` argument to `mkLib` lists other caisson projects.
Their registry entries join this project's registries. An entry from
a listed project gets the project's name as a prefix. This project
lists caisson, so caisson's default NixOS module is
`lib.caisson.modules.nixos."caisson/default"`.

## Default selections

A configuration imports some registered modules without listing them.
`mkConfiguration` declares a configuration. Its `moduleImports`
argument lists modules for the configuration to import. When a
configuration passes no `moduleImports`, it imports the modules named
`default` in its class, from this project and from each project in
`projects`. It also imports modules that a configuration above it
adds for it. caisson calls these modules the default
selection. For a NixOS configuration in this project, the modules
named `default` are this project's `modules/nixos/default` and
caisson's `caisson/default`. A module named `core` is imported by
every configuration in its class, even by a configuration that passes
`moduleImports`.
[Module classes](../concepts/module-classes.md) explains `core` and
`default`.

## Modules for nested configurations

A configuration can declare other configurations. A configuration
that another configuration declares is nested in it, and the
declaring configuration is its parent.
[Nested configurations](../concepts/nested-configurations.md)
describes what a parent gives the configurations nested in it. The
outermost configuration is the top configuration, which caisson evaluates
into the flake's outputs, as the
[Overview](../overview.md#terms) defines.

A structural configuration builds nothing. It groups the
configurations declared in it and publishes their outputs. The
project's top configuration, `configs/flake-parts/homelab/default.nix`,
declares the NixOS configuration `server-1` and the structural
configuration `workstations`:

```nix
{{#include ../../examples/modules/configs/flake-parts/homelab/default.nix}}
```

`configs/structural/workstations/default.nix` declares the laptop,
and makes the NixOS configurations nested in `workstations`
import `desktop` and `backup` without listing them:

```nix
{{#include ../../examples/modules/configs/structural/workstations/default.nix}}
```

Any configuration, structural or not, can add modules to what the
configurations nested in it import by default with these options:

- `caisson.forChildren.extraDefaultModuleImports.<class>` adds modules
  to each configuration in that class nested in the configuration that
  sets the option, at any depth. Here `desktop` goes to `laptop` and
  to `laptop-installer`.
- `caisson.forNearestChildren.extraDefaultModuleImports.<class>` adds
  modules to the nearest configurations in that class. A configuration
  in that class nested in one of those configurations does not get
  them. Here `backup` goes to `laptop`. `laptop` declares
  `laptop-installer`, which does not get `backup`.
- `caisson.forDirectChildren.extraDefaultModuleImports.<class>` adds
  modules to the direct children of the configuration: the first
  configuration on each path down that is not structural. A
  structural configuration only groups the configurations in it, so
  the modules pass through it to the configurations it declares.

The value is a function, and caisson calls it with the library of
each configuration that receives the modules. The function names a
module from this project as `lib.caisson.modules.<class>.<name>`.
[Nested configurations](../concepts/nested-configurations.md#modules-for-nested-configurations)
covers what else a configuration gives the configurations nested in it.

The laptop's NixOS configuration declares an installer for the laptop
and alice's home-manager configuration:

```nix
{{#include ../../examples/modules/configs/nixos/laptop/default.nix}}
```

The NixOS configurations import these modules:

| NixOS configuration | `caisson/default` | `default` | `desktop` | `backup` |
| --- | --- | --- | --- | --- |
| `laptop` | yes | yes | yes | yes |
| `laptop-installer` | yes | yes | yes | no |
| `server-1` | yes | no | no | no |

`topside selection show` shows the modules a configuration imports
and where each module comes from. topside is the command-line tool
for a caisson project, described in the
[topside reference](../reference/topside.md). For
`laptop-installer`, `desktop` comes from `workstations`:

```console
$ topside selection show nixosConfigurations.laptop.laptop-installer
{{#include ../../tests/examples/topside/modules-selection-show-installer.txt}}
```

## `moduleImports`

A configuration chooses exactly which modules it imports with
`moduleImports`. `server-1` passes `moduleImports`, a function that
receives the lib and returns the modules to import. It takes them
from the registered NixOS modules in `lib.caisson.modules.nixos`:

```nix
moduleImports = lib: [ lib.caisson.modules.nixos."caisson/default" ];
```

The list replaces the modules `server-1` would import by default, so
`server-1` imports `caisson/default` and leaves out this project's
`default` module. A configuration that passes `moduleImports` keeps
`caisson/default` in the list when it needs what that module does. In
a NixOS configuration, `caisson/default` activates the home-manager
configurations that the NixOS configuration declares.

## `extraModuleImports`

With `extraModuleImports`, a configuration imports more modules on top
of the defaults. Alice's home-manager configuration passes it
instead:

```nix
extraModuleImports = lib: [ lib.caisson.modules.homeManager.dev-tools ];
```

The list comes after the modules alice's configuration imports by
default, which stay:

```console
$ topside selection show nixosConfigurations.laptop.alice
{{#include ../../tests/examples/topside/modules-selection-show-alice.txt}}
```

Alice's configuration imports caisson's `caisson/default` and
`caisson/nixos-parent`, and this project's `default` and `dev-tools`.
The laptop's NixOS configuration adds `caisson/nixos-parent` to the
modules that the home-manager configurations declared in it import by
default, through `caisson.forDirectChildren`.

## `excludedDefaultModuleImports`

With `excludedDefaultModuleImports`, a configuration leaves modules
out of its default selection. If the laptop's installer has no use
for `desktop`, which `workstations` adds, it passes:

```nix
laptop-installer = lib.caisson.nixos.mkConfiguration {
  excludedDefaultModuleImports = lib: [ lib.caisson.modules.nixos.desktop ];
};
```

caisson matches each module by its registry key and removes it from
the entries named `default` and the additions of the parents. The
module never enters the evaluation of `laptop-installer`, and `laptop`
keeps it. Naming a module the default selection does not hold is not
an error. A module that `extraModuleImports` selects is imported even
when an exclusion names it.

A parent excludes modules for the configurations nested in it with
`caisson.forChildren.excludedDefaultModuleImports.<class>`,
`caisson.forNearestChildren.excludedDefaultModuleImports.<class>`,
and `caisson.forDirectChildren.excludedDefaultModuleImports.<class>`.
Each applies to the configurations that the matching
`extraDefaultModuleImports` option adds modules to.

## Tags

A configuration has a set of tags, strings that name what it is for.
caisson manages them as it manages the module selection. `server-1`
passes `tags = [ "server" ];`, which replaces its default tags. The
structural configuration `workstations` gives every NixOS configuration
nested in it the tag `workstation`:

```nix
caisson.forChildren.extraDefaultTags.nixos = [ "workstation" ];
```

A configuration constructed with `extraTags` adds tags to its default
tags, and one constructed with `excludedDefaultTags` removes tags from
them. A parent removes tags with `excludedDefaultTags` of
`caisson.forChildren`, `caisson.forNearestChildren`, and
`caisson.forDirectChildren`. Each tag option applies to the
configurations that the `extraDefaultModuleImports` option of the
same container adds modules to.

Each configuration records its tags in its declaration, the inputs of
its evaluation. Its parent records the declarations of its children
as `childDeclarations`, so the parent, topside, and the siblings of a
configuration get its tags without evaluating it. `topside tag list`
prints the tags of a configuration's children:

```console
$ topside tag list
{{#include ../../tests/examples/topside/modules-tag-list.txt}}
```
