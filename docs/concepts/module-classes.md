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
`mkIntegration`. caisson keeps no other list of classes. When the
integration evaluates a configuration, it gives the modules that class
as the `_class` argument. The directory `generic` holds modules that
any class may import. The name comes from flake-parts, which publishes
those modules without a class. An entry is a directory that holds a
`default.nix`, or a symlink to such a directory. caisson reads a
symlink as what it points to. Any other entry of a directory being
read is listed under its name, and reading it throws an error that
names it. A symlink to a file and a symlink that points to nothing are
such entries. A stray file at the first level, such as
`modules/README.md`, is listed as a class that holds one entry under
the same name. The configuration registry is keyed by integration.
Reading an entry of a group that names no integration, such as
`configs/README.md` or `configs/flake/<name>`, throws too. The check
`registries` of a caisson top reads every entry and lists each entry
that throws. `nix flake check` fails while a directory holds such an
entry. A stray file cannot silently vanish from a registry.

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
`lib.caisson.modules` wraps its module in an outer module and an inner
module. The outer module has the outer key
`modules.<class>.<name>@<project>`, which joins the registry key and
the project that registered the module. The `declaration` events in
the history of a configuration name the registry entry of each module
by this key. The outer module imports the inner module, which imports
the registered module. The inner module has the inner key
`registered.modules.<class>.<name>@<project>`. The `<name>` in it is
the name that the registering project gives the entry, so the inner
key is the same in every registry that holds the entry. The module
system imports modules with the same key once. A registry entry that a
configuration selects twice, from one registry or from two, is
therefore imported once.

The project in the outer and inner keys is the name that the
registering project declares to `mkLib`. A project can also declare no
name. The keys of its entries then carry the name that a flake listing
the project gives it in `projects`. An entry of such a project keeps
the same inner key across flakes only where every flake lists the
project under the same name. For the entries that a flake with no
declared name registers, the project is the empty string.

The project in a key names one project, and `mkLib` refuses a library
in which it would name two projects. Two projects that a flake lists
in `projects` must not key their entries by the same project unless
they are the same project. That holds for two projects that declare
the same name, and for a project that declares no name, listed under
the name that another listed project declares. Two listed projects are
the same project when both have a source and the sources are the same.
The source is the `root` that the project gives to `mkLib`, or the
`outPath` of the project where it gives none. A project that declares
a name and is listed under two names keeps one inner key for each
entry. A configuration that selects such an entry under both names
imports it once. A project that declares no name keys its entries by
the name it is listed under, so `mkLib` refuses it listed under two
names from the same source. The error asks for a `name` in the `mkLib`
of the project, or a single listing. A listed project must not key its
entries by the name of the flake that lists it either, as a flake
named `caisson` that lists caisson would. The error names the projects
and the names they are listed under. A project that a listed project
lists is not checked. It is a dependency of that project. A project of
the same name at another revision is the same project, whose entries
share their inner keys.

A project can export an entry of a project it lists. A project that
lists acme as `acme` and names `acme/motd` in its selector exports that
entry under the name `acme/motd`. A flake that lists both acme and that
project finds the entry under `acme/motd` and under
`<project>/acme/motd`. Under either name, the entry keeps the inner key
of acme, `registered.modules.<class>.motd@acme`. A configuration that
selects the entry under both names therefore imports it once. A
project exports the inner module of each entry it exports. An entry
that a selector exports under another name, as in
`{ motd = modules."acme/motd"; }`, therefore keeps the inner key of
acme too.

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

The exported modules have the closure of the upstream flake applied, so the downstream flake imports them without passing the dependencies of the upstream flake. A module receives the closure in its first argument set, and `closure-lib` there is the library of the upstream flake. In every configuration that imports the module, `closure-lib` has the functions that the library overlays of the upstream flake add.

The `lib` and `pkgs` module arguments belong to the configuration that imports the module. A downstream flake that lists the upstream flake in `projects` composes the library overlays of the upstream flake into its `lib`. A package config of the downstream flake applies the package overlay `default` of the upstream flake by default. A downstream configuration built without caisson has neither. Such a configuration can apply the `overlays` output of the upstream flake to its package set. A module that reads `pkgs.<name>` from a package overlay of the upstream flake then works there. A module that reads `lib.<name>` from a library overlay, the options under `caisson`, or the library under `lib.caisson` works only in an evaluation that caisson makes.

In [Package sets and other projects](../guides/package-sets-and-projects.md), the module `motd` of acme reads `closure-lib.acme.motd` and `pkgs.acme.status`. A NixOS configuration built with `nixosSystem` imports it:

```nix
imports = [ inputs.acme.modules.nixos.motd ];
nixpkgs.overlays = [ inputs.acme.overlays.default ];
```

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
