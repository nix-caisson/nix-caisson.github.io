# Aspects

An aspect is a name with a module per class, in the manner of
[den](https://github.com/denful/den). A NixOS configuration that
selects the aspect gets its NixOS part, and its child home-manager
configurations get its home-manager part. caisson
writes aspects with the lib overlay `denish`. This guide enables it,
writes an aspect and selects it.

The project is
[`examples/aspects`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/aspects)
of the repository of this site, which CI evaluates against the main
branch of caisson. It is a flake. caisson does not require flakes, and
[Without flakes](../getting-started.md#without-flakes) sets up the same
`mkLib` call with npins.

## Enabling `denish`

A composition that lists caisson in `projects` composes caisson's lib
overlay named `default`, and that entry does not import `denish`. The
`mkLib` call names it in `extraLibOverlayImports`, which appends to the
default selection:

```nix
{{#include ../../examples/aspects/flake.nix:18:22}}
```

The library of the composition, and of every configuration nested
in it, then has `lib.caisson.denish.mkAspect`.

## Writing an aspect

The aspect `gaming` is registered as a NixOS module, and its
home-manager part as a home-manager module of the same name:

```
modules/nixos/gaming/default.nix
modules/homeManager/gaming/default.nix
```

`modules/nixos/gaming/default.nix` calls `mkAspect` with the parts by
class:

```nix
{{#include ../../examples/aspects/modules/nixos/gaming/default.nix}}
```

`modules/homeManager/gaming/default.nix` is a home-manager module:

```nix
{{#include ../../examples/aspects/modules/homeManager/gaming/default.nix}}
```

A part of the class `nixos`, `darwin` or `systemManager` is a module.
A part of the class `homeManager` or `hjem` is a module registered in
that class, read through `closure-lib`, since a default selection holds
registered modules.

## Selecting the aspect

The caisson top declares the NixOS configuration `laptop` and appends
the aspect to its selection:

```nix
{{#include ../../examples/aspects/configs/flake-parts/homelab/default.nix}}
```

The laptop gets the NixOS part, and the aspect adds the home-manager
part to the defaults of the home-manager configurations declared inside
it:

```nix
{{#include ../../examples/aspects/configs/nixos/laptop/default.nix}}
```

`alice` takes the default selection of its class, which holds the
home-manager part. topside shows it with the NixOS configuration that
added it and the file of the aspect:

```console
$ topside selections nixosConfigurations.laptop.alice
children.system.x86_64-linux.children.nixos.laptop.children.system.x86_64-linux.children.home-manager.alice  (home-manager)
  moduleImports   default   modules.homeManager."caisson/default" modules.homeManager.nixos-parent modules.homeManager.gaming
  default selection here
    ...
    modules.homeManager.gaming              from children.system.x86_64-linux.children.nixos.laptop   modules/nixos/gaming
  ...
```

`bob` passes `moduleImports`, which replaces the default selection, so
`bob` does not get the home-manager part. It names caisson's modules
for a home-manager configuration declared inside a NixOS
configuration.

## nix-darwin and system-manager

The same call registered as a nix-darwin module, with a `darwin` part,
gives the home-manager and hjem parts to the configurations declared
inside a nix-darwin configuration. Registered as a system-manager
module, with a `systemManager` part, it gives them to the
configurations declared inside a system-manager configuration.

## Aspects of another project

A project that registers aspects is listed in `projects` like any
other, and its consumer composes `denish` as above. The consumer
selects an aspect of the project `acme` as `modules."acme/gaming"`. The
aspect reads its parts through `closure-lib`, so they are the parts
`acme` registers.
