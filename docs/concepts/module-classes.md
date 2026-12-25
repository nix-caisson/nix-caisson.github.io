# Module Classes

## Overview

A module class is the kind of configuration a module is written for, such as `nixos`, `homeManager`, or `flake` for flake-parts. caisson files each module under its class, and the class decides where the module is published:

- A registered module is the entry `modules.<class>.<name>` of the registry.
- An exported module is published as `flake.modules.<class>.<name>`.

flake-parts already has the `flake.modules` output, which publishes modules under any class name. caisson adds the closure to each registered module, as [Closed-over Dependencies](./closed-over-dependencies.md) describes.

## Registering a module

A flake laid out as `modules/<class>/<name>/default.nix` registers its
modules by naming the directory. `lib.caisson.mkModules` reads the
directory into the registration, keyed by class. It reads
`configs/<integration>/<name>` the same way, keyed by integration.
nixos and nixos-minimal share the class `nixos`, and a configuration
written for nixos is not a configuration for nixos-minimal, or the
other way round.
[Configurations and modules](configurations-and-modules.md) describes
how a configuration and a module differ.

```nix
modules = lib: lib.caisson.mkModules ./modules;
configs = lib: lib.caisson.mkModules ./configs;
```

`lib.caisson.conventions` gives these registrations for the
conventional directories under a root (see
[`conventions`](../reference/lib.md#conventions)).

The first directory level is the class, whatever its name. Each entry
is registered with `lib.caisson.mkModule`, with the name of that
directory as the class. The integration that evaluates a class names
the class in its declaration, in the `class` argument of
`mkIntegration`. caisson keeps no other list of classes. The
directory `generic` holds modules that any class may import. The name
comes from flake-parts, which publishes those modules without a class.
An entry is a directory that holds a `default.nix`, or a symlink to
such a directory. Anything else in a directory being read is an error,
so a stray file cannot silently vanish from a registry.

A flake with another layout writes the registration by hand. It applies
the `mkModule` of the integration that evaluates the class to the path
of the module:

```nix
modules = lib: {
  flake.default =
    lib.caisson.flake-parts.mkModule ./modules/flake/default;
  nixos.my-service =
    lib.caisson.nixos.mkModule ./modules/nixos/my-service;
  homeManager.shell =
    lib.caisson.home-manager.mkModule ./modules/home-manager/shell;
  hardware.tpmFacts =
    lib.caisson.mkModule "hardware" ./modules/hardware/tpmFacts;
};
```

The `mkModule` of each integration is `lib.caisson.mkModule` with the
class of that integration filled in:

```nix
mkModule = class: freeformModule: ...
```

For a class that no integration evaluates, such as `hardware` above,
the class is passed as a string.

## Core and default

The entry names `core` and `default` have a meaning in each class, for
caisson and for each other project that a composition lists:

- `core` is the framework module of the class. An integration imports
  each entry named `core` (`core`, `<project>/core`) into each
  evaluation of its class, before the modules that the configuration
  selects. Register a `core` only for a module that the class cannot
  work without. The core module of caisson declares the `caisson.*`
  options of each evaluation result, such as the manifest, the
  registry selectors, and `caisson.exports`.
- `default` is what a configuration gets when it selects nothing. When
  a configuration passes no `moduleImports`, each entry named
  `default` (`default`, `<project>/default`) applies. A configuration
  that selects modules by name gets the list it names in place of the
  default. The `default` of caisson for the `flake` class holds the
  module of the nixpkgs integration.

The core module of caisson is the `generic` entry `caisson`. Each
class has a `core` entry that imports it, such as `modules/nixos/core`.
So every evaluation of the class has the core module, whatever the
configuration selects. `modules/flake/core` also adds the flake
mechanics.

The `mkModule` of a class passes the closure
(`{ closure-lib, mkModule, ... }`) as the first argument of the
module file. The `mkModule` in the closure belongs to the same class,
so a module that registers further modules registers them in that
class.

## Registration APIs

The registry, keyed by class, is in the manifest of the library, and
`lib.caisson.modules` reads it from there. Each entry of
`lib.caisson.modules` wraps its module in two modules, one inside the
other. The outer module has the outer key
`modules.<class>.<name>@<project>`: the registry key and the project
that registered the module. The history of a configuration names the
registry entry of each of its modules by this key, in its
`declaration` events. The outer module imports the inner module, which
imports the registered module. The inner module has the inner key
`registered.modules.<class>.<name>@<project>`. Its name is the name of
the entry in the registry of the project that registered the module,
so the inner key is the same in every registry that holds the entry.
The module system imports modules with the same key once, so a
registry entry that a configuration selects twice, from one registry
or from two, is imported once.

The project in both keys is the name that the registering project
declares to `mkLib`. For a project that declares no name, it is the
name that a flake listing the project gives it in `projects`. The
entries of such a project keep one inner key only where every flake
lists the project under the same name. For an entry that a flake
registers itself when the flake declares no name, the project is the
empty string.

A project can export an entry of a project it lists. A project that
lists acme as `acme` and names `acme/motd` in its selector exports that
entry under the name `acme/motd`. A flake that lists both acme and that
project reads the entry as `acme/motd` and as `<project>/acme/motd`.
Both keep the inner key of acme,
`registered.modules.<class>.motd@acme`, so a configuration that selects
the entry both ways imports it once. A project exports the inner
module of each entry it exports, so an entry that a selector exports
under another name, as in `{ motd = modules."acme/motd"; }`, keeps the
inner key of acme too.

Modules are added to the registry in these ways:

- **Local registration.** The `modules` argument of `mkLib` is a
  function that receives the composed `lib` and returns the
  registration, keyed by class. `lib.caisson.mkModules` derives that
  registration from the conventional layout, and helpers such as
  `lib.caisson.flake-parts.mkModule` build entries by hand. This is
  how a flake registers the modules it defines.
- **Projects.** The `projects` argument of `mkLib` is a function
  that returns projects by name, such as `my-dep` in
  `projects = dependencies: { inherit (dependencies) my-dep; }`.
  Each project adds the modules that it exports to the registry.
  They are registered as
  `<project>/<name>` in each class, and the overlays of the project
  are added to the overlay registry the same way. A configuration
  selects each entry by name. A local registration beats a project
  entry of the same name.

Each composition has a registry, keyed by class. The names in a class
are flat: the entries of a project start with its name
(`my-flake/my-service`), and short names are for the registrations in
the `mkLib` call itself. The local registrations apply last, so a
local entry wins over a project entry of the same name.

Use class `flake` for flake-parts modules and other class keys for other module systems. Each integration of caisson names its class in its declaration. The integrations are `caisson.nixos`, `caisson.nixos-test`, `caisson.nix-unit`, `caisson.nix-darwin`, `caisson.home-manager`, `caisson.hjem`, `caisson.terranix`, `caisson.caisson-colmena`, `caisson.colmena`, `caisson.caisson-nixops4-composite`, `caisson.caisson-nixops4-resource`, `caisson.nixops4`, `caisson.caisson-disko`, `caisson.disko`, `caisson.caisson-facter`, `caisson.caisson-microvm`, `caisson.microvm`, `caisson.system-manager`, `caisson.treefmt-nix`, `caisson.nvf`, `caisson.nixvim`, `caisson.nemacs`, `caisson.nix-topology`, `caisson.kubenix`, `caisson.nixidy`, and `caisson.nixpkgs`. Some of their classes:

- The class of caisson-colmena is `caisson-colmena`, and the class of caisson-disko is `caisson-disko`.
- The classes of the native NixOps4 integrations have the names of the integrations. The class of the `nixops4` integration is the NixOps4 class `nixops4Component`.
- The classes of `nixos-test`, `nix-unit`, `nemacs`, and `caisson-microvm` are `nixosTest`, `nixUnit`, `nemacs`, and `caisson-microvm`.
- The nodes of a colmena configuration, what a NixOps4 resource deploys, what a disko configuration lays out disks for, the guests of a caisson-microvm configuration, and the configurations of `caisson.microvm` are NixOS configurations.

The [library reference](../reference/lib.md) describes each integration.

## Consuming Exported Modules

A downstream flake can import modules published under any class via the upstream flake's `modules` output:

```nix
# In a downstream NixOS configuration:
imports = [ inputs.my-upstream.modules.nixos.myModule ];

# In a downstream home-manager configuration:
imports = [ inputs.my-upstream.modules.homeManager.myModule ];
```

The closure of the upstream flake is already applied to the exported modules, so the downstream flake imports them without passing the dependencies of the upstream flake.

## Export Controls

Per-class export controls live under:

- `caisson.modules.<class>.export.enabled`
- `caisson.modules.<class>.exported`

The exported modules are in the manifest. `mkLib` reads them from
there for each entry of `projects`.

The exported modules are also published under
`flake.modules.<class>.<name>`, for an import by hand.
`caisson.flakeOutputs.modules` selects which exported modules that
output holds, and it defaults to every exported module. A module
that only works inside an evaluation that caisson makes can be
exported and left out of the output:

```nix
caisson.flakeOutputs.modules = modules: modules // {
  nixos = removeAttrs modules.nixos [ "needs-caisson" ];
};
```

For flake-parts compatibility, `flake.flakeModules` is a copy of
`flake.modules.flake`. The `flake` class always exports a `default`
entry, which is an empty module unless the selection provides it, so
`flakeModules.default` exists for consumers that import it by
convention.

## Relationship to flake-parts

The `flake.modules` output is provided by flake-parts' `modules` extra module. When caisson publishes exported modules as `flake.modules.<class>.<name>`, flake-parts stamps each module with `_class` and `_file` metadata. This means exported modules carry their class identity and source location, which module systems can use for diagnostics and class-checking (e.g., preventing a `nixos` module from being accidentally imported into a `homeManager` evaluation).
