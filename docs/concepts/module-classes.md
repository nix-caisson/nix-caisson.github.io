# Module Classes

A NixOS module sets NixOS options, and a home-manager module sets
home-manager options. Imported into the wrong kind of configuration, a
module fails on options that do not exist there. A flake that
publishes modules for several module systems has to say which module
is for which system. flake-parts does this with its `flake.modules`
output, which publishes modules under a class name, such as
`flake.modules.nixos.<name>`.

A module class is the name of the module system that a module is
written for, such as `nixos`, `homeManager`, or `flake` for
flake-parts. It is the first directory level under `modules/` and the
key of the module registry. caisson registers
each module under its class, and the class decides where the module
is published:

- A registered module is the `modules.<class>.<name>` registry entry.
- An exported module is published as `flake.modules.<class>.<name>`.

Where caisson takes modules for one class, such as
`caisson.forChildren.extraDefaultModuleImports.<class>`, it refuses a
registered module of another class. caisson also applies the closure
to each registered module, as
[Closed-over Dependencies](./closed-over-dependencies.md) describes.

## Registering a module

A flake laid out as `modules/<class>/<name>/default.nix` registers its
modules by naming the directory. `lib.caisson.mkModules` registers
each module in the directory, keyed by class. It registers the
configurations in `configs/<integration>/<name>` the same way, keyed
by integration.
nixos and nixos-minimal share the `nixos` class, and a configuration
written for nixos is not a configuration for nixos-minimal, or the
other way round.
[Configurations and modules](configurations-and-modules.md) describes
how a configuration and a module differ.

```nix
modules = lib: lib.caisson.mkModules ./modules;
configs = lib: lib.caisson.mkModules ./configs;
```

`lib.caisson.conventions` gives these registrations for the
conventional directories under a root. By default,
`lib.caisson.mkLib` takes it in a call that gives a root (see
[`conventions`](../reference/lib-caisson.md#lib.caisson.conventions)).

The first directory level of `modules` is the class, whatever its
name. Each entry is registered with `lib.caisson.mkModule`, with the
directory name as the registry key. Under `modules` the key is the
class, and under `configs` it is the integration. The integration
that evaluates a class names the class in its declaration, in the
`class` argument to `mkIntegration`. caisson keeps no other list of
classes. When the integration evaluates a configuration, it gives the
modules that class as the `_class` argument. The `generic` directory
holds modules that any class may import. The name comes from
flake-parts, which publishes those modules without a class.

A flake with another layout writes the registration by hand. It
applies the `mkModule` from the integration that evaluates the class
to the module path:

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

In each integration, `mkModule` is `lib.caisson.mkModule` with the
class that the integration evaluates filled in:

```nix
mkModule = registryKey: freeformModule: ...
```

For a class that no integration evaluates, such as `hardware` above,
the class is passed as a string. The `mkModule` in the closure is
bound to the same registry key, so a module that registers further
modules registers them under that key.

## Core and default

The entry names `core` and `default` have a meaning in each class, for
caisson and for each other project that a composition lists:

- `core` is the framework module for the class. An integration imports
  each entry named `core` (`core`, `<project>/core`) into each
  evaluation of its class, before the modules that the configuration
  selects. Register a `core` only for a module that the class cannot
  work without. caisson's core module declares the `caisson.*` options,
  such as the manifest, the registry selectors, and `caisson.exports`,
  in each evaluation result other than a package config.
- `default` is what a configuration gets when it selects nothing. When
  a configuration passes no `moduleImports`, each entry named
  `default` (`default`, `<project>/default`) applies. A configuration
  that selects modules by name gets the list it names in place of the
  default. caisson's `default` for the `flake` class holds the module
  for the nixpkgs integration.

`<project>` is a project the composition lists in `projects`. A listed
project that re-exports the `default` of a project it lists
contributes `<project>/<other>/default`. That entry is not named
`default` in the composition. It applies when a selection names it or
an applied entry imports it. Library overlays, modules, and package
overlays follow the same rule, and `lib.caisson.namedKeys` gives
its keys.

caisson's core module is the `caisson` entry in `generic`. Most
classes have a `core` entry that imports it, such as
`modules/nixos/core`. A class without one gets it from
`lib.caisson.integrations.frameworkModules`, which an integration
applies to each evaluation of its class. So every evaluation other
than a package config has the core module, whatever the configuration
selects. The nixpkgs integration does not apply `frameworkModules`,
so a package config, of the class `nixpkgsConfig`, has only the
`caisson.nixpkgs` options.
`modules/flake/core` also adds the flake mechanics.

## Adding modules from other projects

Modules are added to the registry in these ways:

- **Local registration.** The `modules` argument to `mkLib` is a
  function that receives the composed `lib` and returns the
  registration, keyed by class. `lib.caisson.mkModules` derives that
  registration from the conventional layout, and helpers such as
  `lib.caisson.flake-parts.mkModule` build entries by hand. This is
  how a flake registers the modules it defines.
- **Projects.** The `projects` argument to `mkLib` is a function that
  returns projects by name, such as `caisson` and `my-dep` in
  `projects = dependencies: { inherit (dependencies) caisson my-dep; }`.
  `lib.caisson.mkLib` lists caisson alone where a call leaves
  `projects` out. A `projects` that a call gives replaces that
  default, so such a call lists caisson in it too.
  Each project adds the modules that it exports to the registry.
  They are registered as `<project>/<name>` in each class, and the
  project's overlays are added to the overlay registry the same way.
  A configuration selects each entry by name. A local registration
  beats a project entry of the same name.

Each composition has a registry, keyed by class. The names in a class
are flat. The entries from a project start with its name
(`my-flake/my-service`), and short names are for the registrations in
the `mkLib` call itself. The local registrations apply last, so a
local entry wins over a project entry of the same name.

## Consuming exported modules

A downstream flake can import modules published under any class via
the upstream flake's `modules` output:

```nix
# In a downstream NixOS configuration:
imports = [ inputs.my-upstream.modules.nixos.myModule ];

# In a downstream home-manager configuration:
imports = [ inputs.my-upstream.modules.homeManager.myModule ];
```

The exported modules have the upstream flake's closure applied, so the
downstream flake imports them without passing the upstream
dependencies. A module receives the closure in its first argument set,
and `closure-lib` there is the upstream library. In every
configuration that imports the module, `closure-lib` has the functions
that the upstream library overlays add.

The `lib` and `pkgs` module arguments belong to the configuration that
imports the module. A downstream flake that lists the upstream flake
in `projects` composes the upstream library overlays into its `lib`. A
downstream package config applies the upstream `default` package
overlay by default. A downstream configuration built without caisson
has neither. Such a configuration can apply the upstream `overlays`
output to its package set. A module that uses `pkgs.<name>` from an
upstream package overlay then works there. A module that uses
`lib.<name>` from a library overlay, the options under `caisson`, or
the library under `lib.caisson` works only in an evaluation that
caisson makes.

In [Using another caisson project](../guides/other-projects.md),
acme's `motd` module uses `closure-lib.acme.motd` and
`pkgs.acme.status`. A NixOS configuration built with `nixosSystem`
imports it:

```nix
imports = [ inputs.acme.modules.nixos.motd ];
nixpkgs.overlays = [ inputs.acme.overlays.default ];
```

## Export controls

Per-class export controls live under:

- `caisson.modules.<class>.export.enabled`
- `caisson.modules.<class>.exported`

The exported modules are in the manifest. `mkLib` takes them from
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

The `modules` extra module of flake-parts provides the
`flake.modules` output. When caisson publishes exported modules as
`flake.modules.<class>.<name>`, flake-parts stamps each module with
`_class` and `_file` metadata. The exported modules therefore carry
their class and source location. A module system can use them for
diagnostics and class checks, such as refusing a `nixos` module
imported into a `homeManager` evaluation.

## Registry keys

The registry, keyed by class, is in the library manifest, and
`lib.caisson.modules` takes it from there. Each `lib.caisson.modules`
entry wraps its module in an outer module and an inner module. The
outer module has the outer key `modules.<class>.<name>@<project>`,
which joins the registry key and the project that registered the
module. A configuration's manifest history has a `declaration` event
for each module that the evaluator received. Each event names the
module's registry entry by this key. The outer module
imports the inner module, which imports the registered module. The
inner module has the inner key
`registered.modules.<class>.<name>@<project>`. The `<name>` in it is
the name that the registering project gives the entry, so the inner
key is the same in every registry that holds the entry. The module
system imports modules with the same key once. A registry entry that a
configuration selects twice, from one registry or from two, is
therefore imported once.

The project in the outer and inner keys is the name that the
registering project declares to `mkLib`. A project can also declare no
name. Its entries are then keyed by the name that a flake listing the
project gives it in `projects`. An entry from such a project keeps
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
The source is the `root` that the project gives to `mkLib`, or its
`outPath` where it gives none. A project that declares
a name and is listed under two names keeps one inner key for each
entry. A configuration that selects such an entry under both names
imports it once. A project that declares no name keys its entries by
the name it is listed under, so `mkLib` refuses it listed under two
names from the same source. The error suggests a `name` in the
project's `mkLib` call, or a single listing. A listed project must not
key its entries by the name of the flake that lists it either, as a
flake named `caisson` that lists caisson would. The error names the
projects and the names they are listed under. A project that a listed
project lists is not checked. It is a dependency of that project. A
project of the same name from another revision is the same project,
and its entries share their inner keys.

A project can export an entry from a project it lists. A project that
lists acme as `acme` and names `acme/motd` in its selector exports that
entry under the name `acme/motd`. A flake that lists both acme and that
project finds the entry under `acme/motd` and under
`<project>/acme/motd`. Under either name, the entry keeps acme's inner
key, `registered.modules.<class>.motd@acme`. A configuration that
selects the entry under both names therefore imports it once. A
project exports the inner module for each entry it exports. An entry
that a selector exports under another name, as in
`{ motd = modules."acme/motd"; }`, therefore keeps acme's inner key
too.

## Non-module entries

An entry is a directory that holds a `default.nix`, or a symlink to
such a directory. A symlink counts as what it points to. Any other
entry in a directory being read is listed under its name, and forcing
it throws an error that names it. A symlink to a file and a
symlink that points to nothing are such entries. A stray file at the
first level, such as `modules/README.md`, is listed as a class that
holds one entry under the same name. The configuration registry is
keyed by integration. Forcing an entry in a group that names no
integration, such as `configs/README.md` or `configs/flake/<name>`,
throws too. The `registries` check of the top configuration forces
every entry and lists each entry that throws. `nix flake check` fails while
a directory holds such an entry. A stray file cannot silently vanish
from a registry.

## Integration classes

Use the `flake` class for flake-parts modules and other class keys
for other module systems. Each caisson integration names its class in
its declaration. The integrations that name a class in their
declarations are
`caisson.flake-parts`, `caisson.structural`, `caisson.nixos`,
`caisson.nixos-test`, `caisson.nix-unit`, `caisson.nix-darwin`,
`caisson.home-manager`, `caisson.hjem`, `caisson.terranix`,
`caisson.caisson-colmena`, `caisson.colmena`,
`caisson.caisson-nixops4-composite`,
`caisson.caisson-nixops4-resource`, `caisson.nixops4`,
`caisson.caisson-disko`, `caisson.disko`, `caisson.caisson-facter`,
`caisson.caisson-microvm`, `caisson.system-manager`,
`caisson.treefmt-nix`, `caisson.nvf`, `caisson.nixvim`,
`caisson.nemacs`, `caisson.nix-topology`, `caisson.kubenix`,
`caisson.nixidy`, and `caisson.nixpkgs`. The alternative integrations
`caisson.nixos-minimal`, `caisson.microvm`, and
`caisson.home-manager-minimal` evaluate a class that another
integration names. `caisson.nixos-minimal` and `caisson.microvm`
evaluate the `nixos` class, and `caisson.home-manager-minimal`
evaluates the `homeManager` class. These are some of the classes:

- caisson-colmena has the `caisson-colmena` class, and caisson-disko
  has the `caisson-disko` class.
- Each native NixOps4 integration names its class after itself. The
  `nixops4` integration has the `nixops4Component` class from
  NixOps4.
- The classes of `nixos-test`, `nix-unit`, `nemacs`, and
  `caisson-microvm` are `nixosTest`, `nixUnit`, `nemacs`, and
  `caisson-microvm`.
- The nodes of a colmena configuration, what a NixOps4 resource
  deploys, what a disko configuration lays out disks for, the guests
  of a caisson-microvm configuration, and the configurations of
  `caisson.microvm` are NixOS configurations.

The [library reference](../reference/lib.md) describes each
integration.
