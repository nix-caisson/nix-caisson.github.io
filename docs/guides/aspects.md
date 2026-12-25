# Aspects

An aspect is a name with a module per class, in the manner of
[den](https://github.com/denful/den). Each part is a module registered
in its class, and the aspect ties those modules together. A NixOS
configuration that selects the aspect gets its NixOS part, and its
child home-manager configurations get its home-manager part. caisson
writes aspects with the lib overlay `denish`.

The example project is
[`examples/aspects`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/aspects)
in the repository of this site. CI evaluates it against the main
branch of caisson. It is a flake. caisson does not require flakes, and
[Without flakes](../getting-started.md#without-flakes) sets up the same
`mkLib` call with npins.

## Enabling `denish`

A composition that lists caisson in `projects` composes caisson's lib
overlay named `default`, and that entry does not import `denish`. The
`mkLib` call names it in `extraLibOverlayImports`, which adds it to the
entries named `default`:

```nix
{{#include ../../examples/aspects/flake.nix:18:24}}
```

The library of the composition, and of every configuration nested
in it, then has `lib.caisson.denish.mkAspect`.

## Writing an aspect

The aspect `gaming` is registered in the class `generic`. Its NixOS
part and its home-manager part are registered under the same name in
their classes:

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
part through `closure-lib`, the library of the project that registered
the aspect
([Closed-over dependencies](../concepts/closed-over-dependencies.md)).
`mkAspect` refuses a part that is not a registered module of its class.
The error names the class.

A module of the class `generic` may be imported in a configuration of
any class. In a NixOS configuration, the aspect imports its NixOS
part, and in a home-manager configuration its home-manager part.

The aspect reads the class of the configuration from the `_class`
argument of its modules. The evaluation of every caisson integration
gives its modules the class of the integration as `_class`. An
evaluation that gives its modules no class refuses the aspect, and
the error names the configuration. An integration that a project
writes and that calls `lib.evalModules` without `class` is such an
evaluation.

## Selecting the aspect

The caisson top declares the NixOS configuration `laptop` and appends
the aspect to its selection from the registry of the class `generic`:

```nix
{{#include ../../examples/aspects/configs/flake-parts/homelab/default.nix}}
```

topside shows the aspect in the selection of the laptop as
`modules.generic.gaming`. The laptop adds defaults for the
configurations declared inside it, and topside lists the file of the
aspect among them:

```console
$ topside selections nixosConfigurations.laptop
children.system.x86_64-linux.children.nixos.laptop  (nixos)
  moduleImports   appended   modules.nixos."caisson/default" modules.generic.gaming   configs/flake-parts/homelab/default.nix:6
  ...
  added to the defaults of the configurations declared inside it
    hjem          modules/nixos/default/caisson
    homeManager   modules/nixos/default/caisson
    homeManager   modules/generic/gaming
```

The laptop gets the NixOS part, and the aspect adds the home-manager
part to the
[default selection](modules.md#modules-a-configuration-imports-without-listing-them)
of the home-manager configurations declared inside it:

```nix
{{#include ../../examples/aspects/configs/nixos/laptop/default.nix}}
```

`alice` takes the default selection of its class, which holds the
home-manager part. topside shows it with the NixOS configuration that
added it and the file of the aspect:

```console
$ topside selections nixosConfigurations.laptop.alice
children.system.x86_64-linux.children.nixos.laptop.children.system.x86_64-linux.children.home-manager.alice  (home-manager)
  moduleImports   default   modules.homeManager."caisson/default" modules.homeManager."caisson/nixos-parent" modules.homeManager.gaming
  default selection here
    ...
    modules.homeManager.gaming                   from children.system.x86_64-linux.children.nixos.laptop   modules/generic/gaming
  ...
```

`bob` passes `moduleImports`, which replaces the default selection.
`bob` therefore does not get the home-manager part. It names caisson's modules
for a home-manager configuration declared inside a NixOS
configuration.

## nix-darwin and system-manager

A nix-darwin configuration or a system-manager configuration selects
the same aspect from the registry of the class `generic`. The aspect
gives the home-manager and hjem parts to the configurations declared
inside it. With a `darwin` part, registered as
`modules/darwin/gaming`, the aspect also gives that part to the
nix-darwin configuration. With a `systemManager` part, registered as
`modules/systemManager/gaming`, it also gives that part to the
system-manager configuration.

## Selecting an aspect from another project

A project that registers aspects is listed in `projects` like any
other project. The consumer selects an aspect of the project `acme`
as `modules.generic."acme/gaming"`. The aspect calls
`closure-lib.caisson.denish.mkAspect`, and `closure-lib` is the library
of `acme`. `acme` therefore composes `denish` as in
[Enabling `denish`](#enabling-denish). The consumer selects the aspect
whether or not it composes `denish`. The aspect names its parts through
`closure-lib`, so they are the parts `acme` registers.
