# Configurations and modules

A flake that builds NixOS machines calls `nixosSystem` once for each
machine and lists the modules that machine imports. Settings that two
machines share move into a module, and each call lists that module. A
caisson project keeps the per-machine settings and the shared settings
in two kinds of file.

A configuration is one evaluation of a module system: one NixOS
system, one home-manager user environment, or the flake outputs. An
integration is the part of caisson that evaluates one kind of
configuration. `lib.caisson.nixos` evaluates NixOS configurations, and
`lib.caisson.home-manager` evaluates home-manager configurations.
[Choosing an integration](../guides/integrations.md) lists the
integrations. A module is a set of settings that configurations
import. Nothing evaluates a module by itself.

By default, a configuration file sits in `configs/`, and a module file
sits in `modules/`. The two files look alike, and the difference is in
how caisson uses each one.

The files below come from
[`examples/modules`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/modules)
in this site's repository, the example project for
[Modules and default selections](../guides/modules.md). The site's CI
evaluates that example against caisson's main branch.

## A configuration file and a module file look alike

`configs/nixos/laptop/default.nix` is the laptop's configuration:

```nix
{{#include ../../examples/modules/configs/nixos/laptop/default.nix}}
```

`modules/nixos/desktop/default.nix` is a module:

```nix
{{#include ../../examples/modules/modules/nixos/desktop/default.nix}}
```

Both files are NixOS modules. Each takes two argument sets. The first
is the closure, which caisson passes to every file a project
registers. The second holds the arguments that the NixOS module system
passes to any module.
[Closed-over dependencies](closed-over-dependencies.md) describes the
closure.

`mkLib`'s default conventions read `configs/` and `modules/` into
registries.
`lib.caisson.configs` holds the configurations, and
`lib.caisson.modules` holds the modules.

## A configuration exists when a module declares it

A configuration exists when a module declares it. The outermost
configuration is the caisson top, the configuration that `flake.nix`
evaluates. In `examples/modules`, the caisson top,
`configs/flake-parts/homelab/default.nix`, declares the NixOS
configuration `server-1`:

```nix
{{#include ../../examples/modules/configs/flake-parts/homelab/default.nix}}
```

`caisson.nixos.configurations.server-1` gives the configuration its
name, `server-1`. The NixOS integration then looks for
`configs/nixos/server-1/default.nix`, the file registered for the
`nixos` integration under that name. It evaluates that file as the
module for `server-1`.

A configuration that the caisson top declares can declare more
configurations in turn. The caisson top above also declares the
configuration `workstations`, which declares the laptop's NixOS
configuration as `caisson.nixos.configurations.laptop`
([Which modules a configuration evaluates, in order](#which-modules-a-configuration-evaluates-in-order)
shows that file). The NixOS integration finds the laptop's file,
`configs/nixos/laptop/default.nix`, under the name `laptop`. The
laptop's configuration declares an installer and a home-manager
configuration. [Nested configurations](nested-configurations.md)
describes what a configuration gives the configurations declared in
its modules.

A file in `configs/` that no module declares a configuration for is
evaluated by nothing. A configuration that takes a file registered
under another name passes it as `configModule`.
`lib.caisson.nixos.mkConfigurations { }` declares a configuration for
each file registered for the integration, each under its file name.

## A module is registered by class and imported by configurations

A module is registered as `modules/<class>/<name>/default.nix`. The
class is the module system the module is written for: `nixos` for
NixOS, `homeManager` for home-manager, and `flake` for flake-parts.
The desktop module above is `lib.caisson.modules.nixos.desktop`.

Any number of configurations can import the same module. A project
exports its modules by default. Another project that lists it in
`projects` on `mkLib` can then import them, under the exporting
project's name. `lib.caisson.modules.nixos."acme/motd"` is the `motd`
module from the `acme` project
([Using another caisson project](../guides/other-projects.md)).

Configurations stay in the project that registers them. By default, a
project exports its modules, library overlays, and package overlays,
and a project that lists it gets those. The listing project gets none
of the exporting project's configurations.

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
   in it. The outer configuration can add modules to the defaults of
   the configurations nested in it
   ([Nested configurations](nested-configurations.md#adding-modules-to-the-configurations-nested-in-a-parent)).
   With `moduleImports`, the selection is what `moduleImports` returns.
   `extraModuleImports` appends to whichever it is.
3. The configuration file.

In `examples/modules`, the laptop is nested in a structural
configuration named `workstations`. A structural configuration
evaluates no tool's modules. It groups configurations, and it can add
modules to their defaults. `configs/structural/workstations/default.nix`
declares the laptop and adds the `desktop` and `backup` modules:

```nix
{{#include ../../examples/modules/configs/structural/workstations/default.nix}}
```

`topside selections` prints the module selection for a configuration.
The laptop passes no `moduleImports`, so it gets the modules named
`default`, from caisson and from this project. It also gets the
`desktop` and `backup` modules, which `workstations` adds:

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
  moduleImports   reset   modules.nixos."caisson/default"   homelab: configs/flake-parts/homelab/default.nix:12
  ...
```

So `modules/nixos/default/default.nix` sets `time.timeZone` on the
laptop and not on `server-1`.
[Modules and default selections](../guides/modules.md) shows each way
of selecting.

## When a setting belongs in a module instead of a configuration

A setting goes in the configuration file when it describes that
computer, user, or deployment alone, such as the laptop's file
systems or alice's account on it. A setting moves into a module when
a second configuration needs it, or when another project should get
it.

`services.openssh.enable` in `examples/modules` is such a setting.
The laptop and `server-1` would each run SSH, so it lives in
`modules/nixos/default/default.nix` and not in each configuration
file:

```nix
{{#include ../../examples/modules/modules/nixos/default/default.nix}}
```

As a module named `default`, it is imported by every NixOS
configuration in the project that selects nothing itself. A module
with any other name is imported by the configurations that select it.

## Why configurations are grouped by integration

Modules are grouped by class, and configurations are grouped by
integration, because integrations can share a class. `nixos` and
`nixos-minimal` evaluate NixOS modules, so a module of the `nixos`
class works in a configuration of either. A configuration file
written for `nixos-minimal` declares options that the full NixOS
module collection already declares, so it is not a configuration for
`nixos`. It is kept in `configs/nixos-minimal/`, and only
`nixos-minimal` finds it there.
