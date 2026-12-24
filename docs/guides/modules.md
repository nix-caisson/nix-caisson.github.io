# Modules and default selections

This guide registers modules and shows the ways a configuration gets
them: the default selection, defaults that a configuration adds for
the configurations declared inside it, a selection that replaces the
default, and a selection appended to it.

The project is
[`examples/modules`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/modules)
of the repository of this site, which CI evaluates against the main
branch of caisson. It is a flake. caisson does not require flakes, and
[Without flakes](../getting-started.md#without-flakes) sets up the same
`mkLib` call with npins.

## Registering modules

The `mkLib` call reads `modules/` with the other directories:

```nix
{{#include ../../examples/modules/flake.nix:25:26}}
```

A module is registered as `modules/<class>/<name>/default.nix`, a file
that takes the closure argument set and returns the module. This
project registers modules of the classes `nixos` and `homeManager`:

```
modules/nixos/default/default.nix
modules/nixos/desktop/default.nix
modules/nixos/backup/default.nix
modules/homeManager/default/default.nix
modules/homeManager/dev-tools/default.nix
```

`modules/nixos/default/default.nix`:

```nix
{{#include ../../examples/modules/modules/nixos/default/default.nix}}
```

`modules/nixos/desktop/default.nix`:

```nix
{{#include ../../examples/modules/modules/nixos/desktop/default.nix}}
```

A configuration names a registered module through the library, as
`lib.caisson.modules.<class>.<name>`, or through the argument of a
selection function. The modules of a project listed in `projects`
join the registry under the name of that project: the default NixOS
module of caisson is `modules.nixos."caisson/default"`.

## The default selection

A configuration that passes no `moduleImports` imports the modules of
its class named `default`, from this project and from the projects it
lists. A module named `core` is imported by every configuration of its
class, whatever it selects. [Module classes](../concepts/module-classes.md)
explains `core` and `default`.

## Defaults for the configurations declared inside

The configuration of the caisson top declares a structural
configuration `workstations` and a NixOS configuration `server-1`:

```nix
{{#include ../../examples/modules/configs/flake-parts/homelab/default.nix}}
```

`workstations` groups NixOS configurations and adds to their defaults:

```nix
{{#include ../../examples/modules/configs/structural/workstations/default.nix}}
```

- `caisson.forChildren.extraDefaultModuleImports.<class>` adds modules
  to the defaults of the configurations of that class declared inside,
  at any depth.
- `caisson.forNearestChildren.extraDefaultModuleImports.<class>` adds
  them to the nearest configurations of that class declared inside. A
  configuration of the class declared inside such a configuration does
  not get them.
- `caisson.forDirectChildren` adds them to the configurations declared
  directly inside.

The value is a function of the library of the configuration that
receives the modules. A module of this project is named through
`lib.caisson.modules`.

The laptop declares an installer for itself and a home-manager
configuration:

```nix
{{#include ../../examples/modules/configs/nixos/laptop/default.nix}}
```

The NixOS configurations get these modules:

| NixOS configuration | `caisson/default` | `default` | `desktop` | `backup` |
| --- | --- | --- | --- | --- |
| `laptop` | yes | yes | yes | yes |
| `laptop-installer` | yes | yes | yes | no |
| `server-1` | yes | no | no | no |

`laptop-installer` gets `desktop`, which `workstations` adds at any
depth, and not `backup`, which it adds to the nearest NixOS
configurations. topside shows the selection and where each module
comes from:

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

## Replacing the default selection

`server-1` passes `moduleImports`, a function of the module registry
of its class that returns the modules it imports. The selection
replaces the default, so `server-1` gets `caisson/default` and none of
the modules named `default` of this project. A configuration that
replaces its selection lists `caisson/default` when it needs what that
module provides: the default NixOS module of caisson activates the
home-manager configurations declared inside a NixOS configuration.

## Appending to the default selection

The home-manager configuration of `alice` passes `extraModuleImports`,
which appends to the default selection:

```console
$ topside selections nixosConfigurations.laptop.alice
children.structural.workstations.children.system.x86_64-linux.children.nixos.laptop.children.system.x86_64-linux.children.home-manager.alice  (home-manager)
  moduleImports   appended   modules.homeManager."caisson/default" modules.homeManager.default modules.homeManager.nixos-parent modules.homeManager.dev-tools   configs/nixos/laptop/default.nix:17
  ...
```

The selection holds the default modules of the class, the
`nixos-parent` module that the laptop adds for the home-manager
configurations declared inside it, and `dev-tools`.
