# Configurations and modules

In a caisson project, caisson expects you to keep the NixOS,
home-manager, and flake-parts modules in `configs/` and `modules/`. A file in `configs/` is a configuration,
and a file in `modules/` is a module. The files look alike, and the
difference is in how caisson uses each one.

The files below come from
[`examples/modules`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/modules)
in this site's repository, the example project for
[Modules and default selections](../guides/modules.md). The site's CI
evaluates that example against caisson's main branch.

## A configuration file and a module file look alike

`configs/nixos/laptop/default.nix` is the laptop configuration:

```nix
{{#include ../../examples/modules/configs/nixos/laptop/default.nix}}
```

`modules/nixos/desktop/default.nix` is a module:

```nix
{{#include ../../examples/modules/modules/nixos/desktop/default.nix}}
```

The configuration and the module are NixOS modules. Each takes an
argument set from caisson, then the argument set the NixOS module
system passes to any module. The argument set from caisson
is what caisson calls the closure: the attribute set caisson passes to
each file a project registers with a constructor such as `mkModule`,
holding that project's library and pins. The word is caisson's term
for this argument set, not a Nix store closure.
[Closed-over dependencies](closed-over-dependencies.md) describes it.

In this example, `mkLib` collects the files in `configs/` and
`modules/` into registries. A registry is an attribute set of the
files a project registered, taken from the directory of the same
name: `lib.caisson.modules` holds the modules, and
`lib.caisson.configs` holds the configurations.

## A module is registered by class and imported by configurations

A module is registered as `modules/<class>/<name>/default.nix`. The
class is the module system the module is written for: `nixos` for
NixOS, `homeManager` for home-manager, and `flake` for flake-parts. The
desktop module above is `lib.caisson.modules.nixos.desktop`.

A module configures nothing by itself. A configuration can import it,
and any number of configurations can import the same module. By
default, a project exports its modules, so a project that lists it in
`projects` on `mkLib` can import them too, under the project's name:
`lib.caisson.modules.nixos."acme/motd"` is the `motd` module from the
`acme` project
([Using another caisson project and declaring package configs](../guides/package-sets-and-projects.md)).

## A configuration exists when a module declares it

An integration is the part of caisson that evaluates a kind of
configuration: `lib.caisson.nixos` evaluates NixOS configurations, and
`lib.caisson.home-manager` evaluates home-manager configurations.
[Choosing an integration](../guides/integrations.md) lists them.

A configuration is an evaluation of a module system by an integration,
and its result is a NixOS system, a home-manager activation package, or
whatever the integration builds. A configuration exists when a module
declares it. The outermost configuration in a project is its caisson
top, the configuration that `flake.nix` evaluates
([The caisson top is the outermost configuration](#the-caisson-top-is-the-outermost-configuration)
below). In `examples/modules`, the caisson top,
`configs/flake-parts/homelab/default.nix`, declares the NixOS
configuration `server-1`:

```nix
{{#include ../../examples/modules/configs/flake-parts/homelab/default.nix}}
```

`caisson.nixos.configurations.server-1` gives the configuration its
name, `server-1`. The NixOS integration then looks for
`configs/nixos/server-1/default.nix`, the file registered for the
`nixos` integration under that name, and evaluates it as the module
for `server-1`. The laptop's NixOS configuration is named `laptop`
because `workstations`, a configuration the caisson top above declares,
declares it at `caisson.nixos.configurations.laptop`
([Which modules a configuration evaluates, in order](#which-modules-a-configuration-evaluates-in-order) shows that
file). The NixOS integration finds
its file, `configs/nixos/laptop/default.nix`, under that name.

A file in `configs/` that no module declares a configuration for is
evaluated by nothing. A configuration that takes another file passes it
as `configModule`. `lib.caisson.nixos.mkConfigurations { }` declares a
configuration for each file registered for the integration, each under
its file name.

Configurations stay in the project that registers them. By default, a
project exports its modules, library overlays, and package overlays,
and a project that lists it in `projects` gets those. The project that
lists it gets none of its configurations.

## Which modules a configuration evaluates, in order

The integration hands the module system a list of modules, in this
order:

1. Every module of the class named `core`: caisson's `core` for the
   class, and the `core` from each project in `projects` on `mkLib`.
   A configuration cannot leave them out.
2. The selection. Without `moduleImports`, the selection is every
   module of the class named `default`, followed by the modules that
   the configurations above this configuration add to its defaults. A
   configuration declared in another configuration's module is nested
   in it, and the outer configuration can add modules to the
   defaults of the configurations nested in it
   ([Nested configurations](nested-configurations.md#adding-modules-to-the-configurations-nested-in-a-parent)).
   With `moduleImports`, the selection is what `moduleImports` returns.
   `extraModuleImports` appends to whichever it is.
3. The configuration file.

In `examples/modules`, the laptop is nested in a structural
configuration named `workstations`. A structural configuration evaluates
no tool's modules: it groups configurations, and it can add modules to
their defaults. `configs/structural/workstations/default.nix` declares
the laptop and adds the `desktop` and `backup` modules:

```nix
{{#include ../../examples/modules/configs/structural/workstations/default.nix}}
```

[topside](https://github.com/nix-caisson/topside) is the command-line
tool that prints what a caisson project composed. `topside selections`
prints the module selection for a configuration. The laptop passes no
`moduleImports`, so it gets the modules named `default`, from caisson
and from this project, and the `desktop` and `backup` modules, which
`workstations` adds:

```console
$ topside selections nixosConfigurations.laptop
children.structural.workstations.children.system.x86_64-linux.children.nixos.laptop  (nixos)
  moduleImports   default   modules.nixos."caisson/default" modules.nixos.default modules.nixos.desktop modules.nixos.backup
  default selection here
    modules.nixos."caisson/default"   the registry entry named default
    modules.nixos.default             the registry entry named default
    modules.nixos.desktop             from children.structural.workstations   configs/structural/workstations
    modules.nixos.backup              from children.structural.workstations   configs/structural/workstations
  ...
```

`server-1` passes `moduleImports`, which replaces the selection with
caisson's default NixOS module alone:

```console
$ topside selections nixosConfigurations.server-1
children.system.x86_64-linux.children.nixos.server-1  (nixos)
  moduleImports   reset   modules.nixos."caisson/default"   configs/flake-parts/homelab/default.nix:12
  ...
```

So `modules/nixos/default/default.nix` sets `time.timeZone` on the
laptop and not on `server-1`.
[Modules and default selections](../guides/modules.md) shows each way
of selecting.

## Why configurations are grouped by integration

Modules are grouped by class, and configurations by integration,
because integrations can share a class. `nixos` and `nixos-minimal`
evaluate NixOS modules, so a module of the `nixos` class works in
a configuration of either. A configuration file written for
`nixos-minimal` declares options that the full NixOS module collection
already declares, so it is not a configuration for `nixos`. It is kept
in `configs/nixos-minimal/`, and only `nixos-minimal` finds it there.

## When a setting belongs in a module instead of a configuration

A setting goes in the configuration file when it describes that
computer, user, or deployment alone: the laptop's file systems, or
alice's account on it. A setting moves into a module when a second
configuration needs it, or when another project should get it.

`services.openssh.enable` in `examples/modules` is such a setting.
The laptop and `server-1` would each run SSH, so it lives in
`modules/nixos/default/default.nix` and not in each configuration
file:

```nix
{{#include ../../examples/modules/modules/nixos/default/default.nix}}
```

As a module named `default`, it is imported by every NixOS
configuration in the project that selects nothing itself. A module with
any other name is imported by the configurations that select it.

## The caisson top is the outermost configuration

The [caisson top](../getting-started.md#the-caisson-top-configsflake-partsmy-project)
is the outermost configuration in a project. `mkTopConfiguration` in
`flake.nix` evaluates it, and by default finds its file under the name
the project gives `mkLib`: `configs/flake-parts/homelab/default.nix`
for the `homelab` project. It is a configuration like the others, and
its modules can declare configurations. A configuration it declares can
declare more configurations in turn: the laptop above declares an
installer and a home-manager configuration.
[Nested configurations](nested-configurations.md) describes what a
configuration gives the configurations declared in its modules, and how
the configuration and those configurations use each other's settings.
