# Aspects

A feature such as gaming often needs settings in more than one tool.
The computer needs NixOS settings, and its user needs home-manager
settings. An aspect is a name with a module for each module system,
in the manner of [den](https://github.com/denful/den). A NixOS
configuration that selects the aspect gets the aspect's NixOS part.
By default, the home-manager configurations declared inside the NixOS
configuration get the aspect's home-manager part. A configuration
declared inside another is nested in it.
[Nested configurations](../concepts/nested-configurations.md)
describes what a configuration gives the configurations nested in it.

This guide writes a `gaming` aspect with a NixOS part and a
home-manager part, and selects it in a laptop's NixOS configuration.
caisson writes aspects with the `denish` library overlay. A library
overlay adds functions to `lib`, as
[Library overlays](../concepts/library-overlays.md) describes.

The example project is
[`examples/aspects`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/aspects)
in the site repository. CI evaluates it against caisson's main
branch. It is a flake.
[Without flakes](../getting-started.md#without-flakes) sets up the
same `mkLib` call with npins.

## Enabling `denish`

A project that lists caisson in `projects` applies caisson's library
overlay named `default`, and that overlay does not import `denish`.
The `mkLib` call names `denish` in `extraLibOverlayImports`, which
adds it to the library overlays named `default`:

```nix
{{#include ../../examples/aspects/flake.nix:19:25}}
```

The project's library, and so the library of every configuration in
the project, then has `lib.caisson.denish.mkAspect`.

## Writing an aspect

A module is registered as `modules/<class>/<name>/default.nix`, where
the class is the module system it is written for, such as `nixos` or
`homeManager`. [Module classes](../concepts/module-classes.md)
describes registering modules. The `gaming` aspect is registered in
the `generic` class. A `generic` module may be imported in a
configuration of any class. The aspect's NixOS part and its
home-manager part are registered under the same name in their
classes:

```
modules/generic/gaming/default.nix
modules/nixos/gaming/default.nix
modules/homeManager/gaming/default.nix
```

`modules/generic/gaming/default.nix` calls `mkAspect` with the parts by
class:

```nix
{{#include ../../examples/aspects/modules/generic/gaming/default.nix}}
```

`modules/nixos/gaming/default.nix` is a NixOS module:

```nix
{{#include ../../examples/aspects/modules/nixos/gaming/default.nix}}
```

`modules/homeManager/gaming/default.nix` is a home-manager module:

```nix
{{#include ../../examples/aspects/modules/homeManager/gaming/default.nix}}
```

Every part is a module registered in its class. The aspect names each
part through `closure-lib`, the library that `mkLib` builds for the
project that registered the aspect
([Closed-over dependencies](../concepts/closed-over-dependencies.md)).
`mkAspect` refuses a part that is not a registered module of its class.
The error names the class.

In a NixOS configuration, the aspect imports its NixOS part. In a
home-manager configuration, it imports its home-manager part.

The aspect reads the configuration class from the `_class` module
argument. Every caisson integration gives the modules it evaluates
its class as `_class`. An evaluation that gives its modules no class
refuses the aspect, and the error names the configuration. A project
may write an integration that calls `lib.evalModules` without
`class`. That integration gives its modules no class.

## Selecting the aspect

The caisson top is the outermost configuration, which caisson
evaluates into the flake's outputs, as
[Getting started](../getting-started.md#the-caisson-top-configsflake-partsmy-project)
shows. It declares the NixOS configuration `laptop` and appends the
aspect to the modules the laptop selects from the `generic` registry:

```nix
{{#include ../../examples/aspects/configs/flake-parts/homelab/default.nix}}
```

[topside](checks-and-topside.md), the command-line tool for a caisson
project, shows the aspect in the selection for the laptop as
`modules.generic.gaming`. The laptop adds defaults for the
configurations declared inside it, and topside lists the aspect file
among them:

```console
$ topside selections nixosConfigurations.laptop
children.system.x86_64-linux.children.nixos.laptop  (nixos)
  moduleImports   appended   modules.nixos."caisson/default" modules.generic.gaming   homelab: configs/flake-parts/homelab/default.nix:6
  ...
  added to the defaults of the configurations declared inside it
    hjem          modules/nixos/default/caisson
    homeManager   modules/nixos/default/caisson
    homeManager   modules/generic/gaming
```

The laptop gets the NixOS part. The aspect adds the home-manager part
to the default selection for the home-manager configurations declared
inside it. The default selection is the set of modules a
configuration imports without listing them, as
[Modules and default selections](modules.md#modules-a-configuration-imports-without-listing-them)
shows:

```nix
{{#include ../../examples/aspects/configs/nixos/laptop/default.nix}}
```

`alice` takes the default home-manager selection, which holds the
home-manager part. topside shows it with the NixOS configuration that
added it and the aspect file:

```console
$ topside selections nixosConfigurations.laptop.alice
children.system.x86_64-linux.children.nixos.laptop.children.system.x86_64-linux.children.home-manager.alice  (home-manager)
  moduleImports   default   modules.homeManager."caisson/default" modules.homeManager."caisson/nixos-parent" modules.homeManager.gaming
  default selection here
    ...
    modules.homeManager.gaming                   from children.system.x86_64-linux.children.nixos.laptop   modules/generic/gaming
  ...
```

`bob` passes `moduleImports`, a list of the modules to import, which
replaces the default selection. `bob` therefore does not get the
home-manager part. Its list names caisson's modules for a
home-manager configuration declared inside a NixOS configuration.

## nix-darwin and system-manager

A nix-darwin configuration or a system-manager configuration selects
the same aspect from the `generic` registry. The aspect gives the
home-manager and hjem parts to the configurations declared inside it.
With a `darwin` part, registered as `modules/darwin/gaming`, the
aspect also gives that part to the nix-darwin configuration. With a
`systemManager` part, registered as `modules/systemManager/gaming`,
it also gives that part to the system-manager configuration.

## Selecting an aspect from another project

A project that registers aspects is listed in `projects` like any
other project, as
[Using another caisson project](other-projects.md) shows. The project
that lists `acme` selects the `gaming` aspect from `acme` as
`modules.generic."acme/gaming"`. The aspect calls
`closure-lib.caisson.denish.mkAspect`, and `closure-lib` is the
`acme` library. `acme` therefore applies `denish` as in
[Enabling `denish`](#enabling-denish). The project that lists `acme`
selects the aspect whether or not it applies `denish`. The aspect
names its parts through `closure-lib`, so they are the parts `acme`
registers.
