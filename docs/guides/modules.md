# Modules and default selections

In this example, a homelab flake keeps NixOS and home-manager
modules in `modules/`, and each configuration imports the right modules
without listing them:

- the NixOS configurations `laptop` and `laptop-installer` import the
  project's `default` module, and also `desktop`, because they are
  nested in `workstations`, a structural configuration: one that
  builds nothing and groups other configurations;
- `laptop` also imports `backup`;
- `server-1` picks its modules itself and leaves out the project's
  `default` module;
- alice's home-manager configuration adds `dev-tools` to the modules it
  imports by default.

The project is
[`examples/modules`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/modules),
and CI evaluates it against caisson's main branch. It is a flake, but
caisson works without flakes too:
[Without flakes](../getting-started.md#without-flakes) shows the same
`mkLib` call pinned with npins.
[Configurations and modules](../concepts/configurations-and-modules.md)
explains how a module differs from a configuration.

## Registering modules with caisson

In the `flake.nix` at the project root, the `mkLib` call gives a
`root`. By default, `mkLib` then collects the files in `modules/` and
`configs/` under the root and takes them as `modules` and `configs`:

```nix
{{#include ../../examples/modules/flake.nix}}
```

Each module is a file at `modules/<class>/<name>/default.nix`. The
class is the kind of configuration the module is for: `nixos` for
NixOS, `homeManager` for home-manager.
[Module classes](../concepts/module-classes.md) lists the classes. This
project has these modules:

```
modules/nixos/default/default.nix
modules/nixos/desktop/default.nix
modules/nixos/backup/default.nix
modules/homeManager/default/default.nix
modules/homeManager/dev-tools/default.nix
```

Like a configuration file, a module file is a function that takes the
arguments caisson passes (`closure-lib`, `mkModule`) and returns the
module:

```nix
{ closure-lib, mkModule, ... }:
{ config, lib, pkgs, ... }:
{
  # NixOS options go here.
}
```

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
argument and name modules the same way. Modules from a project listed
in `projects` get the project's name as a prefix, so caisson's
default NixOS module is `lib.caisson.modules.nixos."caisson/default"`.

## Modules a configuration imports without listing them

A configuration imports some registered modules without listing them.
When it passes no `moduleImports` to `mkConfiguration`, it imports the
modules named `default` in its class, from this project and from each
project in `projects`. It also imports modules that a configuration
above it adds for it. caisson calls these modules the default
selection. For a NixOS configuration in this project, the modules
named `default` are this project's `modules/nixos/default` and
caisson's `caisson/default`. A module named `core` is imported by
every configuration in its class, even by a configuration that passes
`moduleImports`.
[Module classes](../concepts/module-classes.md) explains `core` and
`default`.

## Adding modules to the configurations nested in a parent

The project's
[caisson top](../getting-started.md#the-caisson-top-configsflake-partsmy-project)
is `configs/flake-parts/homelab/default.nix`. It declares a structural
configuration `workstations`, which groups other configurations, and
the NixOS configuration `server-1`:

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
  modules to the configurations that the configuration declares
  directly.

The value is a function, and caisson calls it with the library of
each configuration that receives the modules. The function names a
module from this project as `lib.caisson.modules.<class>.<name>`.
[Nested configurations](../concepts/nested-configurations.md#adding-modules-to-the-configurations-nested-in-a-parent)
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

`topside selections` shows the modules a configuration imports and
where each module comes from. For `laptop-installer`, `desktop` comes
from `workstations`:

```console
$ topside selections nixosConfigurations.laptop.laptop-installer
children.structural.workstations.children.system.x86_64-linux.children.nixos.laptop.children.system.x86_64-linux.children.nixos.laptop-installer  (nixos)
  moduleImports   default   modules.nixos."caisson/default" modules.nixos.default modules.nixos.desktop
  default selection here
    modules.nixos."caisson/default"   the registry entry named default
    modules.nixos.default             the registry entry named default
    modules.nixos.desktop             from children.structural.workstations   configs/structural/workstations
  ...
```

## Choosing exactly which modules a configuration imports

`server-1` passes `moduleImports`, a function that receives the lib
and returns the modules to import. It reads them from the registered
NixOS modules in `lib.caisson.modules.nixos`:

```nix
moduleImports = lib: [ lib.caisson.modules.nixos."caisson/default" ];
```

The list replaces the modules `server-1` would import by default, so
`server-1` imports `caisson/default` and leaves out this project's
`default` module. A configuration that passes `moduleImports` keeps
`caisson/default` in the list when it needs what that module does. In
a NixOS configuration, `caisson/default` activates the home-manager
configurations that the NixOS configuration declares.

## Importing more modules on top of the defaults

Alice's home-manager configuration passes `extraModuleImports`
instead:

```nix
extraModuleImports = lib: [ lib.caisson.modules.homeManager.dev-tools ];
```

The list comes after the modules alice's configuration imports by
default, which stay:

```console
$ topside selections nixosConfigurations.laptop.alice
children.structural.workstations.children.system.x86_64-linux.children.nixos.laptop.children.system.x86_64-linux.children.home-manager.alice  (home-manager)
  moduleImports   appended   modules.homeManager."caisson/default" modules.homeManager.default modules.homeManager."caisson/nixos-parent" modules.homeManager.dev-tools   homelab: configs/nixos/laptop/default.nix:18
  ...
```

Alice's configuration imports caisson's `caisson/default` and
`caisson/nixos-parent`, and this project's `default` and `dev-tools`.
The laptop's NixOS configuration adds `caisson/nixos-parent` to the
modules that the home-manager configurations nested in it import by
default.
