# Library Reference

This page documents each function, module, and integration that
caisson puts in a project's library. A reader may open any section
directly, so each one says first what its entry is for. The concepts
that the sections name are explained in
[Configurations and modules](../concepts/configurations-and-modules.md),
[Nested configurations](../concepts/nested-configurations.md),
[Module classes](../concepts/module-classes.md),
[Library overlays](../concepts/library-overlays.md),
[Closed-over dependencies](../concepts/closed-over-dependencies.md),
and [Ecosystem sources](../concepts/ecosystem-sources.md). The
directories that caisson reads are described in
[Repository layout](../layout.md).

A project that uses caisson calls functions such as
`lib.caisson.mkLib` and `lib.caisson.nixos.mkConfiguration`. It
imports modules from `lib.caisson.modules`, a registry. A registry is
an attribute set of the entries that caisson reads from one of the
project's directories, keyed by name. The library that `mkLib`
composes holds these names under `lib.caisson`, documented in
[The caisson namespace](#the-caisson-namespace). `lib.caisson` holds
`mkLib`, the registry readers, the manifests, the integrations, and
the tooling that needs a package set. The library overlays that
caisson exports add it.

The caisson flake outputs its composed library as `lib`, so that
output has the attribute set `caisson.lib.caisson`.

Type notation used below:

- `lib` is a composed library, an attribute set in the style of the
  nixpkgs `lib`.
- `module` is a module for some module class.
- `overlayFn` is `final: prev: attrs`, the usual overlay function.
- `libOverlay` is `{ imports : listOf libOverlay; overlay : overlayFn }`,
  the built overlay that `mkLibOverlay` produces. The keys `imports`
  and `overlay` are always present.
- A `path` argument is imported before the rules below apply.

Terms used below:

- A **configuration** is a module file under `configs/` that
  caisson evaluates with one tool's module system, such as a NixOS
  system or a home-manager configuration. See
  [Configurations and modules](../concepts/configurations-and-modules.md).
- An **integration** connects one tool's module system to caisson.
  It evaluates that tool's configurations and names their module
  class. See [Integrations](integrations.md).
- The **caisson top** is the outermost configuration of a project. It
  is the flake-parts or structural configuration registered under the
  project name, such as `configs/flake-parts/my-project/default.nix`.
  `mkTopConfiguration` evaluates it into the outputs.
- A **nested configuration** is a configuration declared inside
  another, its parent. See
  [Nested configurations](../concepts/nested-configurations.md).
- A **package config** is an entry of the `pkgSets` argument to
  `mkLib`. An entry is expected to be a configuration of the
  `caisson.nixpkgs` integration, such as one that
  `lib.caisson.nixpkgs.mkConfiguration` returns, and `mkLib` registers
  entries without checking their integration. A package config sets
  nixpkgs options, such as `allowUnfree`, and the integration builds a
  package set from it. See
  [`caisson.nixpkgs`](#caissonnixpkgs-module-class-nixpkgsconfig).
- A **childless** evaluation of a configuration leaves out the
  configurations nested in it. Those children get the childless
  evaluation of their parent, so a parent can be evaluated before its
  children. A manifest says which kind of evaluation it belongs to in
  its `childless` field.
- A **module class** is the kind of configuration a module is written
  for, such as `nixos` or `homeManager`. See
  [Module classes](../concepts/module-classes.md).
- The **closure** is the argument set that a registered module or
  overlay file takes before the usual module or overlay arguments. It
  holds `closure-lib`, the composed library of the project that
  registered the file. See
  [Closed-over dependencies](../concepts/closed-over-dependencies.md).
- A **listed project** is another caisson project that a project's
  `mkLib` call names in `projects`. The entries it exports appear in
  the project's registries as `<project>/<name>`. See
  [Using another caisson project](../guides/other-projects.md).
- A **manifest** is the data caisson records about a library or a
  configuration. [topside](topside.md), caisson's command-line tool,
  reads it. See
  [`manifest`](#manifest).

## The caisson namespace

The functions, registries, and manifests that a project uses are under
`lib.caisson`. It holds:

- the names listed in
  [Functions and registries](#functions-and-registries-under-libcaisson),
  which build a project's library and evaluate its configurations;
- an attribute set for each integration, such as
  `lib.caisson.flake-parts` and `lib.caisson.nixos` (see
  [Integration namespaces](#integration-namespaces));
- `lib.caisson.integrations`, the functions that the integrations
  are written from (see [`integrations`](#integrations));
- the tools that need a package set, documented at the end of this
  section.

This section also lists the flake modules that caisson registers.

- **Source:** caisson's `lib-overlays/framework/default.nix`, which
  puts the names under `lib.caisson`, and the code of
  [caisson-core](https://github.com/nix-caisson/caisson-core), which
  caisson pins: its `lib/default.nix` (the `compose` primitive, and the
  composition of the entries below) and
  `lib-overlays/<name>/default.nix` (`compose`, `resolve`,
  `lifecycle`, `readers`, `lists`, `attrsets`, `strings`,
  `functions`). caisson-core is a composition of those entries.
  `mkLib` composes them into the library it builds under the keys
  `caisson-core/<name>`, and an entry registered under the same key
  replaces it.

### Functions and registries under `lib.caisson`

`lib.caisson` mirrors `lib.caisson-core`, caisson-core's namespace.
caisson-core is the library that caisson is built from. Each name of
`lib.caisson-core` is a name of `lib.caisson`, and it holds the value
of that name under `lib.caisson-core` in the same library. caisson adds
names beside them, and it replaces one of them, `mkLib`. caisson
writes nothing under `lib.caisson-core`. A flake composes its library
with `lib.caisson.mkLib`:

```nix
lib = caisson.lib.caisson.mkLib {
  dependencies = caisson.lib.caisson.pins.flake inputs;
  root = caisson.lib.caisson.roots.flake inputs ./.;
  projects = dependencies: { inherit (dependencies) caisson; };
};
```

| Group | Names under `lib.caisson` |
| --- | --- |
| composing | `mkLib`, `pins`, `roots`, `conventions`, `callFlake`, `callConsumerFlake`, `realizeInputs`, `compose`, `resolve`, `coreEntries`, `mkExtendedLib`, `defaultDirs` |
| making and reading entries | `mkModule`, `mkModules`, `mkLibOverlay`, `mkLibOverlays`, `mkPkgOverlay`, `mkPkgOverlays`, `mkEvalDataDir`, `mkEvalDataDirs`, `mkSourceDir`, `mkSourceDirs`, `importApply` |
| registries | `modules`, `configs`, `libOverlays`, `pkgOverlays`, `evalDataDirs`, `sourceDirs`, `pkgOverlaysFor`, `definers`, `namedKeys`, `projectOfFile` |
| manifests | `libManifest`, `pkgsManifest`, `evalManifest`, `manifestOf`, `namePathOf`, `isManifest`, `isNoEvaluations`, `withManifests`, `withEvaluation`, `dependencies`, `root` |
| configurations | `mkConfiguration`, `finalizeTop`, `finalizeChild`, `elide`, `ecosystemSrc`, `selectedSourceName` |
| deferred configurations | `mkDeferredConfiguration`, `deferChild`, `mkArg`, `isArg`, `isDeferred`, `isDeferredConfiguration` |
| helpers | `lists`, `attrsets`, `strings`, `functions` |
| option types | `types` |
| functions that integrations are written from | `integrations` |

caisson adds `pins`, `roots`, `conventions`, `callFlake`,
`callConsumerFlake`, `realizeInputs`, `modules`, `configs`,
`libOverlays`, `pkgOverlays`, `evalDataDirs`, `sourceDirs`,
`dependencies`, `root`, `types`, and
[`integrations`](#integrations), as well as the integration
attribute sets and the tools that need a package set. `mkLib` is the
one name that caisson replaces. Every other name in the table is
mirrored.

- `pins`, `roots`, `conventions`, `callFlake`, `callConsumerFlake`,
  and `realizeInputs` are documented below.
- `modules`, `configs`, `libOverlays`, `pkgOverlays`, `evalDataDirs`,
  and `sourceDirs` are read from the library manifest
  (`lib.caisson.libManifest`). They are empty in a library that
  no `mkLib` built.
- `root` is the `root` that the library manifest records,
  `lib.caisson.libManifest.root`. It is null in a library that no
  `mkLib` built and in a library built with no `root`.
- `dependencies` holds the pinned source trees that the library was
  built from, as the library manifest records them in
  `lib.caisson.libManifest.dependencies`. A registered file reads
  them through its `closure-lib`. It is null in a library that no
  `mkLib` built.
- `types` holds the option types that caisson's core module declares
  its options with (see [`types`](#types)).
- Some `mkLib` arguments are functions of a library that is still
  being built. In the `mkLib` that caisson-core provides,
  `libOverlays`, `libOverlayImports`, and `extraLibOverlayImports`
  receive a library that holds only the caisson-core names.
  `lib.caisson.mkLib` adds `lib.caisson` to the library each of those
  functions receives. There it holds the mirrored names and the names
  that caisson adds above, other than `types` and `integrations`. It
  holds no integration attribute set and no tool that needs a package
  set.
- `lib.caisson.mkLib` takes the same arguments as caisson-core's
  `mkLib`, with defaults added. A call that gives a `root`
  whose `path` is not null and leaves `conventions` out gets
  `conventions = lib.caisson.conventions`. A call with no `root`, or
  with a root whose `path` is null, gets no `conventions`. A registry
  argument that the call gives wins over the field of the same name, as
  with any `conventions`. `conventions = null` turns the default off
  (see [`conventions`](#conventions)). A call with no `conventions`
  that leaves `pkgSets` out gets the package config `default` (see
  [`mkLib`](#mklib)). Every argument that the call gives, `conventions`
  and `pkgSets` among them, is passed to caisson-core's `mkLib`, each
  library argument handed the names under `lib.caisson`.

### `mkLib`

`mkLib` builds a project's library. A project calls it once, in its
`flake.nix` or `default.nix`, with its pinned dependencies and the
directories to read. The library it returns holds the project's
modules, configurations, overlays, and package sets. The caisson
top's outputs come from it. How `mkLib` composes the library is
described in
[Composing `lib`](../deep-dives/how-lib-is-composed.md).

`lib.caisson.mkLib` shadows caisson-core's `mkLib`: it calls
that `mkLib`, and it adds the defaults that
[Functions and registries](#functions-and-registries-under-libcaisson)
lists, such as the conventional layout. Both take the arguments of the
signature below. The defaults it shows are the defaults of
caisson-core's `mkLib`. `lib.caisson.mkLib` has other defaults for `conventions`
and `pkgSets`, which the items below describe.

```
mkLib :
    # the tree's pinned trees, as a pin reader returns them
  { dependencies      : attrs
    # the tree's identity and location; null for a composition that is
    # not a caisson top
  , root              ? null : root
    # the registry arguments the call leaves out, as a function of
    # root.path
  , conventions       ? null : path -> attrs
    # the project's name, also the namespace it contributes
  , name              ? null : str
    # class -> name -> module
  , modules           ? (lib: { })
                      : lib -> attrsOf (attrsOf module)
    # integration -> name -> configuration
  , configs           ? (lib: { })
                      : lib -> attrsOf (attrsOf module)
    # given the core lib
  , libOverlays       ? (lib: { })
                      : lib -> attrsOf libOverlay
    # given the core lib
  , libOverlayImports ? (lib: <the entries named default>)
                      : lib -> listOf libOverlay
    # given the core lib
  , extraLibOverlayImports ? (lib: [ ])
                      : lib -> listOf libOverlay
    # given the bootstrap lib
  , pkgOverlays       ? (lib: { })
                      : lib -> attrsOf pkgOverlay
    # kind -> name -> directory read during evaluation
  , evalDataDirs      ? (lib: { })
                      : lib -> attrsOf (attrsOf path)
    # kind -> name -> directory that ends up in the store, a path or
    # a string with store-path context
  , sourceDirs        ? (lib: { })
                      : lib -> attrsOf (attrsOf (path | str))
    # package configs by name, given the registered lib
  , pkgSets           ? (lib: { })
                      : lib -> attrsOf configuration
    # the tree's default source per ecosystem key, as a function of
    # dependencies
  , defaultEcosystemSrc ? (dependencies: { })
                      : dependencies -> attrs
    # the default updater of each dependency, by dependency name
  , upgrades          ? { }
                      : attrsOf
                          { updater : str;
                            args ? attrsOf (str | number | bool); }
    # the platforms the tree builds on
  , systems           ? null : listOf str
    # consumed upstream contributions, selected from the dependencies
  , projects          ? (dependencies: { }) : dependencies -> attrs
  } -> lib
```

Builds a composed library, starting from the empty attribute set. It
applies these overlays in order:

1. the caisson-core entries, registered under the
   `caisson-core/<name>` keys, so a registration under one of those keys
   replaces that entry;
2. the selected registered overlays;
3. the manifest, which contains the registries.

In a flake that uses caisson, the selected overlays include the
`nixpkgs-lib` entry. That entry is the nixpkgs `lib`, loaded from
the source that `ecosystemSrc "nixpkgs-lib"` resolves. The source is
what `defaultEcosystemSrc dependencies` returns for the `nixpkgs-lib`
key, or else the source pinned under exactly that name in
`dependencies`. The caisson integration overlays import the entry.
Each source is given as an argument or a declaration. The fallback to
the exact name in `dependencies` applies to ecosystem sources alone
(see [Ecosystem sources](../concepts/ecosystem-sources.md)).

The library is built in stages. Each stage is a new fixed point over
the empty attribute set, with a manifest in
`lib.caisson.libManifest`. Each stage exists because some
`mkLib` argument is a function of it:

- The **core lib** holds the `caisson-core` entries and nothing else.
  The lib overlay registry is added to its manifest.
  `libOverlays`, `libOverlayImports`, and `extraLibOverlayImports`
  receive it.
- The **bootstrap lib** adds the selected overlays, and with them the
  `nixpkgs-lib` entry and the integration attribute sets.
  `modules`, `configs`, `pkgOverlays`, `evalDataDirs`, and
  `sourceDirs` receive it. Its manifest has no `modules`,
  `moduleProjects`, `configs`, `pkgOverlays`, `pkgOverlayProjects`,
  `evalDataDirs`, `evalDataDirProjects`, `sourceDirs`,
  `sourceDirProjects`, or `pkgSets`.
- The **registered lib** is the bootstrap lib with the module
  registrations, the configurations, the package overlay registry, and
  the `evalDataDirs` and `sourceDirs` registries added. `pkgSets`
  receives it, because a package config selects from those registries.
  Its manifest has no `pkgSets`. It is built only when a package config
  is read.
- The **full lib** adds `pkgSets`. `mkLib` returns it.

The core, bootstrap, and registered libs have manifests with
`childless = true`.

A registration made with an earlier lib still gets the full lib as
`closure-lib`. The constructors that the earlier libs hold
(`mkModule`, the `mkModule` in each integration, `mkLibOverlay`,
and `mkPkgOverlay`) pass the full lib. The full lib holds the registry
in its manifest, which `closure-lib.caisson.modules.<class>` reads, so a
module imports another module of the same project by name. A
registration under a `caisson-core/<name>` key replaces that entry from
the bootstrap lib on, and the core lib keeps the original.

`dependencies` come from a pin reader (see `pins` below), and `root`
comes from a root reader (see `roots` below). In a flake, write
`dependencies = caisson.lib.caisson.pins.flake inputs;` and
`root = caisson.lib.caisson.roots.flake inputs ./.;`. The manifest
records `root` as `lib.caisson.libManifest.root`, which
`lib.caisson.root` reads. The manifest records `dependencies` as
`lib.caisson.libManifest.dependencies`. The registered overlays
and modules read them as `closure-lib.caisson.dependencies`, so a
registered file sees the pinned sources under their input names, and
no `self`.

The signature is the `mkLib` pattern, with no `...`. A missing or
unexpected argument is a Nix error at the call site, which names
`mkLib` and points at the pattern.

- `name` is the project name, such as `"my-project"`. It is the
  namespace that the project contributes overlays to in the composed
  library, read as `lib.my-project`. It also names a configuration
  that no parent declares, such as the caisson top. A composition
  with no `name` and no `configModule` is refused when configurations
  are registered for the integration that its caisson top uses. When
  none are, its caisson top has no config module. Each project entry
  holds it in its key. A module in the registry is keyed
  `modules.<class>.<name>@<project>`, and the project is read as what
  follows the last `@`. An entry from a consumed project is named
  `<project>/<name>`. A name that holds `/` is read as naming an entry
  that the project took from another project. `mkLib` therefore
  refuses a `name` that is empty or that holds `@` or `/`, with an
  error that gives each reason. It refuses a project that `projects`
  returns under such a name in the same way. A name that two projects
  share makes the keys ambiguous too. The module system imports one
  module under a key and drops the others. The project in a key is
  the name that a listed project declares, or the name that `projects`
  returns it under where it declares none. `mkLib` refuses two
  projects in `projects` with the same project in their keys unless
  they are the same project. Two projects are the same project when
  both have a source and the sources are the same. The source is the
  `root` that the project manifest records, or `outPath` where the
  manifest records none. It refuses a project in `projects` with this
  `name` in its keys, whatever its source. A project that declares no
  name is keyed by each name it is listed under, so `mkLib` refuses it
  listed under two names from the same source. The error asks for a
  `name` passed to `mkLib` in that project, or a single listing. The
  error names the projects and the names they are listed under. The
  refusal fails every output of the caisson top. A project that a listed
  project lists is not checked. It is a dependency of that project, and
  a project of the same name at another revision is the same project.
- `modules` receives the bootstrap lib and returns the class-keyed
  registration, built with the
  integrations' `mkModule` helpers (`lib.caisson.nixos.mkModule`,
  `lib.caisson.flake-parts.mkModule`, and so on).
  `lib.caisson.mkModule "<class>"` is for a class no integration
  covers. `lib: lib.caisson.mkModules ./modules` reads the
  conventional layout.
- `configs` receives the bootstrap lib the same way and returns the
  configurations, keyed by integration and then name. On disk the
  layout is `configs/<integration>/<name>`, such as
  `configs/nixos-minimal/<name>` for a nixos-minimal NixOS
  configuration. `lib: lib.caisson.mkModules ./configs` reads that
  layout. Each configuration takes its integration class as its
  `_class`. The configurations are recorded in the manifest, which
  `lib.caisson.configs.<integration>.<name>` reads. A caisson top reads
  them by name, and so does a configuration that evaluates a child
  configuration, such as the NixOS configuration `laptop` that reads
  `lib.caisson.configs.home-manager.alice` for its child `alice`. They
  need no path out of their directory. A group that names no
  integration, such as `configs/flake`, is listed with its entries.
  Reading an entry throws an error that names the group. Where the
  group is the class of an integration, the error names the directory
  to move it to, such as `configs/flake-parts`. A configuration found
  by name in such a group fails with that error, and the `registries`
  check lists each such entry.
- `libOverlays` receives the core lib and returns the registered
  overlays. An entry is made with `lib.caisson.mkLibOverlay`, which
  applies the project closure to it.
  `lib: lib.caisson.mkLibOverlays ./lib-overlays` reads the layout.
- `pkgOverlays` receives the bootstrap lib and returns the registered
  package overlays. An entry is made with `lib.caisson.mkPkgOverlay`.
  `lib: lib.caisson.mkPkgOverlays ./pkg-overlays` reads the layout
  (see `pkgOverlays` below).
- `evalDataDirs` receives the bootstrap lib and returns directories
  that evaluation reads, keyed by kind and then name. An entry is made
  with `lib.caisson.mkEvalDataDir`.
  `lib: lib.caisson.mkEvalDataDirs ./eval-data-dirs` reads the layout
  (see `evalDataDirs` below).
- `sourceDirs` receives the bootstrap lib and returns directories that
  end up in the store, keyed by kind and then name. An entry is made
  with `lib.caisson.mkSourceDir`.
  `lib: lib.caisson.mkSourceDirs ./source-dirs` reads the layout.

  `modules`, `configs`, `libOverlays`, `pkgOverlays`, `evalDataDirs`,
  and `sourceDirs` take exactly the function shape shown, and any
  other value is an error. `evalDataDirs` and `sourceDirs` also return
  an attribute set of kinds, each an attribute set of entries. When
  caisson-core reads `evalDataDirs` or `sourceDirs`, it checks every
  entry, local or from a listed project. Each must be a path or a
  string with store-path context, as `mkEvalDataDir` and `mkSourceDir`
  return. A local kind that is not an attribute set is refused with an
  error that names the registry, the kind, and what was found. An
  entry of another shape is refused with an error that names the
  registry, the `<kind>.<name>` key, and what was found.
  `modules` and `configs` return an attribute set keyed by class or
  integration, each an attribute set of modules by name.
  `libOverlays` and `pkgOverlays` return an attribute set of entries
  by name, each an attribute set with `overlay`, as `mkLibOverlay`
  and `mkPkgOverlay` return. A return value of another shape is
  refused when the registry is first read, with an error that names
  the registry and what it returned. Every composition reads the
  `libOverlays` registry, so a `libOverlays` return value of another
  shape fails any use of the library. A class, an integration, or an
  entry of another shape is refused when it is read, with an error
  that names the registry, the key, and what was found.
  [`conventions`](#conventions) gives the six functions for the
  conventional layout.
- `conventions`, such as `lib.caisson.conventions`, is a function of
  `root.path` that returns registry arguments by name. caisson-core's
  `mkLib` has no default for `conventions`. `lib.caisson.mkLib` gives
  `lib.caisson.conventions` to a call that gives a root with a path
  and leaves `conventions` out (see
  [the caisson namespace](#functions-and-registries-under-libcaisson)).
  Each of `modules`, `configs`, `libOverlays`, `pkgOverlays`,
  `evalDataDirs`, `sourceDirs`, and `pkgSets` that the call leaves out
  or passes as null takes the field of the same name from
  `conventions root.path`.
  An argument that the call gives wins. A field that the result does
  not give registers nothing. A field that names no registry argument
  is ignored, so a `conventions` written for another version of
  caisson keeps working. `mkLib` refuses `conventions` with no `root`,
  or with a root whose `path` is null, and names the root readers. It
  refuses a `conventions` that is not a function, or that returns
  something other than an attribute set, and names what it found.
  When the registry argument of the same name refuses a field that
  `conventions` returns, the error calls it "the `<name>` field that
  `conventions` returns". So the error names `conventions` and the
  field.
- `pkgSets` receives the registered lib and returns the package
  configs by name. Each entry is expected to be a configuration of the
  nixpkgs integration, such as one that
  `lib.caisson.nixpkgs.mkConfiguration` returns. `mkLib` registers the
  entries without checking their integration. A call that leaves `pkgSets` out, or passes it as null, takes the
  `pkgSets` of `conventions`. Through either `mkLib`, such a call has
  no package configs where its `conventions` gives no `pkgSets`.
  `pkgSets = lib: lib.caisson.nixpkgs.mkConfigurations { };` declares
  a package config for each configuration in `configs/nixpkgs` (see
  `caisson.nixpkgs` below). `lib.caisson.conventions` gives that
  function, with the package config `default` where it declares
  none (see [`conventions`](#conventions)). `mkLib` finalizes
  each package config. A package config is named by its attribute
  name in `pkgSets`, such as `stable` for `pkgSets.stable`. Its parent
  is the registered manifest. `mkLib` records the package configs in
  the manifest under `pkgSets`, and the flake reads its package sets
  from there. When the call leaves
  `pkgSets` out and has no `conventions`, `lib.caisson.mkLib` declares
  `default = lib.caisson.nixpkgs.mkConfiguration { };`. It does so
  when the library composes the nixpkgs integration, a source resolves
  under the `nixpkgs` key, and the call declares `systems`. A call
  that gives `pkgSets` gets the package configs it returns, so
  `pkgSets = lib: { };` declares none. A call that passes
  `pkgSets = null` and has no `conventions` declares none either.
- `libOverlayImports` selects which registered overlays apply to the
  flake `lib`. It receives the core lib and names entries from the
  `libOverlays` registry described below.
  `libOverlayImports = lib: [ lib.caisson.libOverlays.my-overlay ];`
  selects the entry registered as `my-overlay`. The default selects
  the entries named `default`, first those of the projects listed in
  `projects` and then the local one. A selection given here replaces
  the default. The entries named `core` apply whatever the selection
  returns. caisson's `core` imports the framework names under
  `lib.caisson`, the nixpkgs library from `nixpkgs-lib`, and the
  integrations, so these are in every library. caisson's `default`
  imports the tooling. The tooling is the helpers under `lib.caisson`
  that need a package set when used and that no integration calls:
  `eval-weight`, `mkMemoizedDerivationRead`, and `mkVolatileCheck`.
- `extraLibOverlayImports` has the same form and adds to the
  selection, whichever it is. A flake that names a further entry with
  it keeps the default. A registered overlay can also be exported, so
  what is registered and what is selected can differ.
- `defaultEcosystemSrc` is a function that takes `dependencies` and
  returns the default source for each ecosystem key. The
  keys are the exact names that the integrations resolve.
  `dependencies: { nixos = dependencies.nixpkgs; }` gives the NixOS
  module collection from a checkout pinned under the `nixpkgs` key.
  A flake that takes the library from the same checkout declares the
  input `inputs.nixpkgs-lib.follows = "nixpkgs";`. `pins.flake` reads
  it as the dependency `nixpkgs-lib`, so the `nixpkgs-lib` key needs no
  entry here. An attribute set given in place of the function is
  refused. `mkLib` records what the function selects in
  the manifest as `defaultEcosystemSrc`. It records the name of each
  selected source in `dependencies` as `defaultEcosystemSrcNames`, or
  null for a value that the function builds in another way. The
  `nixpkgs-lib` entry reads its source through
  `ecosystemSrc "nixpkgs-lib"`, as each ecosystem does. The
  integrations interpret the other keys.
- `upgrades` names the default updater for a dependency, with the
  arguments to pass it. The updater is the program on the
  workstation that `topside dependency upgrade` runs to move the
  dependency to a newer revision. `upgrades` is plain data, an
  attribute set by dependency name:
  `upgrades.colmena = { updater = "tag"; args.pattern = "^v[0-9.]+$"; };`.
  An entry leaves `args` out where the updater takes none. `mkLib`
  records each entry on its dependency in the manifest, as
  `dependencies.<name>.upgrade` (see `manifest` below). A dependency
  that has a `pin` and that `upgrades` does not name is moved by the
  updater of its pin system, such as `nix flake update <name>` or
  `npins update <name>`.
  The updater name is a string and not a registry key, because the
  updater is a program installed on the workstation and not part of
  the composition.

  `mkLib` refuses these entries:
  - an entry that names a dependency that `dependencies` does not
    hold, with a message that lists the dependencies it holds;
  - an entry with fields other than `updater` and `args`;
  - an updater that is not a non-empty string;
  - an argument that is not a string, a number, or a boolean;
  - an entry for a dependency without a `pin`, which has no pin
    system to move it. A bare path or string has no `pin`. An
    attribute set may have none, such as a flake input passed to
    `mkLib` as it is.
  - an entry for a dependency whose `pin.follows` is set. Such a
    dependency is a flake input declared as a `follows`, such as
    `nixpkgs-lib.follows = "nixpkgs"`. The message names the dependency
    and the input it follows. The dependency has the followed input's
    tree and no lock entry to move. `pins.flake` reads `pin.follows`
    from the lock in `self`, which a flake's outputs cannot read while
    they are computed. So `mkLib` raises this refusal where a field of
    the dependency's `upgrade` is read. The set of names in `upgrade`
    is fixed.

  A function, a path, a derivation, a list, or a string with a store
  path in it could hold code for the workstation to run, and the
  composition supplies no such code. Only `mkLib` takes `upgrades`. A
  configuration nested in the caisson top, such as a NixOS
  configuration, has no `upgrades`.
- `projects` is a function of `dependencies`, the set that
  `defaultEcosystemSrc` also receives. It returns the upstream
  projects by name: `dependencies: { inherit (dependencies) my-dep; }`.
  A project provides the attribute sets `libOverlays`, `pkgOverlays`,
  `modules` (keyed by class), and `evalDataDirs` and `sourceDirs`
  (keyed by kind). For a flake built with caisson,
  `mkLib` reads them from the flake manifest,
  `lib.caisson.evalManifest` in the `lib` output, under
  `outputs.exports`. `mkLib` ignores every other output of that
  flake. A value with no manifest is read as an attribute set that holds
  these attribute sets itself.

  What the function returns for a project depends on the pin reader
  that produced `dependencies`:

  - Under `pins.flake`, a dependency is the flake input as Nix
    resolved it, outputs included. The dependency is the project.
  - Under `pins.flake-compat`, a flake input is the flake as
    flake-compat evaluates it. It has the outputs and manifest that
    `pins.flake` gives, so the selection is the same. A relative
    path input of the flake itself differs in its source
    information, as the `pins.flake-compat` entry under
    [`pins`](#pins) describes. An input with `flake = false` is its
    source tree.
  - Under `pins.npins`, a dependency is the source tree that npins
    fetched. The tree carries no manifest. The project is what the
    `default.nix` at its root evaluates to. For a caisson project, that
    value is the caisson top.

  ```nix
  # pins.flake or pins.flake-compat
  projects = dependencies: { inherit (dependencies) my-dep; };

  # pins.npins
  projects = dependencies: { my-dep = import dependencies.my-dep; };
  ```

  The overlays and package overlays from a project are added to their
  registries, and its modules to the module registry, as
  `<project>/<name>`. Each entry is still selected separately:
  `libOverlayImports` decides which overlays apply, what a
  configuration selects decides which modules it imports, and a local
  registration beats a project entry of the same name. To pick a
  single overlay from a project, or to rename it, register it by hand.

### `mkModules`, `mkLibOverlays`, `mkPkgOverlays`, `mkEvalDataDirs`, `mkSourceDirs`

These functions read a project's directories, such as `modules/` and
`configs/`, into the registries that `mkLib` takes. A flake with the
conventional layout, which [Repository layout](../layout.md)
describes, passes one reader per directory.

```
# <dir>/<key>/<name>/default.nix
mkModules      : path -> attrsOf (attrsOf module)
# <dir>/<name>/default.nix
mkLibOverlays  : path -> attrsOf libOverlay
# <dir>/<name>/default.nix
mkPkgOverlays  : path -> attrsOf pkgOverlay
# <dir>/<kind>/<name>/
mkEvalDataDirs : path -> attrsOf (attrsOf path)
# <dir>/<kind>/<name>/
mkSourceDirs   : path -> attrsOf (attrsOf str)
```

A reader belongs to the lib it is read from. It takes a directory and
returns the registrations, built with the entry constructors in that
lib. Each registry function passed to
`mkLib` receives a lib, so a flake with the conventional layout takes
the reader from it and names the directory:

```nix
modules = lib: lib.caisson.mkModules ./modules;
configs = lib: lib.caisson.mkModules ./configs;
libOverlays = lib: lib.caisson.mkLibOverlays ./lib-overlays;
pkgOverlays = lib: lib.caisson.mkPkgOverlays ./pkg-overlays;
evalDataDirs = lib: lib.caisson.mkEvalDataDirs ./eval-data-dirs;
sourceDirs = lib: lib.caisson.mkSourceDirs ./source-dirs;
```

The readers and the constructors `mkEvalDataDir` and `mkSourceDir`
are the registered entry `caisson-core/readers`, so a composition that
registers another entry under that name reads its directories with
that entry.

`mkModules` reads the first directory level as the registry key,
whatever its name. It registers each entry directory through the
`mkModule` in that lib, with the directory name as the registry key.
In `modules` the key is the class, and in `configs` it is the
integration. caisson keeps no list of classes: the integration that
evaluates a class names it in its declaration. `mkLibOverlays`
applies `mkLibOverlay`, and `mkPkgOverlays` applies `mkPkgOverlay`.
`mkEvalDataDirs` and `mkSourceDirs` read the first directory level as
the kind, whatever its name, and caisson keeps no list of kinds
either. They apply `mkEvalDataDir` and `mkSourceDir` to each entry
directory.

An entry is a directory that holds a `default.nix`, or a symlink to
such a directory. An entry that `mkEvalDataDirs` or `mkSourceDirs`
reads is any directory, or a symlink to one, whatever it holds. A
reader reads a symlink as what it points to. Any other entry in a
directory being read is listed under its name, and reading it throws
an error. Such an entry may be a `README.md`, a directory without a
`default.nix` where an entry needs one, a symlink to a file, or a
symlink that points to nothing. The error names the entry and says
what the directory may hold. `mkModules` lists a stray entry at the
first level as a class that holds one entry under the same name.
`mkEvalDataDirs` and `mkSourceDirs` list it as a kind that holds one
entry under the same name. Listing the directory does not throw. An
output that reads no such entry therefore builds. The `registries`
check reads every registry entry and lists each entry that throws. By
default, `nix flake check` fails while a directory holds such an
entry. A stray file cannot silently vanish from a registry. A
directory that does not
exist registers nothing, and the reader gives the empty set. In a
flake, a directory that git does not track is not in the flake source,
so it registers nothing too. A flake with another layout writes the
registration by hand.

`defaultDirs path` gives `modules`, `configs`, `libOverlays`,
`pkgOverlays`, `evalDataDirs`, and `sourceDirs` as above, for the
directories under `path`. It is a `conventions` for `mkLib`.
[`lib.caisson.conventions`](#conventions) gives the same functions and
`pkgSets` beside them. By default, `lib.caisson.mkLib` takes
`lib.caisson.conventions` when the call leaves `conventions` out and
gives a root whose `path` is not null.

### `evalDataDirs`, `sourceDirs`, `mkEvalDataDir`, `mkSourceDir`

A configuration reads a directory of the project's files by name
through these registries, so it needs no relative path. `evalDataDirs`
holds directories that evaluation reads, such as pin files or keys.
`sourceDirs` holds directories that are copied to the store, such as
a package's source.

```
mkEvalDataDir : path -> path
mkSourceDir   : path -> str
lib.caisson.evalDataDirs : attrsOf (attrsOf path)
lib.caisson.sourceDirs   : attrsOf (attrsOf (path | str))
```

`evalDataDirs` and `sourceDirs` are registries of directories of
files, keyed by kind and then name, which a configuration reads by
name: `lib.caisson.evalDataDirs.<kind>.<name>` and
`lib.caisson.sourceDirs.<kind>.<name>`. A configuration file reaches
an entry the same way wherever the file sits. The views read the
registries from the library manifest
(`lib.caisson.libManifest.evalDataDirs` and
`lib.caisson.libManifest.sourceDirs`). They are empty in a library
that no `mkLib` call built. Entries from listed projects appear as
`<kind>.<project>/<name>`, as module entries do. A local entry wins
over a project entry of the same name.

`evalDataDirs` entries are read during evaluation. Such an entry holds
a `flake.nix` and a `flake.lock` that a pin reader reads, or a key
file that a NixOS configuration reads. `mkEvalDataDir` returns the
path itself, a part of the tree it is in. It does not copy the path to
the store. `nix flake check --no-build` evaluates in read-only mode,
where a copy to the store is computed and never made. A read through
such a copy fails there with "path '…' is not valid". A read through
the path itself succeeds.

```nix
caisson.children.flake-parts.checks =
  lib.caisson.flake-parts.mkConfiguration {
    inherit
      (lib.caisson.pins.flake-compat
        lib.caisson.evalDataDirs.flake-pins.dev-dependencies
      )
      dependencies
      ;
  };
```

Files meant to end up in the store, such as the source of a package,
a wallpaper, or a web root, go in `sourceDirs`. `mkSourceDir` copies
the directory to a separate store path. A derivation that takes it as
`src` therefore depends on that directory alone and not on the whole
tree it is in. The store path is named `<name>-source` after the
directory. In that name, each byte that a store path name may not
hold is replaced with `-`. A non-ASCII character therefore gives one
`-` per byte. A store path name may not begin with `.-` or `..-`. In
a name that would begin that way, the leading dots are replaced with
`-` too. A store path name may have at most 211 bytes. A directory
name longer than 204 bytes is therefore cut to 204 bytes. The entry
keeps the directory name. The copy only flows into derivations, so it
evaluates under `nix flake check --no-build` too. A read of a file
through it during evaluation fails there, as any read through a copy
does.

```nix
packages.app = pkgs.rustPlatform.buildRustPackage {
  pname = "app";
  version = "0.1.0";
  src = lib.caisson.sourceDirs.rust-crates.app;
  cargoHash = "sha256-…";
};
```

Both constructors take a path and refuse any other value. Neither
constructor filters files. Nothing in either registry is for secrets:
an entry of `sourceDirs` is copied into the store, and an entry of
`evalDataDirs` is in the store whenever the tree that holds it is.

An `evalDataDirs` kind that holds pins is named after the pin reader
that reads them, such as `flake-pins` for `pins.flake-compat` and
`npins-pins` for `pins.npins`. Other `evalDataDirs` kinds are named
after what they hold, such as `ssh-keys`. `sourceDirs` kinds are named
after the packages they hold, such as `rust-crates`, `go-modules`, or
`python-packages`.

A repository whose crate sits at its root registers it by hand:

```nix
sourceDirs = lib: { rust-crates.app = lib.caisson.mkSourceDir ./.; };
```

A project exports the entries that `caisson.evalDataDirs.exported` and
`caisson.sourceDirs.exported` select in its caisson top. By default
they select the entries that its composition registers itself (see
[options](options.md)). A composition that lists the project in
`projects` reads them from its manifest.

### `pkgOverlays`, `mkPkgOverlay`, `pkgOverlaysFor`

A package overlay is a nixpkgs overlay that a project registers by
name. The project's package sets, and those of the projects that list
the project, can then apply the overlay by that name. See
[Package overlays and library overlays](../concepts/library-overlays.md#package-overlays-and-library-overlays).
`mkPkgOverlay` builds an entry, `pkgOverlays` is the registry of
entries, and `pkgOverlaysFor` turns a selection of entries into the
overlay list that a package set applies.

```
mkPkgOverlay   : freeformOverlay -> pkgOverlay
pkgOverlay     : { key; imports : listOf pkgOverlay;
                   overlay : final -> prev -> attrs; origin; project; }
pkgOverlaysFor : listOf pkgOverlay -> listOf (final -> prev -> attrs)
```

The library manifest records the package overlay registry as
`lib.caisson.libManifest.pkgOverlays`. An entry is shaped like a lib
overlay entry, with a nixpkgs overlay under `overlay`. A file passed
to `mkPkgOverlay` takes the closure
`{ closure-lib, mkPkgOverlay, ... }` and returns
`{ imports ? [ ], overlay }`. An entry imports another entry that the
same project registers from
`closure-lib.caisson.libManifest.pkgOverlays.<name>`:

```nix
# pkg-overlays/default/default.nix
{ closure-lib, ... }:
{
  imports = [ closure-lib.caisson.libManifest.pkgOverlays.extra ];
  overlay = final: prev: {
    my-project = prev.callPackage ./my-package.nix { };
  };
}
```

Each registered entry has these attributes:

- `key` is its registry name.
- `origin` is the file it was read from, or null for an entry built
  from a function.
- `project` is null for a local registration, and the project name
  for an entry from `projects`. Filtering on a null `project` gives
  the local entries.

The entries from a project are registered as `<project>/<name>`. In
their imports, a key that the project registered itself (a key without a
`/`) becomes `<project>/<key>` too, so the import still finds its
entry. A key that names an entry from another project (a key
with a `/`) is kept, so projects that import the same entry import
a single entry.

`pkgOverlaysFor` turns a selection, which is a list of registry
entries, into the list of nixpkgs overlays that a package set applies.
Each entry comes after the entries it imports, and each key appears
once, where it first occurs. A key found through more than one path
is a single entry when each carries the same origin. Entries with
different origins under the same key are refused. By convention, the
entries named `default` (`default`, `<project>/default`) are the
default selection, as for modules. [`namedKeys`](#namedkeys) gives
their keys. The code that builds package sets applies that default,
and caisson-core applies nothing itself.

### `mkLibOverlay`

`mkLibOverlay` builds a library overlay entry from a file that takes
the [closure](../concepts/closed-over-dependencies.md), so the
overlay can use its project's dependencies wherever it is applied. A
library overlay adds functions to the composed library, as
[Library overlays](../concepts/library-overlays.md) describes.

```
mkLibOverlay : freeformOverlay -> libOverlay

freeformOverlay = path | (closure -> { imports ? listOf libOverlay
                                     ; overlay : overlayFn })
closure = { closure-lib  : lib # the defining composition's lib, lazily bound
          ; mkLibOverlay : freeformOverlay -> libOverlay
          ; mkModule     : string -> freeformModule -> module
          }
```

Applies the closure to an overlay given as a function, or as a path
to a file that holds the function. The built `libOverlay` always has
`imports` and `overlay`, with `imports` defaulting to `[ ]`. An
overlay that is already built is registered directly, without
`mkLibOverlay`.

`closure-lib` in the closure is the composed library of the project
that registered the overlay, bound lazily. Read it in the `overlay`
function, or in a function that the overlay defines. It does not exist
yet while the overlay is being registered. Through `closure-lib`, an
integration reads the modules that its project registers
(`closure-lib.caisson.modules.<class>`), in whichever flake it is
composed later. It reads the sources that its project pins as
`closure-lib.caisson.dependencies.<name>`, which is read from
`closure-lib.caisson.libManifest.dependencies`. caisson reads the
`imports` list during registration, so `imports` names registry
entries as strings and does not read `closure-lib`. The `mkModule` in
the closure belongs to the defining project, so the modules that an
overlay makes get that project's dependencies and library. A lib
overlay does not add to the module registry. See
[Module classes](../concepts/module-classes.md) for the ways modules
are added to it.

### `mkModule`

`mkModule` registers a module from a file that takes the
[closure](../concepts/closed-over-dependencies.md), so the module can
use its project's dependencies and library in whichever flake
evaluates it. Each integration has a `mkModule` bound to its
[module class](../concepts/module-classes.md).

```
mkModule : string -> freeformModule -> module

freeformModule = path | (closure -> module)
closure = { closure-lib : lib  # the defining flake's composed lib
          ; mkModule    : freeformModule -> module  # bound to the registry key
          }
```

Takes a registry key and returns a `mkModule` bound to that key. The
registry key is the name of the first directory level that
[`mkModules`](#mkmodules-mkliboverlays-mkpkgoverlays-mkevaldatadirs-mksourcedirs)
reads. In `modules` it is the class. In `configs` it is the
integration the configuration belongs to, which need not be the
class: `configs/flake-parts/<name>` holds modules of the `flake`
class. The key names the registry in messages about the module. In
each integration, `mkModule` is bound to the class that the
integration evaluates. The returned function applies the closure to
a module given as a function, or as a path to a file that holds the
function. The module takes the closure as its first argument set, and
writes `{ ... }:` when it uses nothing of it:

```nix
{ closure-lib, mkModule, ... }:
{ config, lib, ... }:
{ ... }
```

A plain module is imported or registered directly, without
`mkModule`. A module given as a path gets `_file`, and a `key` made
from the path so that the module system imports it once. A module can
also be given as a wrapper, an attribute set with `_file` and a single
entry in `imports`. Such a module gets the closure applied to the
module in `imports` and keeps its other attributes, as with
[`importApply`](#importapply).

The `mkModule` in the closure is bound to the same registry key, so a
module that registers further modules registers them under that key.
A module imports another module of the same project by name through
`closure-lib.caisson.modules.<class>.<name>`, the registry of the
project that registered it. It reads a pinned source of that project
as `closure-lib.caisson.dependencies.<name>`.

### `modules`

`modules` is the module registry, where a configuration finds the
modules it imports by name. It is keyed by
[module class](../concepts/module-classes.md) and then name.

```
modules : attrsOf (attrsOf module)    # class -> name -> module
```

It holds the local registrations
and the entries from each listed project, as `<project>/<name>`. A
local registration wins over a project entry of the same name. It is
read from the library manifest, `lib.caisson.libManifest.modules`.
Each integration reads the modules in its class from
`lib.caisson.modules.<class>`:

- Each entry named `core` (`core`, `<project>/core`) is the framework
  module of the class, imported into each evaluation of the class.
- Each entry named `default` is part of the default selection, which
  an evaluation gets when it passes no `moduleImports`. See
  [Core and default](../concepts/module-classes.md#core-and-default).

### `manifest`

The library manifest records what `mkLib` composed: the registries,
the dependencies, the selected overlays, and where each entry came
from. The registry views under `lib.caisson` and the export
selectors read it.

```
manifest : { _type : "caisson-manifest"; type : "lib";
             name ? str;
             entries : listOf { key : str; opaque : bool; };
             history : listOf event;
             dependencies : attrs; root : nullOr root;
             modules : attrsOf (attrsOf module);
             moduleProjects : attrsOf (attrsOf (nullOr str));
             configs : attrsOf (attrsOf module);
             libOverlays : attrsOf libOverlay;
             libOverlayProjects : attrsOf (nullOr str);
             pkgOverlays : attrsOf pkgOverlay;
             pkgOverlayProjects : attrsOf (nullOr str);
             evalDataDirs : attrsOf (attrsOf path);
             evalDataDirProjects : attrsOf (attrsOf (nullOr str));
             sourceDirs : attrsOf (attrsOf (path | str));
             sourceDirProjects : attrsOf (attrsOf (nullOr str));
             defaultEcosystemSrc : dependencies -> attrs;
             systems : nullOr (listOf str);
             projects : attrs;
             childless : bool; inputs : list; parent : nullOr manifest;
             ancestors : listOf manifest; nearest : attrsOf manifest;
             children : attrs }
```

The manifest is an attribute set that describes the composition.
`mkLib` adds it as the last overlay.

- `name` is the `name` argument, and is absent when the composition
  declares none.
- `entries` lists the selected lib overlays in the order they apply,
  the entries that caisson-core always applies first. An entry is
  `opaque` when its key names no registry entry, as with an overlay
  imported by value. An entry without a key gets the key
  `keyless/<n>`.
- The lib that `mkLib` returns is the full lib of a root declaration.
  So `childless` is false, `parent` is null, and `ancestors`,
  `inputs`, `nearest`, and `children` are empty. The core, bootstrap,
  and registered libs have manifests with `childless = true`. The core
  lib manifest lists only the `caisson-core` entries in `entries`.
- `pkgSets` holds the package configs declared in the `pkgSets`
  argument. Each is the manifest that its configuration returned, with
  the registered manifest as its `parent`.
- `dependencies`, `root`, `defaultEcosystemSrc`, `systems`,
  `projects`, and `configs` are the `mkLib` arguments as given, with
  these changes. `projects` is what the `projects` function returned.
  When a directory pin reader reads a directory inside `root.path` or
  inside `root.outPath`, its pin files are written relative to the
  root. Otherwise `pin.dir` is kept. Each dependency with a `pin` also
  carries `upgrade`, described below.
- `libOverlays`, `modules`, `pkgOverlays`, `evalDataDirs`, and
  `sourceDirs` are the registries.
  Entries from listed projects appear as `<project>/<name>` beside the
  local registrations, and a local entry wins over a project entry of
  the same name.

Each registry records where an entry came from. A lib overlay or
package overlay entry carries `project`. It is null for a local
registration, the project name for an entry from a project,
and `caisson-core` for the lib overlay entries that caisson-core adds
to each composition. `moduleProjects.<class>.<name>` holds the same
for modules, beside the module registry. `libOverlayProjects.<name>`
and `pkgOverlayProjects.<name>` hold it for the lib overlays and the
package overlays, beside their registries.
`evalDataDirProjects.<kind>.<name>` and
`sourceDirProjects.<kind>.<name>` hold it for the eval data
directories and the source directories. The export selectors default
to the entries whose project is null, which are the local
registrations. They read the project from these tables, so they read
no entry. An entry from a project, or an entry that caisson-core adds,
is exported only when a selector names it.

Some entries throw when they are read, such as a stray entry in a
directory that a reader reads, or a file that throws. Such an entry
fails only what reads it: its selection, an export that holds it, and
the `registries` check in the flake that registers it. A flake that
lists the project builds every output that reads no such entry. The
error names the entry and the project that registers it.

Each composition made by `mkLib` carries its manifest, so the library
that a consumer composes carries a manifest that describes that
consumer. The manifest is checked where it is exported. The flake-parts
integration type-checks it and takes the exports and the `flake.modules`
output from it. So an `exported` selection can export an entry from a
project in the same way as an entry registered by hand. A project that
publishes a manifest can check it in its CI.

Each dependency with a `pin`, as every pin reader returns it, carries
`upgrade`, its default updater as `upgrades` declares it in the
`mkLib` call:

```
upgrade : { updater : str;
            args : attrsOf (str | number | bool);
            position : nullOr { project : nullOr str; file : str;
                                line : int; }; }
```

```nix
dependencies.colmena.upgrade = {
  updater = "tag";
  args = { pattern = "^v[0-9.]+$"; };
  position = { project = "my-project"; file = "flake.nix"; line = 42; };
};
dependencies.nixpkgs.upgrade = {
  updater = "native";
  args = { };
  position = null;
};
```

`args` is `{ }` where the entry leaves it out. `position` is the file
and line number where the entry sits in `upgrades`. An entry with no
position, such as an entry in an attribute set that a function built,
takes the position of the `upgrades` attribute. A file inside a source
in the Nix store is written relative to that source, so the
`flake.nix` at the root of a flake is written `flake.nix`. `project`
names the project whose source holds the file
([`projectOfFile`](#projectoffile)), and is null where no source that
the manifest knows holds it.

A dependency that has a `pin` and that `upgrades` does not name
carries `{ updater = "native"; args = { }; position = null; }`. The
null `position` tells that default apart from a declared `native`. A
flake input declared as a `follows` carries that default too. `mkLib`
refuses an `upgrades` entry that names such an input. A flake-parts
configuration nested in the caisson top can add dependencies with its
`dependencies` argument. Such a dependency with a `pin` carries the
same default. A dependency given as a bare path or string, or as an
attribute set with no `pin`, is recorded as it is, without `upgrade`.
There is no pin system to move it. `mkLib` refuses an `upgrades` entry
that names it.

`_type = "caisson-manifest"` marks the attribute set as a manifest.
`manifestOf` recognizes a manifest by it.

`history` lists the events recorded while the lib was built, in stage
order. Each stage begins its history with the history of the stage
before it:

- The core lib records a `layer` event for each `caisson-core` entry,
  then the lib overlay registrations.
- The bootstrap lib adds a `layer` event for each entry that it
  composes and the core lib did not, in the order they apply. These
  are the selected overlays, and any registration that replaces a
  `caisson-core` entry. Such a registration therefore comes after the
  entry it replaces.
- The registered lib adds the `modules`, `configs`, `pkgOverlays`,
  `evalDataDirs`, and `sourceDirs` registrations.
- The full lib adds the `pkgSets` registrations, one per package
  config, such as `pkgSets.default`.

A layer event carries `prev` and `result` as the stage that recorded
it composed them.

```
event : { # [ ] for the root lib and the caisson top
          manifest : listOf { type : str; name : str; };
          type : str;                              # "lib", or the integration
          operation : "registry" | "layer" | "declaration";
          key : str; index : int;                  # index within its operation
          origin : { project : nullOr str; file : nullOr str; };
          prev ? attrs; result ? attrs; }          # layer events only, lazy
```

`origin.project` is the project that registered the entry: the
composition `name` for a local entry, and `caisson-core` for
caisson-core entries. `origin.file` is the file the entry was built
from, where there is such a file. A lib overlay built from a file
records the file as its `origin`. A layer event also keeps the `prev`
and `result` from its overlay call `final: prev: result`. `prev` is the
attribute set that the overlay received, and `result` is the attribute
set it returned. They are the values that the lib was built from, and
nothing reads them until
`definers` does.

Each configuration manifest has a `history` too. A configuration has
a childless manifest, from the evaluation without its children, and a
full manifest, from the evaluation with them.

- In the childless manifest, the history is the parent history, then
  a `declaration` event for each module that the evaluator received,
  in that order.
- In the full manifest, the history is the history in the childless
  manifest, then the events that each child configuration adds after
  the history it began with.

So the history in a child manifest begins with the history in the
parent's childless manifest. The `manifest` field in an event is the
name path to its configuration: the `{ type, name }` of each manifest
from the caisson top down to the configuration. The name path is also
the attribute path to the configuration under `children`, starting
from the caisson top manifest. A configuration evaluated per system
has its system as a segment.

In a `declaration` event, the key says what the module is:

- The ecosystem name, such as `nixos`, marks the ecosystem module
  list. The list is recorded as a single event, with the source and
  the file that the list comes from, such as `nixpkgs` and
  `nixos/modules/module-list.nix`.
- `caisson.<class>` marks the caisson framework module.
  `caisson.<class>.<purpose>` marks each other module that an
  integration adds, such as `caisson.nixos.pkgSet`.
- The registry key, such as `modules.nixos.default`, marks a module
  selected from the registry, and the event records the project that
  registered it. The key holds the whole registry name, so the module
  registered as `modules/flake/dev@shell` is `modules.flake.dev@shell`.
- `configs.<integration>.<name>`, such as `configs.nixos.laptop`, marks
  the configuration module taken from the registry by the configuration
  name. The event records the project and the file that registered it.
- The path marks a module given as a path.
- `inline/<index>` marks any other module. The index is its position
  among the events that the evaluation records. The event records the
  file that the module names, where it names one.

A module recorded as `inline/<index>` was given to the configuration
as a value, through `configModule` or a selection, rather than by a
name. We recommend registering such a module and selecting it by name,
so its history says where it came from.

A file inside a source in the Nix store is written relative to that
source.

A NixOS configuration nested in a colmena configuration gets the
result of the childless evaluation of the colmena configuration. That
result leaves out the nested NixOS configurations, so a configuration
and its parent cannot be written to depend on each other in a loop.

A configuration can set `unsafeCrossChildReferences` for a class in
`caisson.forChildren`, `caisson.forNearestChildren`, or
`caisson.forDirectChildren`. The nested configurations of that class
that the setting applies to then get the result of the full
evaluation of the configuration that sets it, beside the childless
result that their `parent`, `nearest`, and `ancestors` hold. They can
refer to settings in any configuration nested in the configuration
that sets it. Such a nested configuration records in its full
manifest the full manifest from the configuration that sets it, as
`crossChildLevel`, and the name path to that configuration, as
`crossChildLevelPath`. Its full evaluation reads them as
`lib.caisson.evalManifest.crossChildLevel` and
`lib.caisson.evalManifest.crossChildLevelPath`. Its childless
manifest holds null in both fields, and so does every manifest of a
configuration with a class that the setting does not apply to. A
configuration with no class, such as a structural one, has neither
field. Only a configuration that `mkConfiguration` or
`mkDeferredConfiguration` returns gets the full manifest in these
fields. A child declared as a plain function of `{ name, parent }`
receives a parent without the full manifest. A configuration that the
function builds holds null in both fields, even when the setting names
its class. No other field of a manifest holds the full manifest. The
childless manifest is what the children of the configuration get as
`parent`, what their descendants find in `ancestors` and `nearest`,
and the `evalManifest` of the lib in its value. Only the
configurations of the classes the setting names get the full manifest
from caisson. A configuration of another class finds it neither on
the manifest of an ancestor nor in the lib that the value of that
manifest carries. The childless evaluation of a configuration the
setting applies to reads null as its `crossChildLevel`, and what its
children read of its result is built without the full manifest. An
integration that passes the evaluated value of a configuration to
other configurations, as colmena's `nodes` and NixOps4's `members`
do, passes what that value holds. A reader of that value can read the
`crossChildLevel` of that configuration.
caisson-core carries the full manifest
in the closures of `finalizeChild` and `deferChild` in the full
evaluation's lib. They hand it to the configurations they finalize.
An integration's `evaluate` that names `crossChildFull` in its
pattern receives the full manifest of the configuration it evaluates
where that configuration sets `unsafeCrossChildReferences` for some
class. It receives it in the childless evaluation too. Elsewhere it
receives null. When more than one setting applies to a
configuration, the setting through `forDirectChildren` wins over
`forNearestChildren`, which wins over `forChildren`. Within a container,
the nearest parent that sets it wins. A loop among the configurations it
applies to is a Nix infinite recursion.

### `definers`

`definers` says which library overlays define a name in the composed
library. It tells, for example, where `lib.my-project.greet` comes
from.

```
definers : manifest -> listOf str
         -> listOf { key; index; origin; value;
                     position : nullOr { file; line; column; }; }
```

It returns the layers that define an attribute path in the lib, in
the order they apply. The last layer defines the value that the lib
has, and the earlier definitions are shadowed. `value` is what the path
holds after that layer. `position` is where the layer binds the name,
from `unsafeGetAttrPos`. It is kept only when it lies in the file the
layer comes from, so a name that the layer computes, such as with
`mapAttrs`, has no position.

A layer that returns `prev.x // { ... }` passes on the names already
under `x` without defining them. A name counts as passed on when its
binding position is the same in what the layer returned and in what
it received. When neither side has a position, the name counts as
passed on when its value is equal.

```nix
definers lib.caisson.libManifest [ "my-project" "greet" ]
# [
#   {
#     key = "default";
#     value = <function>;
#     position = {
#       file = ".../lib-overlays/default/default.nix";
#       line = 6;
#       ...
#     };
#   }
#   ...
# ]
```

### `manifestOf`

`manifestOf` finds the manifest in the value that a file returns,
such as a caisson top's `default.nix`.

```
manifestOf : any -> nullOr manifest
```

A tool that reads a caisson top without a flake therefore needs only
its `default.nix`. The value may be:

- a manifest, which is returned as it is;
- an attribute set with a manifest under `caisson.manifest`;
- an evaluated configuration with a manifest under
  `config.caisson.manifest`;
- a composed library with the manifests `libManifest`,
  `pkgsManifest`, and `evalManifest` under `lib.caisson`, or a package
  set with them in `pkgs.lib`. The manifest is the last of them that
  is filled in: `evalManifest` if set, else `pkgsManifest`, else
  `libManifest`.

A value carrying none of these returns null.

```nix
manifestOf (import ./.)   # the manifest of a flakeless caisson top
manifestOf lib            # lib.caisson.libManifest
```

### `projectOfFile`

`projectOfFile` names the project whose source holds a file, so a
position recorded in a manifest can say which project the file
belongs to.

```
projectOfFile : libManifest -> (path | str) -> nullOr str
```

It knows the sources that the library manifest knows. A project is
named as the module keys and the `origin` of a history event name it:

- A file under the directory of the `root` is in the project `name`.
  Where the manifest declares no `name`, the file is in no named
  project, and the result is null.
- A file under the `root` of the manifest of a project in `projects`,
  or under the `outPath` of that project, is in the project of the
  name that its manifest declares. Where it declares none, the project
  is the name it is listed under. A project that a listed project
  lists is named the same way, at any depth.
- A file under the `outPath` of a dependency is in the project of the
  name of the dependency.

The longest directory that holds the file decides. The directory of
the root is its `path`, and its `outPath` only where the `path` is
null. A file that no source holds gives null. Bound to a manifest,
`projectOfFile` lists the sources once, so a caller binds it once and
calls it for every file:

```nix
projectOf = lib.caisson.projectOfFile lib.caisson.libManifest;
projectOf ./configs/nixos/laptop/default.nix   # "my-project"
```

caisson writes this project in every position that it records in a
manifest, beside `file` and `line`.

### `namedKeys`

`namedKeys` gives the registry keys that name an entry, by the rule
that gives the entries named `core` and `default` their meaning.

```
namedKeys : libManifest -> str -> listOf str
```

`namedKeys manifest name` is `<project>/<name>` for each project in
the manifest's `projects`, in the order of their names, followed by
`name`. Each registry holds the ones registered in it. The default
selection of library overlays reads its keys from `namedKeys`, and so
do caisson's module selections and package overlay selections. A key
with more than one `/` is not among them. A listed
project `p` that re-exports the `default` of a project `u` it lists
contributes `p/u/default`, and that entry is not named `default` in
the composition that lists `p`.

```nix
lib.caisson.namedKeys { projects = { caisson = caisson; }; } "default"
# [ "caisson/default" "default" ]
```

### `libOverlays`, `pkgOverlays`

These attributes are where a selection finds a registered
[library overlay or package overlay](../concepts/library-overlays.md)
by name. They are the composition's lib overlay registry and package
overlay registry, keyed by registry name.

```
lib.caisson.libOverlays : attrsOf libOverlay
lib.caisson.pkgOverlays : attrsOf pkgOverlay
```

They are read from the library manifest
(`lib.caisson.libManifest.libOverlays` and
`lib.caisson.libManifest.pkgOverlays`), which is the only place
caisson keeps them. Each is named after the `mkLib` argument
that fills it.

- `libOverlays` holds the entries that `mkLib` registered, the entries
  from listed projects as `<project>/<name>`, and the
  `caisson-core/<name>` entries. A `libOverlayImports` selection names
  entries from it.
- `pkgOverlays` holds the package overlay entries that `mkLib`
  registered and those of listed projects. A package config selects
  from it:
  `caisson.nixpkgs.overlays = [ lib.caisson.pkgOverlays.default ];`.

`libOverlays` and `pkgOverlays` are empty in a library that no
`mkLib` call built.

### `ecosystemSrc`

`ecosystemSrc` returns the source tree that a project supplies for an
ecosystem, such as the nixpkgs checkout that NixOS modules come from.
[Ecosystem sources](../concepts/ecosystem-sources.md) describes what
an ecosystem source is.

```
lib.caisson.ecosystemSrc : name -> source | null
```

It takes an ecosystem name and returns the source the composition
supplies for exactly that name. That is the source
`defaultEcosystemSrc dependencies` selects for that name, or else the
source it pins under that name, or else null. The `mkLib` arguments
fix the result.

An overlay that adds names read from a source calls `ecosystemSrc` on
`prev`.
`prev.caisson-core.ecosystemSrc "nixpkgs-lib"` returns the nixpkgs
library source of the flake whose `mkLib` call composes the overlay,
whichever flake registered the overlay. The caisson `nixpkgs-lib`
integration finds its source this way. Such an overlay reads
`prev.caisson-core` and not `prev.caisson`. It can apply before the
caisson overlay that adds the names of `lib.caisson`, and `prev.caisson`
then lacks `ecosystemSrc`.

### `withManifests`

`withManifests` adds the manifest of a package set or a module
evaluation to a library, so code in that library can read which
package set or evaluation it belongs to.

```
lib.caisson.withManifests :
  { pkgsManifest ? nullOr manifest; evalManifest ? nullOr manifest; } -> lib
```

Each stage of a library that `mkLib` builds has `withManifests`. It
rebuilds that stage with the given manifests filled in: the same
entries and the same `libManifest`, composed as a new fixed point.
Code in the library that reads `lib.caisson.pkgsManifest` then
sees the manifest, and `manifestOf` returns it.

The nixpkgs integration uses `withManifests` to fill in
`pkgsManifest` for `pkgs.lib`, and then merges the package-set
libraries of the package set's source over the result. The rebuilt
library has `withManifests` too, and a further call keeps what is
already filled in. Any other name, `libManifest` included, is refused,
and so is any value that is neither a manifest nor null.

A module evaluation fills in `evalManifest` with `withEvaluation`,
which each stage has beside `withManifests`:

```
lib.caisson.withEvaluation :
  { evalManifest : manifest; crossChildLevels : attrs; } -> lib
```

It rebuilds the stage as `withManifests` does. It binds the rebuilt
library's `finalizeChild` and `deferChild` to `crossChildLevels`,
which holds what the evaluation gives the configurations it finalizes
through [`unsafeCrossChildReferences`](#manifest). `mkConfiguration`
builds each evaluation's library with `withEvaluation`.

### `finalizeChild`

`finalizeChild` turns a declared configuration into its manifest by
giving it the name and the parent it was declared under. The
`caisson.children.<integration>` options and `mkLib` call it for each
configuration they hold. See
[Nested configurations](../concepts/nested-configurations.md).

```
lib.caisson.finalizeChild :
  { name : str; parent : manifest; what ? str; } -> configuration -> manifest
```

A configuration gets its name and its parent from the place where it
is declared. So the `mkConfiguration` in an integration returns a
configuration that is called as a function
`{ name, parent }: manifest`. `finalizeChild` calls it and requires a
manifest back:

- `name` is the attribute name under which the parent option holds
  the configuration: `laptop` for
  `caisson.children.nixos.laptop`.
- `parent` is the parent's childless manifest.

A configuration is an attribute set called through `__functor`, as
[`mkConfiguration`](#mkconfiguration) builds it, or a plain function
of `{ name, parent }`. `finalizeChild` first reads the pattern of
either and requires exactly `name` and `parent`. Any other value
declared where a configuration belongs is refused there, with a
message saying what a configuration is. `what` names the declaration
in those messages. A per-system configuration returns its evaluation
results by system. `finalizeChild` gives `{ }` for such a configuration
called where no system is in force
([`mkConfiguration`](#mkconfiguration)). `mkLib` finalizes each
`pkgSets` entry this way, and the `caisson.children.<integration>`
options finalize each of their entries this way. The options hold a
deferred configuration as an entry instead
([Deferred configurations](#deferred-configurations)).

In a full evaluation's library, `finalizeChild` hands a configuration
that `mkConfiguration` built what the evaluation gives it through
[`unsafeCrossChildReferences`](#manifest), attached to the
configuration's parent. The configuration takes that off the parent
before it records the parent, so no manifest holds it.

### `mkConfiguration`

`lib.caisson.mkConfiguration` is the function that an
[integration](../guides/writing-an-integration.md) writes its
`mkConfiguration` with. It describes one module evaluation and what
it records in the manifest. A project declares configurations with
the integration's `mkConfiguration`, not with this one.

```
lib.caisson.mkConfiguration :
  { type     : str                        # the name of the integration
  , evaluate : { lib, manifest } ->
               { value; outputs ? { }; children ? { }; forChildren ? { };
                 forNearestChildren ? { }; forDirectChildren ? { };
                 argsNeeded ? { };
                 discoverArgs ? { system } -> nullOr derivation;
                 record ? { }; events ? [ ]; }
  , class    ? null                       # the module class of the evaluation
  , record   ? { }                        # plain data added to the manifest
    # names of manifest fields read from the `record` evaluate returns
  , recordFromEvaluation ? [ ]
  , perSystem ? false                     # evaluated once per system
    # the system of a configuration evaluated once
  , system   ? null
  , structural ? false                    # no level for forDirectChildren
  } -> configuration
```

It builds the configuration of a module evaluation, which
`finalizeChild` calls with `{ name, parent }`. The configuration
is an attribute set that holds the integration as `type`. It is
called through `__functor`. Reading `type` evaluates nothing of the
configuration. Nothing is evaluated when it is called; the manifest
the configuration returns reads `value`, `outputs`, and `children`
from `evaluate` when they are read.

The other arguments are these:

- `class` is the evaluation's module class, or null for an evaluation
  that has none. The manifest records it as `class`. The additions
  that `forNearestChildren` and `forDirectChildren` make for a class
  connect where a configuration of that class is.
- `record` is plain data that the integration adds to the manifest.
- `recordFromEvaluation` lists the names of fields that the evaluation
  adds to the manifest. Each is read from the `record` that `evaluate`
  returns. A field is null where that `record` leaves it out. The
  names are given beside `evaluate` because a manifest's fields are
  known before anything evaluates. caisson's integrations record a
  configuration's checks and the account of how it selected its
  modules this way.
- `perSystem` is described below.
- `system` is the system that a configuration evaluated once is
  evaluated for, or null for none. The manifest holds it as `system`.
  The configurations nested in it are evaluated for that system only,
  unless it returns `forChildren.systems`. It has to be among the
  systems in force where the configuration is declared. A per-system
  configuration takes its system from there and states none.
- `structural` is true for a configuration that groups the
  configurations nested in it, as caisson's structural integration
  does. The manifest records it as `structural`. Such a configuration
  is no direct child. It gets no `forDirectChildren` additions or
  settings, and it passes them on to the configurations declared in
  it, as a system does. The additions it gives through
  `forDirectChildren` follow those it passes on, and the settings it
  makes there replace those passed down to it.

A name in `record` or in `recordFromEvaluation` that names a field
that `mkConfiguration` writes is refused.

`evaluate` takes `{ lib, manifest }`. An `evaluate` that also names
`crossChildFull` in its pattern receives the configuration's full
manifest where the configuration sets `unsafeCrossChildReferences`
for some class. It receives it in the childless evaluation too.
Elsewhere it receives null.

`evaluate` calls the evaluator on `lib` and returns these attributes:

- `value`, the evaluation result as the evaluator returned it;
- `outputs`, the references that the integration makes into that
  result;
- `children`, the finalized child configurations, by integration and
  then attribute name;
- `forChildren`, `forNearestChildren`, and `forDirectChildren`, what
  the evaluation gives the configurations nested in it (see below and
  [`unsafeCrossChildReferences`](#manifest));
- `record`, the fields that `recordFromEvaluation` names;
- `events`, the events the evaluation records, in the order they
  happened. Each has an `operation`, a `key`, and an `origin` of the
  form `{ project, file }`. One operation is `declaration`, for what
  is handed to the evaluator. The events are read from the childless
  evaluation. The manifest's `history` is its parent's history
  followed by these events. Each event there also carries the
  manifest's name path, the manifest's type, and the event's index
  within its operation. The full manifest's history continues with
  what the configurations nested in it add.
The manifest carries `argsNeeded` and `discoverArgs` from `evaluate`
as well. A configuration whose `evaluate` returns neither takes no
args, and its manifest has an empty `argsNeeded` and a `discoverArgs`
that returns null ([Deferred configurations](#deferred-configurations)).

caisson evaluates a configuration with children twice: a childless
evaluation and a full evaluation. Each returns a manifest, and each
runs on the declaring lib rebuilt with that manifest as
`evalManifest` (`withManifests`).

- The **childless evaluation** leaves out the child configurations.
  Its result has `childless = true` and no `children`.
- The **full evaluation** gives the manifest returned. It carries the
  childless evaluation result as `childlessManifest`, and children
  are finalized against that, so a
  child's `parent` and `nearest.<integration>` are the childless
  manifest of the configuration that declares it.

caisson evaluates a configuration with no children once.

`forChildren` is what the evaluation result gives the child
configurations. It has these fields:

- `extraDefaultModuleImports`, by class a list of selections, each a
  function of a lib returning modules.
- `excludedDefaultModuleImports`, by class a list of selections of the
  same shape. caisson-core hands them down as it hands down the
  additions, and the manifest holds those in force as
  `excludedDefaultModuleImports`. The integration removes their
  modules from the default selection.
- `extraDefaultTags` and `excludedDefaultTags`, by class a list of
  `{ tags; file; }` records. caisson-core hands them down as it hands
  down the selections, and the manifest holds those in force as
  `defaultTags` and `excludedDefaultTags`. The integration computes
  the tags of a configuration from them.
- `defaultPkgs`, which selects the package set its children run on by
  default. It is null when the configuration selects no set.
- `systems`, the systems its children are evaluated for. It is null
  when the configuration lists no systems.

They are read from the childless evaluation result and recorded on
the manifest as `forChildren`. A child configuration inherits the
selections its parent has, extended by what the parent gives in
`forChildren`. Its manifest holds the selections added by the
configurations above it as `defaultModuleImports`, those from the
caisson top first. Each selection is an attribute set
`{ select; file; level; }`:

- `select` is the selection;
- `file` is the file that defines it;
- `level` is the name path to the configuration that added it.

Each configuration extends the selections in turn. So the
configurations nested in the configuration that added a selection get
it, at any depth when it was added through `forChildren`, and so do
their evaluation results for each system.

Both the childless and the full evaluation results carry these
attributes:

- `type`, `name`, and `parent`;
- `ancestors`, the configurations above this one as a list, from the
  outermost down to the parent. It is the parent's `ancestors`, with
  the parent added at the end.
- `nearest`, an attribute set that holds, under each integration
  name, the nearest configuration of that integration above this one.
  It is the parent's `nearest`, with the parent set under its
  integration name. A lib is the start of the chain and has no
  integration, so it is not in `nearest`.
- `inputs`;
- the `dependencies`, `root`, `systems`, `projects`,
  `defaultEcosystemSrc`, `pkgSets`, and registries, taken from the
  parent.

An integration that evaluates a configuration per system passes
`perSystem = true`. caisson then evaluates a declared configuration
for each system its parent evaluates its children for, and finalizing
the configuration returns those evaluation results by system. In the
manifest tree the system sits above the name:

```
flake
└── children.system
    ├── x86_64-linux                     type system
    │   └── children.nixos.hostname2     an evaluation result, with a value
    └── aarch64-linux                    type system
        └── children.nixos.hostname2     an evaluation result, with a value
```

There are as many evaluation results as there are systems its parent
evaluates its children for, also for a single system. Where the parent
evaluates its children for no system, calling the configuration
evaluates nothing. It returns
`{ _type = "caisson-no-evaluations"; type = <integration>; }`, which
`lib.caisson.isNoEvaluations` recognizes. `finalizeChild` gives
`{ }` for it, so the configuration adds no outputs and no children to
its parent. A configuration declared under the
`caisson.children.<integration>` option of another integration is
refused whatever systems are in force, none included. The option
reads `type` from the configuration
([`mkConfiguration`](#mkconfiguration)). A plain function of
`{ name, parent }` holds no `type`, so the option reads the
integration from what calling it returns. That result holds `type`
whatever systems are in force.
Each evaluation result is a manifest as described above. It is named
by its attribute name, such as `hostname2` for
`caisson.children.nixos.hostname2`, and carries its system as
`system`. Its parent is the system, a manifest of type `system`. The parent's full
manifest holds each system under `children.system`, beside the
configurations evaluated once for every system, which stay under
`children.<integration>`.

When a configuration that is evaluated per system is nested in another
configuration that is evaluated per system, the system that its
parent is evaluated for is the default. A home-manager configuration
nested in a NixOS configuration has, by default, an evaluation result
for each evaluation result of the NixOS configuration, for the same
system. Each NixOS evaluation result holds that system in its manifest
as `systems`.

A parent changes this by returning `forChildren.systems`, the systems
its per-system children are evaluated for. A NixOS configuration that
holds an image for another architecture states that architecture
there. A configuration
that is evaluated once can return a list the same way, to narrow what
its children are evaluated for. The list has to come from the systems
allowed where that parent is declared, and a system outside them is
refused.

`finalizeChild` accepts either result, a manifest or the evaluation
results by system.

### `elide`

`elide` gives each configuration or check the shortest name that
still tells it apart from the others. caisson uses `elide` to name the
outputs it publishes and the checks it gathers.

```
lib.caisson.elide : listOf path -> listOf (listOf str)
path = listOf { type : str; name : str; }
```

A path is the list of segments from a caisson top down to a thing,
ending in its name; a system is a segment of type `system`. For each
path, in order, `elide` returns the segments needed to tell the thing
apart from the others, as strings in path order.

It keeps the last segment of every path, and beyond it only the
segments where paths that end in the same name fork. Among those
paths it drops the prefix they share, keeps the segment at which they
first differ, the segment nearest the caisson top that separates them, and
does the same within each branch.

```nix
elide [
  [
    { type = "structural"; name = "a"; }
    { type = "system"; name = "x86_64-linux"; }
    { type = "nixos"; name = "host-1"; }
  ]
  [
    { type = "structural"; name = "b"; }
    { type = "system"; name = "aarch64-linux"; }
    { type = "nixos"; name = "host-1"; }
  ]
  [
    { type = "structural"; name = "a"; }
    { type = "system"; name = "x86_64-linux"; }
    { type = "nixos"; name = "host-2"; }
  ]
]
# [ [ "a" "host-1" ] [ "b" "host-1" ] [ "host-2" ] ]
```

A path that ends at the fork has no segment there, so it keeps its
last segment alone. The paths that go on keep the segment where they
go on. The `toplevel` check of a NixOS configuration `laptop` and the
`toplevel` check of the NixOS configuration `installer` nested in it
fork beneath `laptop`, where the first path ends. So do the NixOS
configuration `laptop` and a NixOS configuration `laptop` nested in
it.

```nix
elide [
  [
    { type = "nixos"; name = "laptop"; }
    { type = "check"; name = "toplevel"; }
  ]
  [
    { type = "nixos"; name = "laptop"; }
    { type = "nixos"; name = "installer"; }
    { type = "check"; name = "toplevel"; }
  ]
  [
    { type = "nixos"; name = "laptop"; }
  ]
  [
    { type = "nixos"; name = "laptop"; }
    { type = "nixos"; name = "laptop"; }
  ]
]
# [
#   [ "toplevel" ]
#   [ "installer" "toplevel" ]
#   [ "laptop" ]
#   [ "laptop" "laptop" ]
# ]
```

A name that is alone stays bare, whatever sits above it, so the system
above a configuration evaluated for a single system drops out. A
segment is kept as its name, or as `type/name` where the branches of
that fork hold the same name under more than one type. A segment is
also kept as `type/name` where its name would make a path in its
branch read the same as a path in another branch of that fork. A path
reads as its kept segments written out with `/` between them. The
segment at that fork is then written as `type/name` in every path in
the branch, and the other branches keep their names. The segments
below that fork are kept by the forks below it.

```nix
elide [
  [
    { type = "nixos"; name = "a"; }
    { type = "nixos"; name = "h"; }
  ]
  [
    { type = "structural"; name = "a"; }
    { type = "nixos"; name = "h"; }
  ]
  [
    { type = "structural"; name = "nixos"; }
    { type = "structural"; name = "a"; }
    { type = "nixos"; name = "h"; }
  ]
  [
    { type = "structural"; name = "nixos"; }
    { type = "structural"; name = "b"; }
    { type = "nixos"; name = "h"; }
  ]
  [
    { type = "structural"; name = "c"; }
    { type = "nixos"; name = "h"; }
  ]
]
# [
#   [ "nixos/a" "h" ]
#   [ "structural/a" "h" ]
#   [ "structural/nixos" "a" "h" ]
#   [ "structural/nixos" "b" "h" ]
#   [ "c" "h" ]
# ]
```

The first fork has four branches: `nixos/a`, `structural/a`,
`structural/nixos`, and `structural/c`. The branches `nixos/a` and
`structural/a` hold the name `a`, so each is kept as `type/name`. The
branch `structural/nixos` holds two paths, which fork again at `a` and
`b`. Kept as `nixos`, its first path would read `nixos/a/h`, as the
first path in the example does. So that branch is kept as
`structural/nixos`, in both of its paths. The branch `c` clashes with
nothing and keeps its name.

Take two paths whose types and names hold no `/`. If they differ in
more than the type of the last segment, they give two names when their
kept segments are written out with `/`. Paths that give the same
name, and how the kept segments are written out, are for whoever
publishes them (`caisson.integrations.publish`).

### `finalizeTop`

`finalizeTop` turns the caisson top's configuration into its
manifest, as `finalizeChild` does for a nested configuration.

```
lib.caisson.finalizeTop : configuration -> manifest
```

A caisson top has no parent that declares it under an attribute. So
its name is the name the composition declares on `mkLib`, absent when
it declares none, and its parent is the lib's manifest. An
integration's `mkTopConfiguration` is this followed by the step that
turns the result into what a tool reads.

### Deferred configurations

A deferred configuration is a configuration whose evaluation waits
for values that a deployment tool supplies after the flake is
evaluated, such as the outputs of the resources that NixOps4
applies. These functions make and finalize one.

```
lib.caisson.mkDeferredConfiguration :
  { type : str; class ? str; record ? attrs;
    configuration : { name, parent, args } -> manifest; }
  -> deferredConfiguration
lib.caisson.deferChild :
  { name : str; parent : manifest; what ? str; }
  -> deferredConfiguration -> entry
lib.caisson.mkArg :
  { cacheable ? bool; type ? str; description ? str; } -> arg
lib.caisson.isDeferred : value -> bool
lib.caisson.isDeferredConfiguration : value -> bool
lib.caisson.isArg : value -> bool
entry = record // { _type = "caisson-deferred"; name; type; class; parent;
                    finalize : { args, argsSource } -> manifest; }
```

The values that the deployment tool supplies are its args. A deferred
configuration is a function of exactly `{ name, parent, args }`, where
a configuration is a function of exactly `{ name, parent }`. The args
are passed to it only through `args`. Apart from that, it is an
ordinary configuration. It is declared under its parent, and it gets
the result of the childless evaluation of its parent, as every
configuration does by default. Its `type` and
`class` are known when the flake is evaluated. So a configuration
above it that
adds modules for the nearest configurations in its class, through
`caisson.forNearestChildren`, adds them to the deferred configuration
as to any other.

`mkDeferredConfiguration` makes a deferred configuration. `type` is
the integration name, and `class` is the module class. `record`
is plain data the entry carries, such as how the entry is published
(`exportsTo`, under
[`mkModuleConfiguration`](#frameworkmodules-mkmoduleconfiguration-ecosystemunit-inecosystem)).
`configuration` returns a manifest. It is refused unless it is a
function of exactly `{ name, parent, args }`, so neither kind of
configuration can be finalized as the other.

caisson cannot finalize a deferred configuration while it evaluates
the parent, because the parent has no args to give. The
`caisson.children.<integration>` options hold the entry that
`deferChild` makes in its place. The entry holds the `record`, the
name, the type, and the class. It holds the parent's childless
manifest as `parent`, and the function `finalize`.
Nothing in the entry is evaluated at flake time. The parent's
`history` and `inputs` leave the entry out, and the entry passes no
registries up. `isDeferred` tells an entry from other values.
`isDeferredConfiguration` tells a deferred configuration from other
values.

`finalize { args, argsSource }` calls the deferred configuration with
its name, its parent, and the args. It returns the configuration
manifest with `argsSource` added. `argsSource` is a function from an
arg path, a list of names, to a sentence saying where the value at
that path came from. A tool with a single source of values passes a
function that ignores the path, such as `_: "NixOps4"`. The manifest
does not carry the arg values. Every caller that finalizes a deferred
configuration calls `finalize`. Those callers are the deployment
tool, a tool that walks the manifest tree ahead of time, and caisson
when it evaluates a parent that was given args.

Every manifest says which args its configuration takes in `argsNeeded`.
`argsNeeded` is an attribute set whose leaves are made by `mkArg`. It
is empty for a configuration that takes no args. `finalize` fills the
args against the `argsNeeded` in the manifest it returns. A given arg
is passed on without being evaluated. An arg the caller did not give
throws `caisson-deferred: needs <path>` when it is read, where
`<path>` is the names in the arg path joined with `.`. A tool reads
that text to learn which arg an evaluation is blocked on. The
evaluation reads `argsNeeded` from its result, so the names at each
level of `argsNeeded` must not depend on the args nested under that
level. Args given as something other than an attribute set, where
`argsNeeded` declares an attribute set of args, fail with an error
that names the path they were given at. That error does not start with
`caisson-deferred: needs`, so a tool reports it as a failure, not as a
missing arg.

`cacheable` says whether a tool may keep a value it found for the arg
in a cache only its user can read. It is false unless the integration
or the user marks the arg. `type` and `description` are optional, for
a tool that checks or shows the args a user gives.

Every manifest also carries `discoverArgs`, a function of
`{ system }`. It returns a derivation whose program prints the args it
finds as JSON on its standard output, shaped like `args`. The program
is built for and run on `system`, the system that the tool running it
runs on. `discoverArgs` returns null where there is no such program,
and it returns null for every configuration whose `evaluate` gives no
`discoverArgs`. A tool reads `discoverArgs` from a finalized manifest,
so it first calls `finalize` with the args it has. A tool keeps only
the leaves marked `cacheable` in its cache.

A finalized configuration gives each of its deferred children their
part of the args it was given, by calling `finalize` on their entries.
It holds the manifests `finalize` returns under `children`. A tool that
walks the manifest tree finds them as it finds any other child.

Each deferred configuration has a separate entry, a separate
`argsNeeded`, and a separate discovery program. Deferred configurations
for different tools can therefore be declared side by side in a flake,
and each entry is finalized separately.

### `importApply`

`importApply` gives a module file the arguments it takes before the
usual module arguments, and returns the module.

```
importApply : freeformModule -> attrs -> module
```

A module given as a path is imported first. The result is
`{ _file = <path>; imports = [ <applied module> ]; }`, so the module
system reports errors against the file. When the module is itself
a wrapper, an attribute set with `_file` and a single entry in
`imports`, `importApply` applies the arguments to the module in
`imports`. It keeps every other wrapper attribute as it is,
such as `_file`, `key`, `options`, and `config`. So the arguments
arrive at the function under a chain of such wrappers. `mkModule`
reads a module given as an attribute set the same way when it applies
the closure.

### `compose`, `resolve`

`compose` composes entries by key. `resolve` resolves an
[ecosystem source](../concepts/ecosystem-sources.md). It tries
`explicit` first, then `defaults`, then `dependencies`. See
[Composing `lib`](../deep-dives/how-lib-is-composed.md) and
the caisson-core documentation.

### `coreEntries`

`coreEntries` gives the caisson-core entries for a composition that
calls `compose` directly, in place of `mkLib`.

```nix
lib.caisson.coreEntries {
  # attribute set: the dependencies of the composition
  dependencies ? { },
  # attribute set: the default source per ecosystem key
  defaultEcosystemSrc ? { },
}
```

It returns the entries by key, `caisson-core/<name>`, bound to those
arguments. `mkLib` composes the same entries into every library it
builds.

### `isManifest`, `isNoEvaluations`

`isManifest` and `isNoEvaluations` tell apart the values that
finalizing a configuration gives.

```nix
lib.caisson.isManifest value
lib.caisson.isNoEvaluations value
```

`isManifest` is true for a manifest, an attribute set with
`_type = "caisson-manifest"`. `isNoEvaluations` is true for what a
configuration evaluated for each system returns where no system is in
force, an attribute set with `_type = "caisson-no-evaluations"`
([`mkConfiguration`](#mkconfiguration)).

### `selectedSourceName`

`selectedSourceName` gives the name of the dependency that a
selection of an ecosystem source returns.

```nix
lib.caisson.selectedSourceName {
  # function of the dependencies: the selection, such as
  # `dependencies: dependencies.nixpkgs`
  selection,
  # attribute set: the dependencies the selection reads
  dependencies,
}
```

It applies `selection` to a copy of `dependencies` in which each
dependency carries its name, and returns the name the result carries.
It returns null for a selection that builds its value in another way,
such as a directory inside a dependency. The copy forces a dependency
only where the selection reads it.
[`ecosystemAccountOf`](#ecosystemaccountof) reads the name of a source
this way.

### `lists`, `attrsets`, `strings`, `functions`

These helpers are what code written on caisson-core needs and
`builtins` lacks. Each behaves as the function with the same name in
the nixpkgs library. With them, such code can be composed in a
library that contains no other library.

- `lists.unique list` is `list` without repeats, each element where
  it first occurs.
- `lists.zipListsWith f first second` applies `f` to the elements of
  the two lists pairwise, as far as the shorter list goes.
- `lists.init list` is `list` without its last element, and
  `lists.last list` is that element. Both refuse the empty list.
- `attrsets.genAttrs names f` is the attribute set with an attribute
  for each name in `names`, whose value is `f` applied to the name.
- `attrsets.filterAttrs predicate set` is `set` with the attributes
  for which `predicate name value` is true.
- `strings.hasInfix infix string` is true when `infix` occurs in
  `string`.
- `functions.functionArgs f` gives the arguments of the pattern of
  `f`, as `builtins.functionArgs` does, and the arguments that
  `functions.setFunctionArgs` recorded on a functor.
- `functions.setFunctionArgs f args` is `f` as a functor whose
  `functionArgs` are `args`.

### `mkExtendedLib`

`mkExtendedLib` composes a list of library overlay entries into a
library, with no `mkLib` call around them.

```
mkExtendedLib : listOf libOverlay -> lib
```

The entries are composed over the empty attribute set, so the library
holds only what they add. Each entry is applied after the entries it
imports, and each key is applied once, as in a selection. The
composition has no registry, so a name given in place of an entry is
refused.

### `types`

- **Source:** `modules/generic/caisson/types.nix` in caisson, published
  by the caisson `integrations` overlay

The option types that the core module declares its options with.
caisson adds them as `lib.caisson.types` in each library that composes
a caisson integration. caisson-core has no `types`, since it is written
with builtins alone and an option type is built on the nixpkgs library.

- `types.libOverlay` is a built library overlay. Its `check` verifies
  the structure recursively. The value must be an attribute set with
  an `overlay` function, and an optional `imports` list whose entries
  are valid `libOverlay` values too.
- `types.pkgOverlay` is a registered package overlay, an attribute set
  with an `overlay` function.
- `types.libOverlays` and `types.pkgOverlays` are the registered
  overlays by name, as a configuration exports them. The definitions
  are joined with `//`, and an entry is checked when it is read.
  Options that hold overlays use them, such as
  `caisson.exports.libOverlays`.
- `types.dataDirs` is the registered directories by kind and then
  name, as a configuration exports them. Each entry is a path or a
  string that names a store path. The definitions are joined kind by
  kind with `//`, and an entry is checked when it is read.
  `caisson.exports.evalDataDirs` and `caisson.exports.sourceDirs` use
  it.
- `types.manifest` is a structural type for the lib manifest that
  caisson-core builds:
  `{ dependencies, root, modules, libOverlays, defaultEcosystemSrc, projects, systems }`.
  The core module reads the manifest of the current evaluation through
  `caisson.manifest`, an option of this type. It does so before it
  computes the exports and the `flake.modules` output from the
  manifest.

```nix
{ lib, ... }:
{
  options.extraOverlays = lib.mkOption {
    type = lib.caisson.types.libOverlays;
    default = { };
  };
}
```

### Overlay imports

An entry in `libOverlays` or `pkgOverlays` states what it imports as
names or as entries, and the registries treat them the same way.

- A name is looked up in the registry of the flake that registers the
  importer. `imports = [ "base" ];` imports an entry from the same
  flake, and `imports = [ "caisson/nixpkgs-lib" ];` imports an entry
  from a consumed project.
- When a project is consumed, its entries become `<project>/<name>`,
  and the names in their imports are renamed the same way. An entry
  that imports another entry from its project is therefore composed
  once.
- Registering under a name replaces that entry for everything that
  imports it.
- Entries built from different files under the same key are refused.

### `pins`

```
lib.caisson.pins.flake        : inputs -> dependencies
lib.caisson.pins.flake-compat : (path | str) -> dependencies
lib.caisson.pins.npins        : (path | str) -> dependencies
```

`pins` holds a reader for each pin system. Each reader reads the pin
files and returns the dependencies by name, as the `dependencies`
argument to `mkLib`. Each dependency is a pinned source tree, in the
form its pin system gives it, so a flake input keeps its outputs. Each
also has `pin`, the record of how it is pinned.

- `pin.system` is `"flake"` from either flake reader and `"npins"`
  from `pins.npins`. It says which tool moves the source.
- `pin.files` is `{ refs; revisions; }`: the file that holds the ref
  and the file that holds the revision, relative to `pin.dir` when
  present and to the flake root otherwise.
- `pin.dir` is the directory holding the pin files, for a reader given
  a directory.
- `pin.url` is the ref as the pin files write it. For a flake input
  that the lock does not name, `pins.flake` reads the ref that
  `flake.nix` declares. That is every input when the flake source
  holds no `flake.lock`, as when Nix locks the flake in memory with
  `--no-write-lock-file`. A relative path, such as `./sub`, is the
  `path:` ref that Nix writes for it in a lock, such as `path:./sub`.
  An input declared without a `url` attribute or ref attributes is an
  indirect ref to its name, such as `flake:nixpkgs`. So is an input
  that only a formal argument of `outputs` names, which Nix locks as
  an input declared without a ref. `pin.url` is null in three cases:
  - for a flake input that follows the flake itself, since neither the
    lock nor `flake.nix` records a ref for the flake;
  - for an input whose declared `follows` path steps into the inputs
    of another input, when the lock does not name it;
  - for an input that the lock does not name and that `flake.nix`
    neither declares in `inputs` nor names as a formal argument of
    `outputs`, such as an input wired by hand into the inputs that
    `callConsumerFlake` passes.
- `pin.rev`, `pin.narHash`, and `pin.lastModified` identify the source
  tree, where the pin system records them.
- `pin.follows` is set for a flake input declared as a `follows`. It
  is the path of input names that the input follows, read from the
  lock, or from `flake.nix` when the lock does not name the input.
  Its source tree is that of the input at the end of the path. The
  empty path, `follows = ""`, is the flake itself, and a path that
  starts with an input declared that way steps into the flake inputs.
- `pin.overridden` is set by `pins.flake` and `pins.npins`. It is true
  when the resolved source tree differs from the pin files. Then
  `pin.url` describes the pin files and not the source tree. For
  `pins.npins`, the cause is that `NPINS_OVERRIDE_<name>` replaced the
  pin. `pins.flake` compares the narHash of the source tree with the
  lock. An `--override-input` that replaced the input is one cause. A
  lock that Nix did not rewrite after `flake.nix` changed the input's
  ref is another cause. That happens in a read-only evaluation or one
  with `--no-write-lock-file`. Nix then resolves the ref that
  `flake.nix` declares, and `pin.url` is the ref that the lock records.
  A relative path input, such as `./sub`, has no narHash in the lock.
  Nix gives it the source information of the flake that declares it.
  `pins.flake` therefore compares its narHash with the narHash of the
  tree that holds that flake. For an input of the flake itself, that
  is the narHash of `self`. For an input that another input declares,
  it is the narHash that the lock records for that input. When that
  input is a relative path input too, it is the narHash of the tree
  that input lies in. `pin.overridden` is false for an input that the
  lock does not name, even when an `--override-input` replaced it. It
  is also false for a relative path input when the tree that holds the
  flake that declares it has no known narHash. That happens when `self`
  has no `narHash`, or when the lock records no narHash for that tree.

`pins.flake inputs` reads the inputs that the Nix flake evaluator
resolved for the flake being evaluated. These are the `inputs` that
its `outputs` function receives. It reads the lock from `self`, so
`inputs` holds `self`. `pins.flake` refuses a value that is not an
attribute set.

`pins.flake-compat` and `pins.npins` take the directory of pin files
as a path value or as an absolute path in a string. For a fetched
tree `src`, `"${src}"` is such a string. Each of the two readers
refuses any other value, including a relative path in a string. The
error names the reader.

`pins.flake-compat ./dir` resolves the `flake.lock` beside a
`flake.nix` in that directory, as flake-compat does. As in Nix, a
relative path input has the source information of the flake that
declares it. It carries the `narHash`, `lastModified`, and `rev` of
that flake where that flake has them. For a relative path input that
the flake in `./dir` declares, the reader has no source information
beyond the directory, so that input's `sourceInfo` is the directory
alone, `{ outPath = ./dir; }`. Its `outPath` is the input's path under
that directory, such as `./dir/sub`. The reader evaluates the flake
`outputs` only for an input that follows the flake in `./dir`. That
input is the flake, with its `outputs`, as in flake-compat.
`pins.flake` and `pins.flake-compat` resolve follows paths in a lock
the same way. A follows path that steps into an input that does not
exist throws an error, and so do follows paths that form a cycle.
Each error names the input and the lock file. The Nix flake evaluator
does not see that `flake.nix` and `flake.lock`, so no
`--override-input` applies to them. The reader works under read-only
evaluation, such as `nix flake check --no-build`. A flake-parts
partition can take its subflake inputs from this reader when the
subflake has a separate lock file.

`pins.npins ./npins` reads `sources.json` format 8. It fetches each
pin as the `default.nix` that npins 0.5.1 and later generate does, so
each pin has the store path that `default.nix` gives it. A `Url` or
`MutableUrl` pin with `unpack = false` and a PyPi pin are fetched as
files, under the store name `source`.
The reader refuses Container pins, which need nixpkgs.

Like that `default.nix`, the reader replaces a pin with a local path
when the environment variable `NPINS_OVERRIDE_<name>` is set. In
`<name>`, each byte of the pin name that is not an ASCII letter or
digit is written as `_`. A non-ASCII character therefore gives one
`_` per byte. The pin `my-lib.v2` is replaced by
`NPINS_OVERRIDE_my_lib_v2`. An absolute value is the path itself. Any
other value is relative to the directory in `PWD`. The pin is not
fetched. The dependency is `{ outPath; pin; }`, with `outPath` the
local path as a path value. Reading `outPath` traces
`Overriding path of "<name>" with "<path>" due to set "NPINS_OVERRIDE_<name>"`,
as npins does. For a replaced pin, `pin` has `overridden = true`,
keeps `url` and `hash` from `sources.json`, and has no `rev` or
`narHash`. A pure evaluation reads no environment variable, so the
override takes an impure evaluation, such as `nix-build` or
`nix eval --impure`.

The `pin` that `pins.flake` gives a flake input has the fixed names
`system`, `files`, `overridden`, `url`, and `follows`. The names are
fixed because, within the `outputs` function, asking which attributes
`self` has forces the outputs being computed. `pin.url` and
`pin.follows` are null where they do not apply. `rev`, `narHash`, and
`lastModified` appear in the `pin` when the input has them.

```nix
# flake.nix outputs
dependencies = caisson.lib.caisson.pins.flake inputs;

# test-only pins beside the pins of the flake
dependencies =
  lib.caisson.pins.flake-compat
    lib.caisson.evalDataDirs.flake-pins.dev-dependencies;

# a flakeless caisson top pinned with npins
dependencies = caisson.lib.caisson.pins.npins ./npins;
```

### `roots`

The root readers say which source tree a project is built from and
where that tree is, as the `root` argument that `mkLib` takes.

```
lib.caisson.roots.flake  : inputs -> path -> root
lib.caisson.roots.git    : path -> root
lib.caisson.roots.mkRoot : attrs -> path -> root
```

`roots` holds the root readers. Each returns a `root` argument for
`mkLib`. A root is
`{ path; outPath; dirty; rev; shortRev; revCount; dirtyRev; dirtyShortRev; lastModified; lastModifiedDate; narHash; submodules; }`.
It names the source tree being built and where it is.

- `path` is the location, as a path value, such as `./.` written in
  the file that calls `mkLib`. `mkLib` reads the registrations under
  it with `conventions`. When a directory pin reader reads a directory
  under it, `mkLib` writes the pin files of that reader relative to
  the root.
- `outPath` is the store path that holds the tree, or the directory
  when `roots.git` reads a directory outside any git working tree.
  `outPath` is required and is never null.
- `dirty` is true for a tree with changes that git does not hold.
- The other fields are the source-info fields that `self` has in a
  flake. The `self` of a clean git flake has `rev`, `shortRev`, and
  `revCount`. The `self` of a dirty one has `dirtyRev` and
  `dirtyShortRev`. Both have `submodules`. The `self` of every kind of
  flake has `lastModified`, `lastModifiedDate`, and `narHash`.

Where the reader has no value for a field, the field is null, except
`dirty`, which is false, and `outPath`, which every reader gives. The
names are fixed and the values are lazy, so reading a name forces
nothing. `roots.mkRoot` refuses `info` that holds no `outPath`. It
also refuses an `outPath` that is null when it is read. `mkLib`
refuses a root whose `outPath` is null when it reads the out path. It
checks no earlier because the root of a flake carries `self.outPath`.
Reading `self.outPath` needs the flake's output names, so a read
recurses when something that determines those names, such as a
registry, depends on it. A read in a check's value does not recurse.

`roots.flake inputs ./.` is the root of a flake, from the `outputs`
function of the `flake.nix` in the directory `./.`. `inputs` is the
set that `outputs` receives, as in `outputs = inputs@{ ... }: ...`.
`pins.flake` takes the same set. `path` is the path given. The other
fields are read from `inputs.self` when they are read. Reading `path`
reads nothing of `inputs`. When `inputs` is not a set that holds
`self`, `roots.flake` refuses it when `outPath`, `dirty`, or a
revision field is read. The error names `inputs.self`.
The location comes from `./.`, not from `self`. In a flake, `self` is
the outputs with the source information beside them. A Nix attribute
set is strict in its names, so reading any attribute of `self` needs
the output names. The output names of a caisson top come from its
registries, so registries read through `self.outPath` would make the
outputs depend on themselves. The evaluation would fail with infinite
recursion.

`roots.git ./.` is the root of a caisson top without a flake that
sits in a git working tree. It needs an impure evaluation. It has the
revision of a clean working tree. For a dirty working tree, it has
`dirty = true` and `dirtyRev`. Its `rev`, `shortRev`, and `revCount`
are then null, since the `self` of a dirty git flake has none of
those three. Its `outPath` is the directory in the copy of the
working tree that Nix fetches. Its `path` is the directory in the
working tree. A file that git does not track is not in the copy.
`roots.git` refuses a value that is not a path value. It also refuses
a directory that holds no file git tracks. That error asks for
`git add`. For a directory outside any git working tree, `roots.git`
gives the directory as both `path` and `outPath`, with no revision.

`roots.mkRoot info path` builds a root by hand, with `path` and the
fields that `info` gives. `info` must hold `outPath`. A root reader
that caisson does not ship can use `roots.mkRoot`.

```nix
# flake.nix outputs
root = caisson.lib.caisson.roots.flake inputs ./.;

# a flakeless caisson top in a git working tree
root = caisson.lib.caisson.roots.git ./.;
```

### `conventions`

`conventions` gives `mkLib` the registry arguments for the layout
that [Repository layout](../layout.md) describes. A project with that
layout need not pass those arguments by hand.

```
conventions : path -> { modules; configs; libOverlays; pkgOverlays;
                        evalDataDirs; sourceDirs; pkgSets; }
```

`conventions path` returns the `mkLib` arguments that the layout
settles for the tree under `path`. Each value is the function that a
`mkLib` call site would otherwise write by hand:

| Name | Value |
| --- | --- |
| `modules` | `lib: lib.caisson.mkModules (path + "/modules")` |
| `configs` | `lib: lib.caisson.mkModules (path + "/configs")` |
| `libOverlays` | `lib: lib.caisson.mkLibOverlays (path + "/lib-overlays")` |
| `pkgOverlays` | `lib: lib.caisson.mkPkgOverlays (path + "/pkg-overlays")` |
| `evalDataDirs` | `lib: lib.caisson.mkEvalDataDirs (path + "/eval-data-dirs")` |
| `sourceDirs` | `lib: lib.caisson.mkSourceDirs (path + "/source-dirs")` |
| `pkgSets` | `lib: lib.caisson.nixpkgs.mkConfigurations { }`, or `default` |

`pkgSets` declares a package config for each configuration registered
in `configs/nixpkgs`. Where that directory registers nothing, it
declares the package config `default`,
`lib.caisson.nixpkgs.mkConfiguration { }`. It does so where the
library composes the nixpkgs integration, a source resolves under the
`nixpkgs` key, and the `mkLib` call declares `systems`. Otherwise it
returns the empty set. It gives the same package configs through
`lib.caisson.mkLib` and through caisson-core's `mkLib`.

`mkLib` applies `conventions` to `root.path`, so a call that passes
`conventions` also passes a `root`. `lib.caisson.conventions` is
`lib.caisson.mkLib`'s default `conventions`. A call that gives a root
whose `path` is not null and leaves `conventions` out gets
`lib.caisson.conventions`. The root can be any directory, whatever
pins it: a flake, a `default.nix` reading `pins.npins`, or a plain
path. A flake calls `mkLib` like this:

```nix
lib = caisson.lib.caisson.mkLib {
  dependencies = caisson.lib.caisson.pins.flake inputs;
  root = caisson.lib.caisson.roots.flake inputs ./.;
  name = "my-flake";
  projects = dependencies: { inherit (dependencies) caisson; };
};
```

The arguments that the layout does not settle stay in the `mkLib`
call: `dependencies` from a pin reader, `root` from a root reader, and
`name`, `systems`, `defaultEcosystemSrc`, `upgrades`, and the
selections. `projects` selects the dependencies that are caisson
projects, which only evaluating each dependency would show.

`conventions = null` turns the default off. The call then registers
only what its registry arguments give. A project can hold a directory
that is unrelated to caisson but has a registry's name, such as
another tool's `modules` directory. That project can turn the default
off or give that registry argument itself. caisson-core's `mkLib` has
no default, so a call to it passes `conventions` to read the layout.

Each function takes its reader from the lib `mkLib` hands it, as the
hand-written form does. Every name is present whatever the root
holds. A name whose directory does not exist registers nothing. A
registry argument that the call gives replaces the value from
`conventions`. To register more in one registry, give that argument.
It can read the root from the library it receives, as
`lib.caisson.root.path`:

```nix
caisson.lib.caisson.mkLib {
  # …
  root = caisson.lib.caisson.roots.flake inputs ./.;
  libOverlays =
    lib:
    lib.caisson.mkLibOverlays (lib.caisson.root.path + "/lib-overlays")
    // {
      extra = lib.caisson.mkLibOverlay ./some/path;
    };
}
```

`lib.caisson.root` is in every library that a `mkLib` argument
receives, the core lib that `libOverlays` receives as well as the
bootstrap lib that `modules` receives.

### `callFlake`, `callConsumerFlake`

These functions evaluate a flake from Nix code with its inputs given
as values, so a test can evaluate a flake without fetching anything.

```
lib.caisson.callFlake : { src, inputs, sourceInfo ? { } } -> flakeOutputs

lib.caisson.callConsumerFlake :
  { path       : path | string   # directory containing flake.nix
  , pool       ? { } : attrs     # inputs resolvable by name
  , overrides  ? { } : attrs     # highest-precedence injections
  , sourceInfo ? { } : attrs     # extra self attrs (lastModified, rev, ...)
  } -> flakeOutputs              # self: inputs, outputs, outPath, _type
```

`callFlake` applies the outputs function in a `flake.nix` to inputs
given as values and fetches nothing. The flake-parts integration
instantiates flake-parts with it.

`callConsumerFlake` evaluates a flake from its source, with inputs
given by hand. A flake can check the flakes under its `tests/` this
way.
As in Nix, the flake has an input for each name that `inputs` declares
and for each formal argument of `outputs` other than `self`. They
resolve by name. `overrides` comes first, then `follows` chains
through the other resolved inputs, then `pool`. An input declared
with `follows = ""` is the flake itself, as in Nix. An input that
does not resolve throws an error that names it. So does an input
whose `follows` is not a string, and so do inputs whose follows
paths form a cycle.
`callConsumerFlake` then passes the resolved inputs to `callFlake`,
which builds `self` as a fixed point and adds the attributes
`inputs`, `outputs`, `outPath`, and `_type`. Nothing is fetched.
Lock files are not read, and `sourceInfo` attributes appear only when
they are given. See [Testing](../testing.md).

The caisson test flakes that measure evaluation cost, under
`tests/eval-weight/` and described under [`eval-weight`](#eval-weight),
call `callFlake` directly.

### `realizeInputs`

`realizeInputs` gives the store path of each input of a flake, the
inputs of its inputs included. A check that evaluates the flake
inside a Nix build, such as a nix-unit check, needs these paths to
see the inputs.

```
lib.caisson.realizeInputs : inputs -> { "<name>/<name>/…" = storePath; }
```

`realizeInputs` takes flake inputs that Nix has already resolved. It
makes sure that each input is present in the Nix store, and it returns
the store path of each input. It does the same for the inputs of each
input, and for the inputs of those, to any depth. "Realize" is the
word Nix uses for making sure a store path is present, as in
`nix-store --realise`.

In the result, each input is named by the list of input names that
leads to it, joined with `/`. The Nix flag `--override-input` takes
names of that form:

```nix
lib.caisson.realizeInputs { inherit (inputs) caisson; }
# => {
#   "caisson" = "/nix/store/…-source";
#   "caisson/caisson-core" = "/nix/store/…-source";
#   "caisson/flake-parts" = "/nix/store/…-source";
#   "caisson/flake-parts/nixpkgs-lib" = "/nix/store/…-source";
#   "caisson/nixpkgs-lib" = "/nix/store/…-source";
# }
```

When inputs follow the same input, that input appears in the result
once under each name that leads to it. The function
leaves out `self`. An input that is a plain source tree has no inputs,
and neither has a store path that the caller writes directly as a
value.

**The problem the function solves.** Some tools evaluate a flake from
inside a Nix build. nix-unit does this when it runs as a flake check.
The check is a derivation. Its builder runs nix-unit, and nix-unit
evaluates the flake that holds the tests.

Nix runs every builder in a sandbox. Inside the sandbox, the builder
can see a path in the Nix store only when the derivation names that
path as a dependency. The rest of the store is hidden from the
builder. The builder also has no network access.

So when nix-unit evaluates the flake and the evaluation needs a flake
input, the evaluation fails. Nix looks for the input in the store and
does not see it, because the derivation did not name it. Nix then
tries to download the input and cannot, because the builder has no
network access. The check fails with the message `unable to download`.

The lock file does not change this. The lock file tells
Nix which revision of the input to use. It does not put a copy of that
revision where the builder can see it.

**How the problem is solved by hand.** nix-unit accepts the flag
`--override-input <name> <store path>` for each input. The flag tells
nix-unit to read the input from that store path and not to fetch it.
The store path is also written in the command that the builder runs,
so the derivation names the store path as a dependency, and the
builder can see it. The flake-parts module that nix-unit provides
writes these flags from the `nix-unit.inputs` option, which is an
attribute set of names and store paths.

The inputs of an input need the same flag. Suppose a test composes
caisson as a project. To do that, nix-unit has to evaluate the caisson
flake. The caisson flake has inputs too, and caisson-core is among
them. Nix looks for caisson-core, does not see it, and the check fails
in the way described above. The flag for an input of an input names
each input on the path: `--override-input caisson/caisson-core <store path>`.

Writing these flags by hand means copying the list of inputs out of
the caisson `flake.lock`, and keeping that copy up to date.
If a name is missing from the copy, nothing reports it until the check
runs and fails inside the sandbox. `realizeInputs` builds the whole
set from the resolved inputs.

**Which inputs to give the function.** Give the function the inputs of
the test flake:

```nix
nix-unit.inputs = lib.caisson.realizeInputs inputs;
```

The result then names each input of the test flake and each input of
those inputs, so the test flake needs no `follows` to point the inputs
of its inputs back at inputs it already lists.

To return the store path of an input, Nix has to fetch that input. The
function therefore fetches every input it is given, and every input of
those inputs, to any depth. It fetches an input even when no test
reads it. For most test flakes that adds a few small sources.

The cost is large when an input exists to gather many others. The
unit test flake in caisson has an input of that kind, `deps`, which pins
everything any caisson test uses. Given all the inputs of that test
flake, the function fetches 24 sources where the unit tests read
6. In that case, give the function only the inputs that the tests
evaluate as flakes, and list the other inputs directly:

```nix
nix-unit.inputs =
  inputs // lib.caisson.realizeInputs { inherit (inputs) caisson; };
```

An input that the test flake declares with `flake = false` has no
inputs as far as the test flake is concerned. Give the function such
an input as a source tree, and not as an evaluated flake, or the
result will name inputs under it that nix-unit reports as matching
nothing. See also [Testing](../testing.md#unit-tests).

**Cycles.** An input can lead back to a flake the walk is already
inside of. A test flake that sets `sub.inputs.parent.follows = "";`
makes the `parent` input of `sub` the test flake itself, and the test
flake again holds `sub` as an input. The function walks each input at
most once along any path of names, and compares inputs by store path.
The function leaves out a name whose input has the store path of an
input the walk is inside of, and does not walk its inputs. It does the
same for an input with the store path of `self` when the argument
holds `self`. The input is already in the result under a shorter
name, or it is `self`, which needs no flag. So `realizeInputs inputs`
gives `sub` and no name under `sub/parent`.
`realizeInputs { inherit (inputs) sub; }` has no `self`, so the
function walks the test flake once, as `sub/parent`, and leaves out
`sub/parent/sub`.

### `modules.<class>."caisson/core"`, `modules.flake."caisson/default"`

`caisson/core` gives every configuration of a class the `caisson.*`
options, such as `caisson.exports`. `caisson/default` in the `flake`
class is caisson's part of the default selection. That selection is
the modules a flake-parts configuration imports when it lists none.
See
[Core and default](../concepts/module-classes.md#core-and-default).

- **Source:** `modules/generic/caisson/` (the core module, with the
  `caisson.*` options), `modules/<class>/core/` for each class, such
  as `modules/nixos/core/` and `modules/structural/core/`,
  `modules/flake/core/` (which also adds the flake mechanics), and
  `modules/flake/default/`

The core module declares the `caisson.*` options that each
evaluation has: the manifest, the registry selectors, and
`caisson.exports`. It is registered as `caisson` in the `generic`
class, which belongs to no integration. Each class has a `core` entry
that imports it. An integration imports the `core` entries in its
class into every evaluation, so every configuration has the core
module, whatever it selects. caisson exports these entries, so a
consumer composition has `caisson/core` in each class.

The registry selectors are `caisson.libOverlays.exported`,
`caisson.modules.<class>.exported`, and `caisson.pkgOverlays.exported`.
Each chooses which registry entries the project exports. Each
defaults to the entries that the project registers itself. An entry
from a listed project (`<project>/<name>`), or an entry that
caisson-core adds to each composition, is exported only when a
selector names it. So a project exports entries from an upstream
project only on purpose, and a consumer takes them from that upstream
project through its `projects`.

The exported entries are in the manifest. The outputs are `modules`
(and `flakeModules`) and `overlays`. `caisson.flakeOutputs.modules`
selects which exported modules the `modules` output holds. `overlays`
holds the exported package overlays as plain nixpkgs overlays. The
exported lib overlays have no output.

`caisson/default` in the `flake` class is the part of the default
selection that caisson provides. It imports `caisson/nixpkgs`,
described below.

### `modules.nixos."caisson/default"`, `modules.homeManager."caisson/nixos-parent"`

These modules set the options that a home-manager configuration
[nested](../concepts/nested-configurations.md) in a NixOS
configuration gets from the NixOS configuration, such as
`home.homeDirectory` from `users.users.<user>.home`.

- **Source:** `modules/nixos/default/`,
  `modules/homeManager/nixos-parent/`; the registered modules that
  `caisson/default` imports are under `modules/generic/`

home-manager has a NixOS module that embeds home-manager
configurations in a NixOS configuration. For each home-manager
configuration, that module sets a few home-manager options from the
NixOS configuration. caisson does not use that NixOS module. A
home-manager configuration nested in a NixOS configuration under
`caisson.children.home-manager` is a caisson configuration, and by
default it gets the same settings from the home-manager module
`caisson/nixos-parent`.

`caisson/default` is the `default` NixOS module caisson registers. A
NixOS configuration imports every registered module named `default`
unless it passes `moduleImports`. This module sets
`caisson.forChildren.extraDefaultModuleImports.homeManager`, which adds
`caisson/nixos-parent` to the modules that the home-manager
configurations nested in the NixOS configuration import by default.
It also imports
[`caisson/home-manager-activation`](#modulesgenericcaissonhome-manager-activation),
which activates those home-manager configurations when the NixOS
system is activated.

`caisson/default` also imports `caisson/activation-marker`, described
under
[drift detection](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift).
With it, a home-manager configuration prints a warning when it is
activated on a system other than the system it was built for.

`caisson/default` also imports
[`caisson/hjem-activation`](#modulesgenericcaissonhjem-activation), which
activates the hjem configurations nested in the NixOS
configuration, and adds
the hjem module
[`caisson/nixos-parent`](#moduleshjemcaissonnixos-parent) to the modules
those configurations import by default.

`caisson/default` also imports `caisson/profile-activation`, described
under [profiles](#profiles-caissonprofile-activation). It activates the
profile of each nvf, nixvim, or nemacs configuration nested in the
NixOS configuration.

`caisson/default` also defines `networking.hostName` as the attribute
name under which the NixOS configuration is declared, at `mkDefault`
priority. So the NixOS configuration declared as
`caisson.children.nixos.nas-1` sets the host name `nas-1`, and
a host name that its modules set replaces it. A NixOS host name
has no dots, so a name with dots is split at its first dot. The NixOS
configuration `caisson.children.nixos."db.example.org"` gets the
host name `db` and `networking.domain` `example.org`, also at
`mkDefault` priority. A NixOS
configuration with no name keeps NixOS's default. So does a NixOS
configuration evaluated without NixOS's networking module, as the
minimal NixOS evaluator does.

`caisson/nixos-parent` sets these home-manager options:

| home-manager option | Value |
| --- | --- |
| `home.homeDirectory` | `users.users.<user>.home` of the NixOS configuration, when the NixOS configuration declares that account |
| `home.uid` | `users.users.<user>.uid` of the NixOS configuration, when the NixOS configuration declares that account and its `uid` is set |
| `nix.enable` | `nix.enable` of the NixOS configuration |
| `nix.package` | `nix.package` of the NixOS configuration, when the NixOS configuration has Nix enabled |
| `submoduleSupport.enable` | `true`, which home-manager reads to tell that a NixOS configuration activates the home-manager configuration |
| `submoduleSupport.externalPackageInstall` | [`caisson.useUserPackages`](./options.md#caissonuseuserpackages) of the home-manager configuration, `false` by default |
| `home.packages` | home-manager's command-line program, when the home-manager configuration sets `programs.home-manager.enable` |

`<user>` is the `home.username` that the home-manager configuration
sets.

A NixOS configuration whose user is managed by systemd-homed has no
entry for that user in `users.users`. For such a home-manager configuration,
`nixos-parent` leaves `home.homeDirectory` and `home.uid` alone, and
the home-manager configuration sets its home directory itself. The
NixOS configuration refuses such a home-manager configuration unless
it lists the user in
[`caisson.home-manager.activation.usersDeclaredElsewhere`](./options.md#caissonhome-manageractivationusersdeclaredelsewhere).

home-manager leaves its command-line program out of a home-manager
configuration that has `submoduleSupport.enable` set. `nixos-parent` puts it back, because
the program is how the user runs `home-manager switch`.

A NixOS configuration or a home-manager configuration can take
`nixos-parent` out:

- A NixOS configuration that passes `moduleImports` selects its
  modules itself. It does not import `caisson/default`, and then no
  home-manager configuration nested in that NixOS configuration gets
  `nixos-parent` from caisson.
- A home-manager configuration that passes `moduleImports` selects
  its modules itself, and then that home-manager configuration does
  not get `nixos-parent`.

Each can keep it while selecting its other modules. The NixOS
configuration lists `caisson/default`, which is a NixOS module, in its
selection. The home-manager configuration lists
`caisson/nixos-parent`, which is a home-manager module, in its
selection.

`nixos-parent` reads the settings of the nearest NixOS or
system-manager configuration above the home-manager configuration
from the home-manager manifest. So only a home-manager configuration
with a NixOS or system-manager configuration above it can import it. A
system-manager configuration gives it to its home-manager
configurations through
[`caisson/default`](#modulessystemmanagercaissondefault) in the
`systemManager` class.

In a NixOS evaluation whose library is not a caisson composition,
`caisson/default` defines nothing, as the core module declares
nothing there.

### `modules.generic."caisson/home-manager-activation"`

This module activates the home-manager configurations nested in a
NixOS or system-manager configuration when that configuration is
activated.

- **Source:** `modules/generic/home-manager-activation/`

It is registered in the `generic` class. `caisson/default` for the
`nixos` class imports it, so a NixOS configuration has it unless it
passes `moduleImports`.
`caisson/default` for the `systemManager` class imports it too.

Activating a home-manager configuration means running the `activate`
script in its activation package as its user. The script links the
home-manager files into the home directory and installs the packages.
This module writes a systemd unit for each home-manager
configuration, so that a switch to a new NixOS generation also
applies the home-manager configurations nested in the NixOS
configuration. caisson does not use home-manager's NixOS module for
this.

**Which home-manager configurations.** The module activates the
home-manager configurations that the NixOS configuration exports.
Those are the home-manager configurations nested in the NixOS
configuration, directly or through a structural configuration, that
its `caisson.exported.home-manager` selector selects. The module
leaves out:

- A home-manager configuration nested in a second NixOS configuration,
  which is nested in this NixOS configuration. The inner NixOS
  configuration activates that home-manager configuration.
- A home-manager configuration evaluated for a system other than the
  system this NixOS configuration is evaluated for.

**The user account.** The module expects the NixOS configuration to
declare an account in `users.users` for the user of each home-manager
configuration. A home-manager configuration whose user has no account
there is refused, with an assertion that names the home-manager
configuration and the user. Such a home-manager configuration is
usually a mistake: a misspelled user name, or a home-manager
configuration nested in the wrong NixOS configuration.

Some accounts are provided by something other than `users.users`. An
account that systemd-homed manages is such an account. systemd-homed
keeps the account record, the NixOS configuration must not declare it a
second time, and its home directory is mounted only at login. The
option
[`caisson.home-manager.activation.usersDeclaredElsewhere`](./options.md#caissonhome-manageractivationusersdeclaredelsewhere)
lists the users that have such an account. A home-manager
configuration for a listed user is not refused.

**Which unit.** The unit depends on what provides the user account.

| | Account in `users.users` | User listed as declared elsewhere |
| --- | --- | --- |
| Unit | system unit `home-manager-<user>` | user unit `home-manager-<user>` |
| Runs | during boot, as that user, before users can log in | when the service manager for that user starts, at login |
| Restricted by | `User=<user>` | `ConditionUser=<user>` |
| Waits for | the home directory, and the Nix daemon socket | the home directory |

`<user>` is the `home.username` that the home-manager configuration
sets.

The system unit is the unit home-manager's NixOS module writes.

**The home-manager profile.** The system unit and the user unit run
`activate` with no driver version. home-manager calls that the legacy
behavior: the script also updates the home-manager profile. The user
can then run `home-manager switch` and
`home-manager generations` on the same profile. home-manager's NixOS
module passes `--driver-version 1`, which leaves the profile alone.

**The home-manager packages.** By default the `activate` script also
installs the home-manager packages, `home.path`, into
`~/.nix-profile`. A home-manager
configuration that sets
[`caisson.useUserPackages`](./options.md#caissonuseuserpackages)
leaves its packages to the NixOS configuration. The module then installs
`home.path` in `/etc/profiles/per-user/<user>`, which NixOS builds as
part of the system:

| | Account in `users.users` | User listed as declared elsewhere |
| --- | --- | --- |
| How | `home.path` is added to `users.users.<user>.packages`, as home-manager's NixOS module does with `home-manager.useUserPackages` | the module builds `/etc/profiles/per-user/<user>` from `home.path`, as NixOS builds it from `users.users.<user>.packages` |

The module also adds `/etc/profile.d` to `environment.pathsToLink`, so
the profile holds the file with the home-manager session variables. A
system-manager configuration refuses a home-manager configuration
that sets the option. The module reads where the profile is and what
it holds from the profile adapter that the home-manager configuration
records as `activation.profileAdapter` on its manifest, which
`topside profile list` prints too.

**Home-manager configurations that share a user.** A NixOS configuration that would
activate more than one home-manager configuration with the same
`home.username` fails an assertion. The message names the user and
the home-manager configurations. Give one of the home-manager
configurations a different `home.username`, or leave one out with
`caisson.exported.home-manager`.

**Where the module defines nothing.** The module reads the
home-manager configurations from the full evaluation of the NixOS
configuration, so it defines nothing in the childless evaluation. It
also defines nothing in a NixOS evaluation result that declares no
systemd options. The nixos-minimal integration produces such an
evaluation result, and a system built from it cannot run units.

### `modules.generic."caisson/hjem-activation"`

This module activates the hjem configurations nested in a NixOS or
system-manager configuration when that configuration is activated.

- **Source:** `modules/generic/hjem-activation/`

It is registered in the `generic` class.
`caisson/default` for the `nixos` class imports it, so a NixOS
configuration has it unless it passes `moduleImports`.
`caisson/default` for the `systemManager` class imports it too.

Activating a hjem configuration means applying its manifest with the
hjem CLI. The CLI links the files for the user, and removes the files
from the previous generation. The system keeps the manifest for that
generation in `/var/lib/hjem/manifest-<user>.json`. The module writes
the units that the hjem NixOS module writes, under the same names:

| Unit | Runs |
| --- | --- |
| `hjem-prepare` | creates `/var/lib/hjem` |
| `hjem-activate@<user>` | as the user, links the files in the new manifest |
| `hjem-reload@<user>` | as the user, reloads the systemd user units that the change touched, when the service manager for the user is running |
| `hjem-update-state@<user>` | stores the new manifest in `/var/lib/hjem` |
| `hjem-cleanup` | removes the stored manifests for users that the new generation does not activate |

The target `hjem` requires all of these units. It starts during boot,
and on each switch to a new NixOS generation. Each instance runs the
CLI from the hjem configuration for its user. The units link with the
hjem CLI, and back up a file they replace with the prefix `.backup-`.
The hjem NixOS options for another linker, for `systemd-tmpfiles`, and
for `clobberByDefault` have no counterpart here. A hjem configuration
sets `clobberFiles` itself.

For each user, the module also adds `packages` to
`users.users.<user>.packages`, and keeps `extraDependencies` in the
system closure.

**Which configurations.** The module activates the hjem configurations
that the NixOS configuration exports and that are enabled. It leaves
out a hjem configuration nested in a second NixOS configuration, which
is nested in this NixOS configuration. It also leaves out a hjem
configuration evaluated for another system.

A NixOS configuration that would activate more than one hjem
configuration with the same `user` fails an assertion that names the
user. A hjem configuration whose user has no enabled account in the
NixOS `users.users` fails an assertion that names the hjem
configuration and the user, whichever modules the hjem configuration
selects.

The module defines nothing in the childless evaluation, and nothing in
a NixOS evaluation result that declares no systemd options, such as a
nixos-minimal evaluation result.

### `modules.hjem."caisson/nixos-parent"`

This hjem module gives a hjem configuration nested in a NixOS
configuration the user's home directory from the NixOS configuration.

- **Source:** `modules/hjem/nixos-parent/`

A NixOS configuration adds it, through `caisson/default`, to the
modules that its nested hjem configurations import by default. It
sets `directory` to `users.users.<user>.home` from the NixOS
configuration, at `mkDefault` priority. When the NixOS configuration
has no account for the user, reading `directory` fails
with a message naming the user, and
[`caisson/hjem-activation`](#modulesgenericcaissonhjem-activation)
refuses the hjem configuration.

A hjem configuration that passes `moduleImports` gets this module only
if its list names it. The module reads the settings of the nearest
NixOS or system-manager configuration from the hjem manifest. So only a
hjem configuration with a NixOS or system-manager configuration above it
can import it. By default, a system-manager configuration gives it to
its hjem configurations through
[`caisson/default`](#modulessystemmanagercaissondefault) in the
`systemManager` class.

### Drift detection: `caisson/activation-marker`, `modules.homeManager."caisson/activation-drift"`

A home-manager configuration nested in a NixOS configuration warns
when it is activated by hand after being built for a different version
of the NixOS configuration. The same holds for other configurations
with an activation that are nested in a configuration with an
activation.

- **Source:** `modules/generic/activation-marker/` (imported by the
  `default` modules of `nixos`, `darwin`, and `systemManager`),
  `modules/homeManager/activation-marker/`,
  `modules/hjem/activation-marker/`,
  `modules/homeManager/activation-drift/`, and `activatingAncestorOf`,
  `markerOf`, `checkedAncestorsOf`, `activatedApartOf`, `checksMarkerOf`,
  `driftCheckOf`, and `standaloneActivationOf` in
  `lib-overlays/integrations/activation.nix`

The NixOS configuration activates the home-manager configurations
nested in it. The user can also activate such a home-manager
configuration by hand, with `home-manager switch`, which builds the
home-manager configuration from the source the user has checked out.
In that source, the NixOS configuration can differ from the version
that is applied. This happens when the user changed the NixOS
configuration and has not switched to it yet, or when the checkout is
older than the applied version. A home-manager configuration reads
settings from its NixOS configuration, so it was then built for a
version of the NixOS configuration other than the version that is
applied.

**The activation and the standalone activation.** A drift check
belongs to an activation, not to a configuration. When the NixOS
configuration activates its home-manager configuration, the
home-manager configuration was built for the NixOS configuration being
applied, and there is nothing to check. So a nested configuration with
an activation has the activations `activationPackage` and
`standaloneActivationPackage`.

- `activationPackage` is the activation without a check. A
  configuration above runs it when that configuration is activated. A
  configuration above activates a hjem configuration with the units of
  its `hjem-activation` module instead.
- `standaloneActivationPackage` runs the drift check and then
  `activate` from `activationPackage`. This is what a caisson top
  publishes, and what `home-manager switch` runs.

For a configuration with nothing above it to check,
`standaloneActivationPackage` is `activationPackage`.

| Integration | Published standalone activation |
| --- | --- |
| `home-manager` | `homeConfigurations.<name>.activationPackage`, which `home-manager switch` builds and runs |
| `hjem` | `hjemConfigurations.<name>.caisson.activationPackage`, whose `activate` checks for drift and then runs `activate` from `activationPackage` |
| `nixvim` | `nixvimConfigurations.<system>.<name>.activationPackage`, beside `profile` |
| `nvf`, `nemacs` | `configurations.<integration>.<name>.activationPackage`, beside `profile` |

`hjem standalone switch --flake` reads `manifest` and `packages` and
runs no step a configuration can add. Run directly, it does not check
for drift. Run the published `activate` instead.

For a home-manager configuration, `activationPackage` and
`standaloneActivationPackage` record the same generation. The
standalone activation leaves out `gen-version`, so
`home-manager switch` does not set the profile itself. The standalone
activation runs `activate` from the activation package without
`--driver-version`. That
`activate` sets the profile to the activation package, as it does when
a NixOS configuration runs it.

**Which configurations are checked.** An integration whose
configurations are activated passes `activation` to
`mkModuleConfiguration`, and the manifest records it. It names the
configuration identity and the marker path, each computed from a
manifest.

| Integration | Identity | Marker |
| --- | --- | --- |
| `nixos`, `nix-darwin`, `system-manager` | the system, `toplevel` | `/etc/caisson/marker.json` |
| `home-manager` | the activation package | `$HOME/.local/state/caisson/markers/home-manager-<name>.json` |
| `hjem` | the manifest file | `.local/state/caisson/markers/hjem-<name>.json` in the user's directory |
| `nvf`, `nixvim`, `nemacs` | the program | beside its profile; no configuration is nested in such a configuration to check it |

Only the configuration where an activation starts checks for drift.
The configurations nested in it are part of the same activation and
check nothing. The standalone activation checks every configuration
with an activation above it, up to and including the first NixOS,
nix-darwin, or system-manager configuration (`checkedAncestorsOf`).
Such a configuration is applied on the computer it describes. A
configuration above it, such as a NixOS configuration that builds an
image of it, is applied on another computer.

Settings in `caisson.forChildren` take effect in grandchildren too, so
the check covers every configuration above, up to the first NixOS,
nix-darwin, or system-manager configuration. A NixOS configuration can
add to the default modules of an nvf configuration nested in a
home-manager configuration. That changes the nvf configuration without
changing the home-manager configuration.

For a NixOS configuration with a home-manager configuration, which has
an nvf configuration:

| Activation | Checks, under a structural or flake-parts caisson top | Checks, with the NixOS configuration as the caisson top |
| --- | --- | --- |
| a NixOS switch | nothing | nothing |
| `home-manager switch` | the NixOS configuration | not published, so there is no such activation |
| the nvf standalone activation | the home-manager configuration and the NixOS configuration | not published, so there is no such activation |

A configuration is only activated apart from the configurations above
it through what a caisson top publishes (`activatedApartOf`). A
structural or flake-parts caisson top publishes the configurations
exported to it, with their standalone activations. A caisson top that
is published under a name itself, such as a NixOS or a hjem
configuration, publishes none of the configurations nested in it.
Those configurations are activated only by an activation that starts
above them, so they check nothing. The configurations above them write
no marker for them. The `caisson.exported.<integration>` selectors of
the configurations in between are not read, so a configuration that a
selector leaves out counts as published.

A per-user marker is named by `$HOME` and not by `$XDG_STATE_HOME`,
because a system unit and a shell that the user runs may see
`$XDG_STATE_HOME` differently, and each must find the same file.

The identity is computed from the childless evaluation result, which
leaves out the child configurations. A change to a home-manager
configuration leaves the NixOS identity the same, and a change to
anything else about the NixOS configuration changes it.

**The marker.** The `default` module in each of these classes imports
its `caisson/activation-marker`. When the standalone activation of a
nested configuration checks the configuration (`checksMarkerOf`), the
activation of the configuration writes a digest into the marker, as
`{ "identity": "<digest>" }`. The digest is the SHA-256 digest of the
store path of the identity. Computing the store path forces the
childless evaluation result and builds nothing. The digest
names no store path, so the marker depends on nothing and cannot be
read as a path. A configuration that imports
`caisson/activation-marker` writes the marker this way:

- A NixOS, nix-darwin, or system-manager configuration writes the
  marker with `environment.etc`.
- A home-manager configuration writes it with an activation step after
  its files are linked.
- A hjem configuration adds it to its files.

The marker is not written in the childless evaluation. It is not
written in a NixOS evaluation result without `environment.etc`, which
the nixos-minimal integration can produce.

**The check.** `driftCheckOf` is the shell text of the check. For each
configuration it checks, it compares the marker of that configuration
with the digest of its identity, as this configuration was built for
it. The digest is computed from the same childless evaluation result,
through the manifest. The check prints a warning to standard error
when they differ, or when the marker does not exist. It does not stop
the activation. `standaloneActivationOf` builds the standalone
activation from the check and `activationPackage`. In the nested
configuration, the
[`caisson.drift.warn`](./options.md#caissondriftwarn) option leaves
the check out.

**Profiles a switch sets.** For a NixOS configuration, the identity
leaves out its nested home-manager configurations. A NixOS configuration
that installs home-manager packages with
[`caisson.useUserPackages`](./options.md#caissonuseuserpackages) writes
another field into its marker, `profiles`. For each such home-manager
configuration, under its marker file name, it holds the digest of the
`home.path` that the NixOS configuration installed:
`{ "identity": "<digest>", "profiles": { "home-manager-<name>.json": { "packages": "<digest>" } } }`.
`lib.caisson.integrations.profilesSetBySystemConfiguration` reads
these digests from the home-manager profile adapter. The check in
the home-manager configuration also compares the digest with its
`home.path`, and prints a warning when they differ. A
`home-manager switch` of a version other than the version that the
NixOS configuration installed then says that the packages are those
the NixOS configuration installed. A NixOS
configuration without such a home-manager configuration writes the
marker with `identity` alone.

**Cost.** Computing the identity forces the childless evaluation of
the configuration above: a second evaluation, without its child
configurations. A configuration whose marker no standalone activation
checks writes no marker, and does not pay for the second evaluation.
The activation that a configuration runs for its nested configurations
holds no digest. So evaluating a NixOS system forces the childless
evaluation only when the NixOS configuration writes its marker.

### `modules.darwin."caisson/default"`

- **Source:** `modules/darwin/default/`,
  `modules/homeManager/darwin-parent/`, `modules/hjem/darwin-parent/`,
  `modules/darwin/home-manager-activation/`,
  `modules/darwin/hjem-activation/`,
  `modules/darwin/profile-activation/`,
  `modules/generic/activation-marker/`

`caisson/default` is the `default` darwin module caisson registers. A
nix-darwin configuration imports every registered module named `default`
unless it passes `moduleImports`. It holds the modules a nix-darwin
configuration needs for its nested home-manager, hjem, nvf, nixvim,
and nemacs configurations. It imports
[`caisson/home-manager-activation`](#modulesdarwincaissonhome-manager-activation)
and [`caisson/hjem-activation`](#modulesdarwincaissonhjem-activation)
in the `darwin` class, the darwin module `caisson/profile-activation`,
described under [profiles](#profiles-caissonprofile-activation), and the
`generic` module `caisson/activation-marker`, described under
[drift detection](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift).

It adds the home-manager module `caisson/darwin-parent` to the modules
that the home-manager configurations nested in the nix-darwin
configuration import by default, and the hjem module
`caisson/darwin-parent` to those of the hjem configurations. They set
what home-manager's and hjem's nix-darwin modules set from the
nix-darwin configuration:

| Module | Option | Value |
| --- | --- | --- |
| home-manager `darwin-parent` | `home.homeDirectory` | `users.users.<user>.home` of the nix-darwin configuration, when the nix-darwin configuration declares that account and sets its `home` |
| | `home.uid` | `users.users.<user>.uid` of the nix-darwin configuration, when it is set |
| | `nix.enable`, `nix.package` | those of the nix-darwin configuration |
| | `submoduleSupport.enable` | `true` |
| | `home.packages` | home-manager's command-line program, when the home-manager configuration sets `programs.home-manager.enable` |
| hjem `darwin-parent` | `directory` | `users.users.<user>.home` of the nix-darwin configuration, at `mkDefault` priority |

nix-darwin leaves `users.users.<user>.home` at `null` until the
nix-darwin configuration sets it. When the nix-darwin configuration
declares no account for the user, or the account sets no `home`,
reading the home-manager `home.homeDirectory` or the hjem `directory`
fails with a message that says whether the nix-darwin configuration
is missing the account or its `home`. The hjem module also refuses
such a user with an assertion, which covers a hjem configuration that
sets `directory` itself. An account without `uid` is accepted, and
the home-manager `home.uid` stays unset, as with home-manager's
nix-darwin module.

#### `modules.darwin."caisson/home-manager-activation"`

This darwin module activates the home-manager configurations nested
in a nix-darwin configuration when `darwin-rebuild switch` runs.
`caisson/default` imports it. A step of its `postActivation` script
runs the `activate` script of each home-manager configuration as its
user, through `launchctl asuser` and `sudo`, as the home-manager
module for nix-darwin does. So `darwin-rebuild switch` applies the
home-manager configurations.

The module refuses these with an assertion:

- a home-manager configuration whose user has no account in
  `users.users`;
- a home-manager configuration whose user has an account that sets no
  `home`, which also covers a home-manager configuration that sets
  `home.homeDirectory` itself;
- more than one home-manager configuration for the same user.

The step runs `activate` with no driver version, as caisson's NixOS
activation does. The script then also updates the home-manager
profile, so the user can run `home-manager switch` on the same
profile. home-manager's nix-darwin module passes `--driver-version 1`,
which leaves the profile alone.

#### `modules.darwin."caisson/hjem-activation"`

This darwin module applies the hjem configurations nested in a
nix-darwin configuration, at login and when the system is activated.
`caisson/default` imports it. It writes the launchd agents that the
hjem module for nix-darwin writes, with the same labels and scripts:

| Agent | Runs |
| --- | --- |
| `org.hjem.activate` | at login and when the system is activated, as the user: applies the manifest for the user, with the state in `~/Library/Application Support/Hjem` |
| `org.nix.link-nix-apps` | the same: links the applications in the packages for the user into `~/Applications/Nix User Apps` |

Each agent exits for a user that no hjem configuration in the
nix-darwin configuration names. For another user, it runs the CLI
from the hjem configuration for that user. For each user, the module
also adds `packages` to `users.users.<user>.packages`. It lists
`extraDependencies` in `/etc/hjem/extra-dependencies`, which keeps
them in the system. A hjem configuration whose user has no account in
the nix-darwin `users.users`, or an account without a home directory,
fails an assertion that names the hjem configuration and the user.

The module differs from hjem's nix-darwin module in where it declares
the agents and in how it applies the files at an activation:

- It declares the agents in `launchd.agents`. nix-darwin installs those
  in `/Library/LaunchAgents`, where launchd loads them for every user
  who logs in. hjem's nix-darwin module declares them in
  `launchd.user.agents`, which nix-darwin installs for
  `system.primaryUser` alone, and it requires the nix-darwin
  configuration to set `system.primaryUser`.
- It applies the files for each logged-in hjem user from
  `postActivation`. nix-darwin runs `postActivation` after it installs
  the agents for the new generation. nix-darwin loads the agents in
  `/Library/LaunchAgents` as root, which loads them into no session.
  So a user who is logged in when the system is activated has the
  agents of the generation that was current at login, or none. For
  each such user, the step does these things in order:
  1. It removes the agents from the session that the user is logged
     in to.
  2. It runs the agent programs for the new generation as the user,
     so the files are applied before the activation returns.
  3. It loads the agents for the new generation into the session.

  A user who is not logged in gets the agents at the next login.
  The hjem module for nix-darwin restarts the activation agent from an
  activation step that nix-darwin does not run. It restarts the
  applications agent from a step that runs before the agents are
  installed.

### Profiles: `caisson/profile-activation`

These modules put the program that an nvf, nixvim, or nemacs
configuration builds into a Nix profile. They update the profile when
the configuration's parent is activated.

An nvf, nixvim, or nemacs configuration is a program a person runs.
An nvf configuration nested in a home-manager configuration has a
separate activation, as a home-manager configuration nested in a NixOS
configuration does. By default, the configuration it is nested in runs
that activation each time that configuration is activated.

- **Source:** `modules/generic/profile-activation/` (imported by the
  `default` modules of `nixos` and `systemManager`),
  `modules/darwin/profile-activation/`,
  `modules/homeManager/profile-activation/`,
  `modules/hjem/profile-activation/`, and `profileOf`,
  `profilesActivatedBy`, and `profileClashAssertionOf` in
  `lib-overlays/integrations/activation.nix`

**The profile.** The configuration has the outputs `activationPackage`,
`standaloneActivationPackage`, and `profile`. The `activate` script
from `activationPackage` points a Nix profile at the program with
`nix build --no-link --profile`. That also makes the profile a
garbage-collector root. The `activate` script from
`standaloneActivationPackage` first checks for
[drift](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift)
against the configurations above. A caisson top publishes
`standaloneActivationPackage` as `activationPackage`. When the
profile already points at the program, `activate` changes nothing, so
activating the same generation again adds no generation. The profile
keeps its generations, so it can be rolled back with
`nix-env --profile <path> --rollback`.

| Nested in | Profile | Activated by |
| --- | --- | --- |
| a NixOS or system-manager configuration | `/nix/var/nix/profiles/caisson/<kind>/<name>` | the unit `caisson-profile-<kind>-<name>`, as root, wanted by `multi-user.target` |
| a nix-darwin configuration | the same | a step of `postActivation`, as root |
| a home-manager configuration | `$HOME/.local/state/caisson/profiles/<kind>/<name>` | a step in the home-manager activation, after its files are linked |
| a hjem configuration nested in a NixOS configuration | the same | the unit `caisson-profile-<user>-<kind>-<name>` of the NixOS configuration, as the user, after `hjem-activate@<user>`, wanted by `hjem.target` and part of it |
| a hjem configuration nested in a system-manager configuration | the same | the unit `hjem-activate@<user>` of the system-manager configuration, as the user, after it applies the files for the user |
| a hjem configuration nested in a nix-darwin configuration | the same | a step of `postActivation`, as the user, after the hjem agents are restarted |
| a hjem configuration with no NixOS, nix-darwin, or system-manager configuration above it, on Linux | the same | the systemd user service `caisson-profiles` in the hjem files, when the systemd user manager starts and at each `hjem standalone switch` |
| a hjem configuration with no NixOS, nix-darwin, or system-manager configuration above it, on macOS | the same | the launchd agent `org.caisson.profiles` in the hjem files, when launchd loads it at login and at each `hjem standalone switch` |
| nothing (a caisson top) | the same | running `activate` by hand |

`<kind>` is `nvf`, `nixvim`, or `nemacs`. A hjem configuration has no
activation step that a configuration can add to. By default, a NixOS,
nix-darwin, or system-manager configuration activates the profiles of
a hjem configuration nested in it. In a NixOS configuration,
`hjem.target` starts the units that apply the files for each user, at
boot and
again at every switch, and each profile unit starts with it.

system-manager differs from NixOS in how it applies units:

- It reloads a changed unit by its name, which fails for a template.
- It restarts each changed unit in a separate request, so the order
  between units does not hold.
- It does not stop `hjem.target` during an activation.

In a system-manager configuration, caisson therefore writes a single
unit for each hjem user, `hjem-activate@<user>`, wanted by
`multi-user.target`. The unit links the files, reloads the systemd
user units, stores the state, and activates the profiles nested in
the hjem configuration, in that order. The unit names the manifests
and the profiles of its generation. So it changes when the files or
profiles for the user change, and system-manager then restarts it.
Activating the same generation again starts no unit, so a profile
changed by hand is put back at the next activation that changes it, or
at a boot.

A hjem configuration with no NixOS, nix-darwin, or system-manager
configuration above it is applied with
`hjem standalone switch`. On Linux, its files hold the systemd user
units that activate its profiles. The service `caisson-profiles` runs
`~/.local/state/caisson/activate-profiles`, and is wanted by
`default.target`. The files link that path to the script that runs
`activate` for each profile. The unit files are the same in each
generation, and only the link changes. The systemd user manager keeps
the units it has read until it reloads, and a switch does not make it
reload. The path unit `caisson-profiles` starts the service when
`$XDG_STATE_HOME/hjem/standalone/current/manifest.json` changes.
`hjem standalone switch` writes that file on each switch. The systemd
user manager reads the units when it starts, so the switch that first
adds them activates the profiles at the next login. To activate them
before then, run `systemctl --user daemon-reload` and
`systemctl --user start caisson-profiles.path caisson-profiles.service`.

On macOS, the hjem files hold the launchd agent
`org.caisson.profiles`, as
`~/Library/LaunchAgents/org.caisson.profiles.plist`. The agent runs the
same script from the same link when launchd loads it, which it does at
login, and when the manifest for the current generation changes. Like
the units, the agent is the same in every generation. launchd
expands no variables in the paths an agent watches, so the agent
watches `~/.local/state/hjem/standalone/current/manifest.json`, where
hjem keeps the manifest when `XDG_STATE_HOME` is unset. To activate the
profiles before the next login, run
`launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/org.caisson.profiles.plist`.

**Reset.** By default, the configuration above runs `activate` each
time it is activated. A profile changed by hand is put back to what the
configuration above declares at the next activation. That activation
is one of these:

- `home-manager switch`, for a home-manager configuration;
- a switch to the NixOS configuration;
- a boot, because the NixOS configuration activates its home-manager
  configurations and its profiles during boot;
- `hjem standalone switch` or `hjem standalone rollback`, for a hjem
  configuration with no NixOS, nix-darwin, or system-manager
  configuration above it.

**Programs.** The configuration above adds the `bin` directory of
each profile it activates to `PATH` in its shells, by the profile
path. A home-manager configuration adds it with
`home.sessionPath`, and a hjem configuration with
`environment.sessionVariables.PATH`. A NixOS or nix-darwin
configuration lists the profile in `environment.profiles`, which puts
its `bin` directory on `PATH`. A system-manager configuration also
lists the profile in `environment.profiles`, which system-manager reads
for `NIX_PROFILES` alone. caisson puts the `bin` directory on `PATH` in
`environment.extraInit`, for shells, and in
`/etc/environment.d/20-caisson-profiles.conf`, for each user's
systemd. A profile switch changes the programs in every shell that
starts afterwards.

**Profiles that share a path.** A profile path is made of the
configuration kind and name. Two configurations of the same kind and
name, nested at different places under the configuration that
activates them, would share that path. The configuration that
activates them refuses them with an assertion. The message names the
path and where each configuration sits below the configuration that
activates them. A NixOS, nix-darwin, or system-manager configuration
checks its own profiles and the profiles of each hjem configuration it
activates, user by user.

### `modules.systemManager."caisson/default"`

This module lets a system-manager configuration activate the
home-manager, hjem, and profile configurations nested in it, as
`caisson/default` does for a NixOS configuration.

- **Source:** `modules/systemManager/default/`; the registered modules
  it imports are under `modules/generic/`, and the modules it gives
  the nested configurations are `modules/homeManager/nixos-parent/`
  and `modules/hjem/nixos-parent/`

`caisson/default` is the `default` system-manager module caisson
registers. A system-manager configuration imports every registered
module named `default` unless it passes `moduleImports`. It holds the
modules that a system-manager configuration needs for its nested
configurations, as `caisson/default` in the `nixos` class holds them
for a NixOS configuration. A system-manager configuration is for a
computer running another Linux distribution.

`caisson/default` imports the same `generic` modules as
`caisson/default` in the `nixos` class, and sets
`caisson.forChildren` the same way:

| Part | What it does |
| --- | --- |
| [`caisson/home-manager-activation`](#modulesgenericcaissonhome-manager-activation) | writes the system unit `home-manager-<user>` that activates each home-manager configuration nested in the system-manager configuration |
| [`caisson/hjem-activation`](#modulesgenericcaissonhjem-activation) | writes the hjem units that apply each hjem configuration nested in the system-manager configuration, and adds the packages for each user to `users.users.<user>.packages` |
| [`caisson/profile-activation`](#profiles-caissonprofile-activation) | activates the profile of each nvf, nixvim, or nemacs configuration nested in the system-manager configuration, and puts their programs on `PATH` |
| [`caisson/activation-marker`](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift) | records what the system-manager configuration applied |
| `caisson.forChildren` | gives each home-manager configuration the home-manager module [`caisson/nixos-parent`](#modulesnixoscaissondefault-moduleshomemanagercaissonnixos-parent) and each hjem configuration the hjem module [`caisson/nixos-parent`](#moduleshjemcaissonnixos-parent) |

The modules `caisson/home-manager-activation`,
`caisson/hjem-activation`, `caisson/profile-activation`, and
`caisson/activation-marker` are registered in the `generic` class
because they apply to a NixOS configuration and to a system-manager
configuration alike. The darwin `caisson/default` imports
`caisson/activation-marker` too. system-manager declares `users.users`
and the systemd options. It starts the units that ask for
`multi-user.target` with `system-manager.target`. So
`system-manager switch` applies the home-manager configurations and
the hjem configurations. system-manager has no
`system.extraDependencies`, so the hjem module keeps no extra
dependencies in the system there.

The home-manager and hjem modules `caisson/nixos-parent` get the
settings of the nearest NixOS or system-manager configuration above
the child configuration. They set `home.homeDirectory` and `directory`
from the account that configuration declares in `users.users`. By
default, a home-manager configuration or a hjem configuration nested
in a system-manager configuration is refused when the system-manager
configuration declares no account for its user. A home-manager
configuration whose user is listed in
`caisson.home-manager.activation.usersDeclaredElsewhere` is not
refused.

A home-manager configuration nested in a system-manager configuration
is published as `homeConfigurations."<home>@<name>"`, where `<home>`
is the home-manager configuration name and `<name>` is the
system-manager configuration name. A home-manager configuration
nested in a NixOS configuration is published the same way.

### `modules.flake."caisson/nixpkgs"`

This flake-parts module gives `perSystem` a package set for each
package config, and publishes the project's package overlays and
packages.

- **Source:** `modules/flake/nixpkgs/`

It belongs to the nixpkgs integration. The package configs are the
ones that `mkLib` receives in `pkgSets` (see `caisson.nixpkgs`
below). The module exports from their package sets:

- The `perSystem` argument `pkgSets` holds, for that system, a package
  set for each package config, keyed by package config name. `pkgs` is
  the package set that the flake selects. Where
  nothing selects, `pkgs` is built from the `default` package config.
  A flake with no package set for a system keeps the `pkgs` that
  flake-parts provides for that system.
- The `overlays` output holds the entries of
  `caisson.pkgOverlays.exported` as plain overlays. Each has the
  entries it imports composed in, so a consumer that does not use
  caisson gets a working overlay.
- `pkgs.export.enabled` says whether to export `legacyPackages`.
  `packages.export.enabled` says whether to export the flake package
  scope as `packages`. The scope is `pkgs.<name>`, where `<name>` is
  the `name` given to `mkLib`.

### `integrations`

`lib.caisson.integrations` holds the functions that every
integration is written from. A project that writes an integration
uses them, as
[Writing an integration](../guides/writing-an-integration.md)
describes.

- **Source:** `lib-overlays/integrations/`. `default.nix` holds the
  overlay and the list of exported names, and the functions are in the
  files beside it, by subject.

Each integration overlay imports this overlay by key, so
composing any integration composes this overlay as well, and the
integration reads these functions through `final`.

The functions that build an evaluator call and resolve an ecosystem
source are documented on a separate page,
[`lib.caisson.integrations`](lib-caisson-integrations.md):
[`mkEvaluation`](lib-caisson-integrations.md#lib.caisson.integrations.mkEvaluation),
[`ecosystemSpecialArgsOf`](lib-caisson-integrations.md#lib.caisson.integrations.ecosystemSpecialArgsOf),
[`ecosystemArgsBeside`](lib-caisson-integrations.md#lib.caisson.integrations.ecosystemArgsBeside),
[`selectedEcosystemSrc`](lib-caisson-integrations.md#lib.caisson.integrations.selectedEcosystemSrc),
[`resolveEcosystemSrc`](lib-caisson-integrations.md#lib.caisson.integrations.resolveEcosystemSrc),
[`ecosystemSrcRefusalOf`](lib-caisson-integrations.md#lib.caisson.integrations.ecosystemSrcRefusalOf),
and
[`flakeSourceOf`](lib-caisson-integrations.md#lib.caisson.integrations.flakeSourceOf).

#### `coreModules`, `defaultModuleImports`, `select`, `named`

An integration uses these functions to find the modules that every
evaluation of a class imports, and the class's default selection. See
[Core and default](../concepts/module-classes.md#core-and-default).

```
coreModules          : attrsOf module -> listOf module
defaultModuleImports : attrsOf module -> listOf module
select               : str -> attrsOf a -> listOf a
named                : str -> str -> bool
```

`coreModules` and `defaultModuleImports` take a class registry,
`lib.caisson.modules.<class>`, and select entries by name.
`coreModules` returns each entry named `core`: `core` and the
`<project>/core` entry of each listed project. These are the keys
that [`namedKeys`](#namedkeys) gives over the manifest of the library
that the functions are read from. An entry that a listed project
re-exports, such as `<project>/<other>/core`, is not among them. The
entries named `core` form the framework module of the class, and each
integration applies them to each evaluation. `defaultModuleImports`
returns each entry named `default` in the same way. That list is the
default selection, which an evaluation gets when it passes no
`moduleImports`.

`select leaf registry` is the general form: `coreModules` is
`select "core"`, and `defaultModuleImports` is `select "default"`. It
returns the entries of `registry` whose names name `leaf`, in the order
of their names. `named leaf name` says whether the registry name
`name` names `leaf` in this library. It is true for two forms of
`name`. The name `leaf` is the entry the library registers. The name
`<project>/<leaf>` is the entry of a project that the library lists
directly in `projects`. These are the keys that
[`namedKeys`](#namedkeys) gives over the library's manifest. In a library that
lists `caisson` and `a`, `named "core" "caisson/core"` is true.
`named "core" "hardcore"` is false, and so is
`named "core" "a/b/core"`, an entry that `a` re-exports from a
project it lists.

#### `integrationsIn`, `integrationsDeclaringIn`, `childrenOf`, `childrenModuleFor`, `nearestOf`, `configurationClasses`

An integration uses these functions to find the configurations
[nested](../concepts/nested-configurations.md) in a configuration,
and the configurations above it.

```
integrationsIn          : options -> listOf str
childrenOf              : { options; config } -> attrsOf (attrsOf manifest)
childrenModuleFor       : listOf str -> module
nearestOf               : listOf str -> manifest -> manifest or null
integrationsDeclaringIn : options -> listOf str
configurationClasses    : listOf str
```

For the integrations in the library, `configurationClasses` lists
their configuration classes, each once, such as `nixos` and
`homeManager`. The caisson `core` module takes the keys for the
class-keyed options under `forChildren`, `forNearestChildren`, and
`forDirectChildren` from these classes, from the caisson integration
classes, and from the classes other than `generic` with a registered
module.
`caisson.forChildren.extraDefaultModuleImports` is such an option. The
`core` module takes the keys of `caisson.modules` from the classes
other than `generic` with a registered module (see the
[options reference](options.md#caissonforchildrenextradefaultmoduleimports)).

`integrationsDeclaringIn` lists the integrations from `integrationsIn`
whose `caisson.children.<integration>` some module in the
configuration defines. `childrenOf` and the export of child
configurations read only those integrations. So caisson does not merge
the options for an integration when the configuration declares no
configurations for it.

`nearestOf` takes a list of integration names and a manifest. It
returns the nearest configuration above the manifest whose integration
is one of them, or null when there is none. The home-manager and hjem
integrations find the NixOS, nix-darwin, or system-manager
configuration above a configuration with
`nearestOf [ "nixos" "nix-darwin" "system-manager" ]`.

`integrationsIn` takes `options` from an evaluation result. It lists
the integrations whose configurations the configuration can declare.
Those are the integrations whose `childrenModule` the
configuration imports. That module declares
`caisson.children.<integration>`, `caisson.exported.<integration>`, and
`caisson.exportNote.<integration>`. `integrationsIn` reads the names
under `caisson.children`.

`childrenModuleFor` takes a list of integration names and returns
a single module, keyed `caisson-children:<names>`, that declares those
options for each of them. The caisson `core` module imports
`childrenModuleOfLib`, which is `childrenModuleFor` applied to the
integrations of the composed library.

`childrenOf` takes the options and `config` from an evaluated
configuration, and returns its child configurations by integration and
then attribute name. It leaves out an integration with no child
configurations. The result is the `children` that
`mkModuleConfiguration` passes to `lib.caisson.mkConfiguration`.
`childrenOf` reads only the options that some module in the
configuration defines.

#### `integrationsOfLib`, `childrenModuleOfLib`

The caisson `core` module declares the children options for every
integration in a library with these values. An integration written
outside caisson is among them when its library overlay sets
`lib.caisson.<name>` to the `namespace` that `mkIntegration` returns.

```
integrationsOfLib   : lib -> listOf str
childrenModuleOfLib : module
```

`integrationsOfLib lib` lists the names under `lib.caisson` whose
value is an attribute set that holds `childrenModule`. These are the
integrations that own their configurations. An alternative integration
has no `childrenModule`, since its configurations are declared under
the integration that owns its class. The registries `modules`,
`configs`, `libOverlays`, `pkgOverlays`, `evalDataDirs`, and
`sourceDirs` are left out unread, because reading
`lib.caisson.configs` checks that registry against the library's
integrations. `configurationClasses` is the `class` of each
integration that `integrationsOfLib` lists for the composed library.

`childrenModuleOfLib` is `childrenModuleFor` applied to
`integrationsOfLib` of the composed library. It is a value of the
library, so the integrations are found once for each composed library
and not once for each evaluation. It is one module for all the
integrations, keyed `caisson-children:<names>`, since one module
costs the module system less than a module for each.

#### `frameworkModules`, `mkModuleConfiguration`, `ecosystemUnit`, `inEcosystem`

An integration whose tool uses the module system describes its
configurations with `mkModuleConfiguration`. The guide
[Writing an integration](../guides/writing-an-integration.md#mkmoduleconfiguration)
walks through one.

```
frameworkModules      : str -> attrsOf module -> listOf module
mkModuleConfiguration :
  { type : str; perSystem ? false; structural ? false; defaultPkgs ? null;
    exportsTo ? null; selection ? null;
    checks ? { outputs, system, pkgs, pkgSets, name, root } -> attrsOf check;
    evaluate : { lib, manifest } -> evaluated; }
  -> configuration
check     = { derivation; category : str; description : str; }
evaluated = { value; outputs ? { }; config ? value.config;
              options ? value.options; confirm ? a -> a;
              modules ? listOf (module | unit);
              children ? attrsOf (attrsOf manifest); argsNeeded ? attrs;
              discoverArgs ? { system } -> nullOr derivation; }
ecosystemUnit : { key : str; project : str; file : nullOr str; } -> unit
inEcosystem   : { name : str; src : path; }
              -> listOf module -> listOf (module | unit)
exportsTo = { value : manifest -> value; upstream ? null : nullOr upstream;
              only ? : manifest -> bool;
              name ? : { name, manifest }
                     -> { value : str; description ? : str; }; }
upstream  = { attrset : str; single ? false : bool; bySystem ? false : bool;
              rootChecks ? : { manifest, value, root, system }
                           -> attrsOf check; }
```

`mkModuleConfiguration` builds a configuration that caisson evaluates
with the module system. `type`, `perSystem`, and `structural` are what
`lib.caisson.mkConfiguration` takes. The structural integration
passes `structural = true`. `evaluate` is the
integration step that calls its evaluator. It takes the
`{ lib, manifest }` for the current evaluation, which is the childless
or the full evaluation. It returns `value`, the evaluation result as
the evaluator returned it. It also returns `outputs`, the references
into that result that the integration declares. `config` says where the
evaluated options are, when that is not `value.config`. `options`
says where the options themselves are, when that is not
`value.options`. caisson reads the checks, the check categories, the
check stages, the child configurations, and the additions for the
child configurations from the options under `caisson`. A
configuration whose `evaluate` returns no options under `caisson` is
refused.

The manifest records the inputs of the evaluation as `declaration`:

```
declaration = { name; type : str; system : nullOr str; args : attrs;
                tags : listOf str; moduleImports : nullOr account;
                ecosystems; pkgSet; }
```

`args` holds the arguments the configuration was constructed with,
and it is `{ }` when `selection` is null. `tags` holds the tags of
the configuration, sorted, each once. The default tags are those the
configurations above add with `extraDefaultTags` of
`caisson.forChildren`, `caisson.forNearestChildren`, and
`caisson.forDirectChildren`, less those they exclude with
`excludedDefaultTags` and those the `excludedDefaultTags` argument
names. The `tags` argument replaces the default tags, and the
`extraTags` argument adds to the tags. A `tags`, `extraTags`, or
`excludedDefaultTags` argument that is not a list of strings is
refused, and reading `tags` fails with the refusal. `moduleImports`
is the account of [`selectionAccountOf`](#selectionaccountof), and `ecosystems` and
`pkgSet` are the manifest fields of those names. Reading the
declaration evaluates none of the configuration's modules.

The manifest records the declarations of the child configurations as
`childDeclarations`, by integration and then name, as `children`
holds the children. A child evaluated per system has its declaration
by system. A child whose manifest records no declaration, such as a
deferred child, has null. caisson finalizes each child from the
definitions of `caisson.children.<integration>` and reads only its
declaration, so the childless evaluation records `childDeclarations`
too, and reading it evaluates no child. The configuration's full
evaluation reads it as
`lib.caisson.evalManifest.childDeclarations`. A child reads its
declaration as `lib.caisson.evalManifest.declaration`, and the
declarations of its siblings from its parent, the childless manifest:
`lib.caisson.evalManifest.parent.childDeclarations`, or
`lib.caisson.evalManifest.parent.directParent.childDeclarations`
for a child evaluated per system, whose parent is a system.

`confirm` is a function that returns its argument or fails. It fails
unless the configuration passes the option definition check and its
assertions hold. caisson passes the derivation for every check of the
configuration through it. These are the default checks that `checks`
returns, the checks in `caisson.checks`, the checks under `perSystem`,
the `registries` check at a caisson top, the checks at a test caisson
top, and the `evaluation` check. A configuration declares the
`evaluation` check for each system where none of its other checks is
enabled. A misspelled option, a failed assertion, or a refused argument
then fails every check the configuration has. The check names are read
without the check. An integration that reads `config` from an evaluation
with the check turned off returns `confirm`, as `deferOptionCheck`
returns it. An integration whose `value` is the result of
`lib.evalModules`, read with the check on, can leave `confirm` out. The
check on `value` and the entries in its `assertions` option then decide.
caisson reads the options under `caisson` in each configuration of that
integration with the check on. A refusal or a misspelled option in any
such configuration fails every output of the caisson top it is nested
in.

`checks` returns the default checks, by name, for an
evaluation result that has a system. caisson calls it with these
arguments:

- `outputs` is the outputs of the evaluation result.
- `system` is the system of the evaluation result.
- `pkgSets` is the package sets for that system, by package config
  name.
- `pkgs` is the package set in `pkgSets` that the configuration
  selects.
- `name` is the configuration name.
- `root` is the `root` given to `mkLib`, null where the composition
  has none.

At a caisson top, `name` is the `name` given to `mkLib`, null where
`mkLib` is given none. The check names that `checks` returns are read
from `system`, `name`, and `root`, or from names that the
configuration modules declare, such as flake packages. A
configuration whose package set fails, or whose ecosystem source
caisson refuses, then fails its check derivations. The `checks`
output lists those checks beside the checks from the other
configurations.

A caisson top's default checks come from three sources. They are the
`registries` check, the checks over the root (see
[`rootChecksOf`](#rootchecksof)), and the default checks that its
integration's `checks` returns. A name that two of these sources give
is refused where the check names are read. The message names the
check, both sources, and the positions that declare each. It says to
rename one of them.

`defaultPkgs` is the package set selection that the configuration was
constructed with. The builder records it on the manifest (see
`pkgSetOf` below). `selection` is `{ class; args; }`: the
configuration class, and the arguments that the configuration was
constructed with. From it, the builder records how the configuration
selected its modules, as `moduleImports` (see `selectionAccountOf`
below). Each caisson integration passes `selection`.

`evaluate` also returns `modules`, the list of modules that the
evaluator received, in that order. The builder records a
`declaration` event in the manifest history for each element (see
`manifest` above). Where the evaluator receives the ecosystem module
list, the list holds an `ecosystemUnit` in place of those modules, so
the module list is a single event. In the unit, `key` names the
ecosystem and `project` names the source. `file` is the file that
holds the list, inside the source, or null when the list has no
single file. NixOS records
`ecosystemUnit { key = "nixos"; project = "nixpkgs"; file = "nixos/modules/module-list.nix"; }`
before the modules that the composition adds, because eval-config
adds its module list first. `inEcosystem` makes those units for an
integration whose list names ecosystem modules by their files. Each
module in the list inside the source `src` becomes an `ecosystemUnit`
of the source `name`, with its file inside the source.

`exportsTo` says how the configuration is published, and the builder
records it on the manifest too. `value` takes the configuration
manifest and returns what a caisson top publishes for it in the
output `configurations`, as `configurations.<integration>.<name>`.

`only` takes the manifest and says whether the configuration is
published at all. A configuration that it leaves out is still exported
to the parent. The NixOps4 composite integration uses `only` to leave
out a composite nested in another composite, which is a member of that
composite.

`upstream` is the integration's upstream mapping. It names the
compatibility output, which is the output where the ecosystem's tools
look for the integration's configurations. A caisson top derives that
output from `configurations.<integration>`. The mapping is the only
place an integration names its compatibility output. `attrset` is the
output attribute set. The NixOS integration maps its configurations
to `nixosConfigurations`. Each value in the
compatibility output is the value in `configurations` that it is
derived from. An integration whose ecosystem reads no output gives no
mapping, and its configurations are published in `configurations`
alone.

`single` says that the compatibility output holds a single value, not
values by name, as `colmenaHive` does. The output's value is the
value of the one configuration published there, whatever name it is
declared under. A second configuration for that output is refused.
The refusal gives the paths of both and names
`caisson.exported.<integration>`, which chooses the one to export.

`rootChecks`, in a mapping with `single`, gives checks over the root
of the caisson top (`mkLib`'s `root`). Its arguments are the manifest
of the configuration that the output takes, that configuration's
value, the root, and the system. It returns checks by name, each a
`check`. A caisson top
that has a root declares these checks beside `registries`. A caisson
top with no root, or with no configuration for the output, has none
of them. Where the output refuses its configurations, each of these
checks fails with that refusal. The check names are read without
evaluating the configuration. The treefmt-nix integration gives the
`treefmt` check this way.

`bySystem` says that the compatibility output is keyed by system
first, as flakes key `packages` and `formatter`. Each configuration
is published under the system it is evaluated for, as
`<attrset>.<system>.<name>`. The name follows the usual rules over
its path, without the systems on the path. When caisson refuses two
configurations that would share a name, it prints each path with its
systems. With `single` too, the output holds the one configuration
for each system, as `formatter.<system>` holds the wrapper of the
treefmt-nix configuration for that system. When caisson refuses a
second configuration for a system, it prints the paths with their
systems as well. A configuration with no system, one that is not
evaluated per system, is refused in such an output. The mapping
changes the compatibility output alone. In `configurations`, each
evaluation result has a name, with its system in the name where
results of several systems would otherwise share it.

`name` is for an integration whose configurations are published under
a name other than their attribute name. It takes the attribute name
that the configuration is exported under, and its manifest. It
returns `value`, the name to publish the configuration under. It can
also return `description`, a sentence that says how the name was
formed. The home-manager integration uses it to name a home-manager
configuration nested in a NixOS configuration: the home-manager
configuration name, `@`, and the NixOS configuration name, as in
`alice@laptop`.

A structural or flake-parts configuration is built with no `exportsTo`
and is not published under a name. Its child configurations are
published, with its attribute name as a segment of their paths.

A deferred configuration entry is published in the same way,
from the `exportsTo` its `record` holds
([Deferred configurations](#deferred-configurations)). `value` and
`only` then receive the entry, which holds the name, the type, the
class, and the parent. No configuration nested in the entry is
evaluated at flake time, so the entry exports nothing else to its
parent.

The configuration can declare child configurations of any
integration. The configurations that its modules declare under
`caisson.children.<integration>` are its children. Its `exports`
output is `caisson.exports`. That attribute set holds the registry
entries that the selectors in the configuration choose. It holds the
nested configurations that the configuration exports. It also holds the
checks that `caisson.exportedChecks` selects from the configuration and
from the configurations nested in it. What its modules define under
`caisson.forChildren` is what it gives its nested configurations (see
`lib.caisson.mkConfiguration`).

An integration whose evaluation finalizes its children itself returns
them from `evaluate` as `children`, by integration and then name. They
are then the children of the configuration, in place of what
`caisson.children.<integration>` holds. A deferred configuration
finalizes its nested deferred configurations this way, each with its
part of the args that the deferred configuration was given. `evaluate`
can also return `argsNeeded` and `discoverArgs`, which the manifest
carries as caisson-core describes them. A configuration whose
`evaluate` returns neither takes no args.

`frameworkModules` takes a class and its registry, and returns the
framework module of the class, which each evaluation of the class
imports. The framework module is the caisson core module for the
class, read from the caisson closure, followed by `coreModules` applied
to the registry. The core module declares `caisson.manifest`,
`caisson.children.<integration>`,
`caisson.exported.<integration>`,
`caisson.exportNote.<integration>`, and `caisson.exports`.

Structural, flake-parts, nixos, and nixos-minimal configurations are
built with `frameworkModules` and `mkModuleConfiguration`.

#### `deferOptionCheck`, `deferOptionCheckFollowing`, `checkDeclarationsOf`

These functions let caisson list a configuration's checks and nested
configurations even when the configuration misspells an option. The
misspelling then fails the checks, not the listing.

```
deferOptionCheck          : manifest -> evaluation -> deferred
deferOptionCheckFollowing :
  manifest -> (config -> listOf config) -> evaluation -> deferred
deferred = { value; config; options; graph; confirm; }
checkDeclarationsOf :
  { option; value; } -> attrsOf declaration
declaration = { derivation; category; description; enable; top; code;
                unreadable ?; }
```

`deferOptionCheck` takes a configuration manifest and the
`lib.evalModules` result for it. It returns `value`, `config`,
`options`, and `confirm` as `evaluate` in `mkModuleConfiguration`
returns them. It also returns the module graph as `graph`. `config`,
`options`, and `graph` are read from the evaluation with the option
definition check turned off. caisson therefore reads the check names,
the nested configurations, and the exports of a configuration that
misspells an option. Each attribute in `value` other than `_type`,
`class`, `extendModules`, `graph`, and `type` is read after the check
passes in the evaluation. `confirm` returns its argument when the
check passes and the assertions hold, and fails with the error
otherwise. At a caisson top, `deferOptionCheck` returns the
evaluation with the check on.

`deferOptionCheckFollowing` is `deferOptionCheck` for an evaluation
that holds separate module evaluations. The `_module.check` of each
of them follows the `_module.check` of the evaluation that holds
them. The `perSystem` evaluations in a flake-parts or structural
configuration are such evaluations. The second argument of
`deferOptionCheckFollowing` takes the outer `config` and returns the
`config` of each evaluation it holds. With the check off, they are
read without their check too. Each attribute in `value`, and the
argument to `confirm`, is read after each of their checks passes in
the evaluation. `deferOptionCheck manifest`
is `deferOptionCheckFollowing manifest (_: [ ])`.

`checkDeclarationsOf` takes the option `caisson.checks` as `option`
and its value as `value`. It returns the checks that the option
declares, by name. Each declaration holds the `derivation`,
`category`, `description`, `enable`, and `top` from the entry. It also
holds `code`, the positions where the entry is defined.
`checkDeclarationsOf` reads `top` and `enable` in each entry, the
fields the checks are listed from. An entry has `unreadable` set when
reading one of these fields throws. That happens, for example, when
the entry sets a field that does not exist or a value of the wrong
type. For such an entry, `derivation` and `category` fail with the
error, `enable` is true, and `top` and `description` are null. The
checks that the configuration has fail with that error, and the
checks from the other entries are still listed. Nix catches a throw and
no other evaluation error. An entry whose `top` or `enable` fails with
another error, such as an attribute that is missing, fails the listing.
The `derivation`, `category`, and `description` in each entry are read
when any configuration check is built, and an error there fails every
configuration check.

#### `deferOptionCheckBeside`, `deferOptionCheckOf`, `uncheckedModule`, `isCaissonTop`

These functions do what `deferOptionCheck` does for two evaluators
that it does not fit. One evaluator's module list needs the package
set. The other evaluator's entry point returns a result without its
module evaluation.

```
deferOptionCheckBeside : manifest -> unchecked -> evaluation -> deferred
deferOptionCheckOf     :
  manifest -> (listOf module -> result)
  -> { checked : result; unchecked : result; }
uncheckedModule        : module
isCaissonTop           : manifest -> bool
```

`uncheckedModule` turns off the check of definitions of options that
do not exist (`_module.check`) in the evaluation it is added to. It
defines `_module.check` as `false` with `mkOverride 0`, so its
definition wins over any other.

`deferOptionCheckBeside manifest unchecked evaluation` is for an
evaluator whose module list needs the configuration's package set.
home-manager and hjem import modules from that package set's path, and
their integrations use it. `unchecked` is the evaluation of the same
modules, with the lists built over `pkgSetPlaceholder` and
`uncheckedModule` added. caisson reads `config`, `options`, and
`graph` from `unchecked`, so it finds the nested configurations, the
exports, and the check names without the package set. `value` is
`evaluation`, and each of its attributes other than `_type`, `class`,
`extendModules`, `type`, and `graph` is read after the check of
`evaluation` passes. A package set selection that fails then fails
each value read from it, and not the listing. `confirm` is as
`deferOptionCheck` returns it. A caisson top gets
`deferOptionCheck manifest evaluation`, which does not evaluate
`unchecked`.

`deferOptionCheckOf manifest evaluate` is for an integration whose
upstream entry point returns a result built from its module
evaluation but not the evaluation, so the evaluation cannot be
extended. The terranix and nixidy integrations use it. `evaluate`
takes a list of modules, and returns what the entry point returns for
the configuration's modules with those added. `checked` is
`evaluate [ ]`, which the integration publishes. `unchecked` is
`evaluate [ uncheckedModule ]`, which the integration reads the
caisson options from. Each is evaluated when it is read. A caisson top
gets `checked` as both. The entry point decides which read of
`checked` checks the definitions and the assertions. So the
integration returns `confirm` to `mkModuleConfiguration` itself, from
a read of `checked` that does.

`isCaissonTop manifest` is true when `manifest` describes a caisson
top, or an evaluation result of a caisson top evaluated per system:
a configuration with no configuration above it. Its parent is null or
the library manifest, or a system node whose parent is one of those.
The deferring functions give a caisson top the evaluation with the
check on, and the structural integration reads it as well.

#### `refusalModule`, `refusalModuleRaising`, `isRefusalModule`, `raiseRefusal`

An integration refuses a configuration with a module from these
functions. The refusal then fails that configuration's outputs, and
caisson still lists the outputs of the flake.

```
refusalModule        : str -> module
refusalModuleRaising : a -> module
isRefusalModule      : a -> bool
raiseRefusal         : module -> b
```

`refusalModule message` is a module that refuses the configuration it
is added to with `message`. It defines the check of definitions of
options that do not exist (`_module.check`) as `throw message`, with
`mkOverride 50`. That priority is above the default and below
`uncheckedModule`. The evaluation that the configuration publishes
runs the check, so each value read from it fails with `message`. The
evaluation with the check off takes `false` from `uncheckedModule`
and never reads the error. caisson reads the child configurations,
the exports, and the checks from that evaluation. caisson refuses a
constructor argument this way when it does not need the argument to
find the outputs of a flake, so the refusal fails the outputs of that
configuration alone. Every refusal module has the key
`caisson.refusal`, so a configuration refused twice reports one of
the refusals.

`refusalModuleRaising error` is `refusalModule` for an error that is
raised when `error` is evaluated, such as a registry entry that
throws when it is read. `refusalModule message` is
`refusalModuleRaising (throw message)`.

`isRefusalModule value` is true for a module that `refusalModule` or
`refusalModuleRaising` made: an attribute set with the key
`caisson.refusal`. `raiseRefusal module` evaluates the error of such a
module, for a caller that holds the module and raises the refusal
itself.

#### `moduleImportsOf`

`moduleImportsOf` returns the modules that a configuration selects
from its class registry, so an integration can hand them to its
evaluator. See
[Module order](../concepts/configurations-and-modules.md#module-order).

```
moduleImportsOf : str -> { lib, manifest } -> args -> registry -> listOf module
```

It takes the class, the `{ lib, manifest }` for the current
evaluation, and the configuration arguments. It reads these
arguments:

- `moduleImports` replaces the class default. When it is not given,
  the selection is that default. The default is each entry named
  `default`, followed by what the configurations above added with
  `caisson.forChildren.extraDefaultModuleImports`. Those from the
  caisson top come first, and each is applied to the lib that the
  evaluation runs on.
- `extraModuleImports` is added to the end of the selection, whichever
  it is. A configuration that adds a module with it keeps its class
  default.
- `excludedDefaultModuleImports` removes modules from the default
  when `moduleImports` is not given. The default also loses each
  module that the configurations above excluded with
  `caisson.forChildren.excludedDefaultModuleImports`,
  `caisson.forNearestChildren.excludedDefaultModuleImports`, or
  `caisson.forDirectChildren.excludedDefaultModuleImports`. Each
  excluded module is matched by its registry key. An excluded module
  that the default does not hold changes nothing, and
  `extraModuleImports` still adds an excluded module. An exclusion
  refuses a module with no registry key.
- `tags`, `extraTags`, and `excludedDefaultTags` select no modules.
  The refusal of each that is not a list of strings ends the list, so
  the configuration's outputs fail with it.

`moduleImports` and `extraModuleImports` are functions that take the
lib that the evaluation runs on and return modules, such as
`lib: [ lib.caisson.modules.<class>.<name> ]`. Every integration
constructor takes them. The last argument, the class registry, gives
the entries named `default` that start the default.

`moduleImports`, `extraModuleImports`, and each addition through
`caisson.forChildren`, `caisson.forNearestChildren`, or
`caisson.forDirectChildren` each refuse a module registered in another
class. The message names the module by its registry key and class,
and names the class that the selection is for. A module in the `generic`
class states no class, and every selection takes it. `moduleImports` and
`extraModuleImports` take a module that is not from the registry as it
is.

#### `selectionAccountOf`

`selectionAccountOf` records how a configuration selected its
modules, which `topside selection show` prints.

```
selectionAccountOf : { class : str; args } -> { lib, manifest } -> account
account = { act : "default" | "appended" | "reset";
            position : nullOr { project; file; line; };
            default : listOf { key : nullOr str; level : nullOr namePath;
                               file : nullOr str; nearest ? true;
                               direct ? true; };
            excluded : listOf { key : str; level : nullOr namePath;
                                file : nullOr str; nearest ? true;
                                direct ? true; };
            selected : listOf (nullOr str); }
```

It says how a configuration of `class`, constructed with `args`,
selected its modules. Each configuration manifest records it as
`moduleImports`, through the `mkModuleConfiguration` argument
`selection`.

- `act` is `default` when the configuration took its class default,
  `appended` when it gave `extraModuleImports` alone, and `reset` when
  it gave `moduleImports`.
- `position` is the project, the file, and the line number where the
  configuration gave the argument, and null for `default`. A position
  has the shape that [`recordOf`](#entriesof-publish-recordof-displayname-topvalue)
  describes.
- `default` is the default that applies, whatever the act. It lists
  the registry entries named `default`, with a null `level`, `file`,
  and `project`. Then it lists each entry that a configuration above
  added through `caisson.forChildren.extraDefaultModuleImports` for
  every configuration of the class nested in it. Each of these entries
  has the name path to that configuration, the file that defines the
  entry, and the project whose source holds that file, or null where
  no source holds it. Next, it lists each entry that a configuration
  above added through
  `caisson.forNearestChildren.extraDefaultModuleImports` for the
  nearest configurations of the class, when this configuration is one
  of them. Each of these entries has the name path, the file, and the
  project as well, and `nearest = true`. Last, it lists each entry
  that the parent added through
  `caisson.forDirectChildren.extraDefaultModuleImports` for its direct
  children of the class. Where the parent is a structural configuration,
  the configurations above it add such entries too, up to and including the
  first that is not structural, or up to the caisson top. Their entries come
  before the parent's entries, with the entries of the configuration
  furthest up first. Each of these entries has the name path, the
  file, and the project as well, and `direct = true`. Only the entries from
  `caisson.forNearestChildren` have `nearest`. Only the entries from
  `caisson.forDirectChildren` have `direct`. The entries that an
  exclusion removed are not in `default`.
- `excluded` lists the entries that an exclusion removed from the
  default, in the shape of the entries of `default`. Like `default`,
  it is recorded whatever the act. An exclusion that matches no
  entry of the default is not listed. An entry is listed once, with
  the `level`, `file`, and `project` of the first exclusion that
  removed it. The exclusions of the configurations above come first,
  and those of the configuration itself last. An exclusion of the
  configuration itself has a null `level`, `file`, and `project`. An
  exclusion of a module with no registry key keeps its place in the
  list, and reading its entry fails with the refusal. Reading any
  other entry succeeds.
- `selected` holds the registry keys of the selected modules, and null
  for a module that is not from the registry. A home-manager
  configuration nested in the NixOS configuration `laptop` records:

```nix
{
  act = "default";
  position = null;
  default = [
    {
      key = "modules.homeManager.caisson/default";
      level = null;
      file = null;
      project = null;
    }
    {
      key = "modules.homeManager.caisson/nixos-parent";
      level = [
        {
          type = "system";
          name = "x86_64-linux";
        }
        {
          type = "nixos";
          name = "laptop";
        }
      ];
      file = "modules/nixos/default/caisson";
      project = "caisson";
    }
  ];
  selected = [
    "modules.homeManager.caisson/default"
    "modules.homeManager.caisson/nixos-parent"
  ];
}
```

The configuration that holds the record has a library, and a key
names the module in the library registry. A key with no project
prefix names a module that this library registers itself. The NixOS
module `default` from caisson adds `nixos-parent` from the caisson
library. The library that holds the record lists caisson as
`caisson`, so the key is
`modules.homeManager.caisson/nixos-parent`. `file` is the directory
holding the NixOS module that adds it, relative to its source root.
`project` is `caisson`, the project whose source holds that directory.

When no entry in the library registry holds a module, the record
names it as `registered.modules.<class>.<name>@<project>`. `<name>`
is the module name in the registry of the project that registered it,
and `<project>` names that project. A registry key starts with
`modules.`, so this key names no registry entry. The library holds no
such entry when it does not list the project that registered the
module, or when the project does not export the module.

#### `configModuleOf`, `caissonModule`, `declarationEventsOf`

An integration finds a configuration's module in the registry of
configurations with `configModuleOf`. It wraps each module it adds to
a configuration with `caissonModule`, and records the modules that its
evaluator receives with `declarationEventsOf`.

```
configModuleOf :
  { lib; integration : str; name : nullOr str; configModule ? null;
    optional ? false; } -> module | null
caissonModule       : { key : str; file : str; module } -> module
declarationEventsOf :
  { lib; modules : listOf (module | unit); } -> listOf event
event = { operation = "declaration"; key : str;
          origin = { project : nullOr str; file : nullOr str; }; }
```

`configModuleOf` gives the module of the configuration `name` of
`integration`, read from `lib`. It returns a `configModule` that is
given as it was given, except an inline module: a function, or an
attribute set with no `_file` and no `key`. An inline module gets a
`_file` that names it as the inline module of the configuration,
with its path (`inlineModuleFile`), so the module system's errors
about its definitions name it. Without `configModule`, the function
returns the configuration registered under `name` in
`lib.caisson.configs.<integration>`. With `optional`, a configuration
with nothing registered under its name has no config module, and the
function returns null. The structural integration passes `optional`
for a nested configuration, and for a caisson top with nothing
registered for the integration. A configuration declared with no
config module passes `configModule = { };`.

Without `configModule`, `configModuleOf` refuses these with a
`refusalModule`:

- A configuration whose registered file is the file that a
  configuration above it took by the same name. The file of a
  configuration is not available to the configurations nested in it,
  so that a file that declares a configuration of its integration
  under its name does not nest without end. This refusal holds with
  `optional` too, and the message names the configuration above.
- A caisson top with no name, because the `mkLib` call passes no
  `name`, where something is registered for the integration and
  `optional` is not set. The message lists the registered
  configurations.
- A configuration with nothing registered under its name, where
  `optional` is not set. The message lists the registered
  configurations. When a group of the registry that names no
  integration holds an entry under that name, the refusal is the
  error that reading the entry raises, which says where the entry
  belongs.

Each registry entry is keyed `configs.<integration>.<name>@<project>`,
so the `declaration` event of a registered module names its entry,
whether `configModuleOf` took it or the configuration gave it.

`caissonModule { key, file, module }` is a module with the key `key`
and the file `file` that imports `module`. An integration wraps each
module it adds to a configuration's modules this way, with a key of
the form `caisson.<class>.<purpose>` and a file of the form
`caisson-<class>:<purpose>`. The `declaration` event then names the
file even where `module` is a function, and the key names the module
in the evaluation's history. The treefmt-nix integration adds its
package set with the key `caisson.treefmt.pkgSet` and the file
`caisson-treefmt:pkgs`.

`declarationEventsOf { lib, modules }` gives an event for each element
of `modules`, the list that the integration hands its evaluator, in
that order. `mkModuleConfiguration` records them in the manifest
history from the `modules` that `evaluate` returns (see
[`manifest`](#manifest)). `lib` is the library that the configuration
is evaluated over, and its project is the `name` that its library
manifest records. Each event's `key` and `origin` depend on the
module:

| Module | `key` | `origin.project` | `origin.file` |
| --- | --- | --- | --- |
| an `ecosystemUnit` | the unit's `key` | the unit's `project` | the unit's `file` |
| keyed `modules.<class>.<name>@<project>`, from the module registry | `modules.<class>.<name>` | the project that registered the module, or null where the library names none | the module's file |
| keyed `configs.<integration>.<name>@<project>`, from the registry of configurations | `configs.<integration>.<name>` | the project that registered it, or the project of `lib` | the module's file |
| keyed `caisson.<…>`, a module of caisson | the module's key | `caisson` | the module's file |
| a path | the path | the project of `lib` | the path |
| any other module | `inline/<index>` | the project of `lib` | the module's file, or null |

A module's file is the path, the `_file` of an attribute set, or the
file of the single module that a wrapper imports. A file inside a
source in the Nix store is written relative to that source. The
registry name in a key is the name that the registry the module was
read from gives the entry. An entry of a listed project read from the
flake's registry is `modules.<class>.<project>/<name>`, and the same
entry read from that project's library is `modules.<class>.<name>`.
Every module that caisson adds is keyed, so an `inline/<index>` event
is a module that the configuration was given as a value.

#### `ecosystemAccountOf`

`ecosystemAccountOf` records where a configuration got the source for
an [ecosystem](../concepts/ecosystem-sources.md), so a reader of its
manifest can see which pin each part of the stack came from.

```nix
lib.caisson.integrations.ecosystemAccountOf ecosystem selection
# => {
#   # "ecosystemSrc" or the record's `argument`, "defaultEcosystemSrc",
#   # or "dependencies"
#   from = "ecosystemSrc";
#   # the name of the pinned source, or null
#   source = "nixpkgs";
#   # the refusal message, or null; present where `ecosystem`
#   # has `holds`
#   refusal = null;
# }
```

It gives the account for the ecosystem `ecosystem.name`. It takes the
arguments `resolveEcosystemSrc` takes and follows the same order.
`from` names the declaration that supplied the source: the record's
`argument` (`ecosystemSrc` unless the record names another) for the
configuration's selection, `defaultEcosystemSrc` for the flake's
selection, and `dependencies` for the source the flake pins under
exactly that name. `source` names that source among the pinned flake
dependencies, where `dependencies.<name>.pin` records its revision.
It is null where a selection builds the value in another way, such as
a directory inside a source. A selection that returns null, and a
`defaultEcosystemSrc` entry that is null, supply no source, so `from`
names the next place. For a selection that is not a function, `from`
is the `argument` that the record names, and reading `source` throws
that selection's refusal. The name in `source` is read from the
selection applied to the sources tagged with their names
(`lib.caisson.selectedSourceName`), so reading the account forces no
source the selection does not read.

Every configuration manifest records `ecosystems`, an account for
each part of the stack the configuration used, keyed as the parts are
resolved. `nixpkgs-lib` is always there, since every evaluation runs
on the lib. An integration adds the ecosystems it resolves, and its
`evaluate` returns them as `ecosystems`. For a NixOS configuration
that selects its module collection, in a flake whose input
`nixpkgs-lib` follows its `nixpkgs` input:

```nix
{
  nixpkgs-lib = { from = "dependencies"; source = "nixpkgs-lib"; };
  nixos = { from = "ecosystemSrc"; source = "nixpkgs"; };
}
```

A package config records `nixpkgs-lib` and `nixpkgs`. Its `nixpkgs`
entry also holds `libraries`. These are the names in the `lib` that
the package set carries and that come from its source. They are the
libraries there, their tables, and the functions from them that nixpkgs
publishes directly under `lib`.

#### `pkgSetsForSystem`, `pkgSetOf`

```
pkgSetsForSystem : { context, what } -> manifest -> system -> attrsOf pkgs
pkgSetOf         : { context, what } -> manifest -> attrsOf pkgs -> pkgs
selection        = attrsOf pkgs -> pkgs
```

How a configuration gets the package set it runs on. It is the same
for each integration whose configurations run on a package set.

A configuration selects its package set when it is constructed, with
the `defaultPkgs` argument. The argument is a function of the package
sets available where the configuration is declared. The function
receives them by package config name, each for the evaluation
system.

```nix
# The NixOS configuration registered as `configs/nixos/laptop`.
caisson.children.nixos.laptop = lib.caisson.nixos.mkConfiguration {
  defaultPkgs = pkgSets: pkgSets.stable;
};
```

The function receives the available sets as an attribute set and
returns the set to run on, here the set that the package config
`stable` builds.

A selection applies to the configuration that makes it. It also
applies to each configuration nested in that configuration that
selects no package set, through configurations of any integration. A
configuration that selects no package set runs on what the nearest
configuration above it selected. A module in a configuration can
select for the nested configurations, and not for the configuration
itself, with the `caisson.forChildren.defaultPkgs` option. When no
configuration from the caisson top down selects, a configuration runs
on the package set named `default`. A composition that declares no
`default` and selects nothing gets an error that says so, and lists
the package sets it declares.

Modules in a configuration can also use any available package set by
name, from `lib.caisson.nixpkgs.pkgSets.<name>`, the package config
manifest. Its package set for a system is
`.children.nixpkgs.<system>.value`.

`pkgSetsForSystem` gives the package sets available to an evaluation.
They are the package configs that its manifest holds, each as its
package set for the system. `pkgSetOf` applies the package set
selection that the manifest records to those package sets. That
selection is `defaultPkgs`, which `mkModuleConfiguration` records
from the argument. caisson-core passes it to the nested
configurations, unless they select another.

`context` and `what` are used only in the errors that
`pkgSetsForSystem` and `pkgSetOf` raise. `context` names the entry
point that was called, and `what` names the configuration being
evaluated. A package config that builds no package set for the
system that the configuration is evaluated for fails only when the
configuration selects it or reads it by name. With
`context = "lib.caisson.nixos.mkConfiguration"`
and ``what = "the NixOS configuration `builder-arm` for aarch64-linux"``,
the message reads:

```
lib.caisson.nixos.mkConfiguration: the package config `cuda` builds no set for
aarch64-linux, which the NixOS configuration `builder-arm` for aarch64-linux
needs. Add the system to `caisson.nixpkgs.systems` in the config's module.
```

The nixos, nixos-minimal, home-manager, home-manager-minimal,
flake-parts, structural, and colmena constructors take `defaultPkgs`.
In a flake, it selects `pkgs` in `perSystem`. A structural
configuration runs on no package set, and its `defaultPkgs` selects
for its nested configurations.

#### `pkgSetAccountOf`

`pkgSetAccountOf` records which package config a configuration runs
on, and which configuration selected it.

```
pkgSetAccountOf : { own : bool; perSystem : bool; }
                -> manifest -> attrsOf pkgs -> account
account = { name : nullOr str; level : nullOr namePath; }
```

Each configuration manifest records it as `pkgSet`.

- `name` names the package config whose package set the selection
  returns. It is read by applying the selection to the
  available package sets, each tagged with its name. So it is null
  where the selection returns a package set that it builds in another
  way.
- `level` is the name path to the configuration that made the
  selection. That is the configuration itself, when it was constructed
  with `defaultPkgs`. Otherwise it is the nearest configuration above
  that selected for its nested configurations, with the `defaultPkgs`
  it was constructed with or with `caisson.forChildren.defaultPkgs`.

The caisson top has the empty name path, `[ ]`. When no configuration
selects, `name` is `default` and `level` is null.

A configuration evaluated once for all systems, such as a structural
configuration or a flake, runs on no single package set. Its `name` is null,
and its `level` still says which configuration selected for its nested
configurations. A NixOS configuration nested in a structural
configuration `group` that selects `pkgSets: pkgSets.other` records:

```nix
{
  name = "other";
  level = [ { type = "structural"; name = "group"; } ];
}
```

#### `pkgSetPlaceholder`, `pkgSetPlaceholderWithLib`, `pkgsArgumentModule`, `modulesOverPkgSetPlaceholder`, `moduleOverPkgSetPlaceholder`

An integration whose evaluator reads the package set to build its
module list uses these to build the evaluation with the check off
without that package set (`deferOptionCheckBeside`). A package set
selection that fails then fails that configuration alone.

```
pkgSetPlaceholder            : { path : str; }
pkgSetPlaceholderWithLib     : lib -> { path : str; lib; }
pkgsArgumentModule           : pkgs -> module
modulesOverPkgSetPlaceholder :
  { real : listOf module; placeholder : listOf module; } -> listOf module
moduleOverPkgSetPlaceholder  : path -> module
```

`pkgSetPlaceholder` is a package set that holds `path` alone,
`/caisson-pkg-set-placeholder`, a path that no file is under.
home-manager and hjem import modules from the path of the package set
that a configuration runs on, such as nixpkgs'
`nixos/modules/misc/assertions.nix`. So their module lists need that
set before any option can be read.

`modulesOverPkgSetPlaceholder { real, placeholder }` is the module list
for the evaluation with the check off. `placeholder` is the list built
over `pkgSetPlaceholder`, and `real` is the list built over the
configuration's package set, with the modules in the same order. Each
file under the placeholder path becomes a module with no options and
no definitions. Every other module is taken from `real`, from the same
position. The evaluation has the check off, so it drops the
definitions of the options that such a file declares. The home-manager
integration builds its list this way.

`moduleOverPkgSetPlaceholder file` is the module in `file`, with its
imports read from the module called with `pkgSetPlaceholder` as
`pkgs`. Each import under the placeholder path becomes a module with
no options and no definitions, as above. Everything else in the module
reads the arguments it is given. hjem's user module imports a module
from the path of `pkgs`, and the hjem integration reads it this way.

`pkgSetPlaceholderWithLib lib` is `pkgSetPlaceholder` with `lib`, the
composed library. It is for an evaluator that builds its module
evaluation from the library of the package set it is given, as
terranix and nixidy do. The evaluation with the check off gets this
set. `pkgsArgumentModule pkgs` gives the modules of an evaluation
`pkgs` as the module argument `pkgs`, with `mkForce`, over the set
that the evaluator gives them. The terranix integration adds it so
that its modules get the configuration's package set.

#### `namespacesOf`

`namespacesOf` lists the attribute names that a lib holds under
`lib.caisson` and `lib.caisson-core`, so a manifest records which
functions an evaluation had.

```
namespacesOf : lib -> { caisson : attrsOf (nullOr (listOf str));
                        caisson-core : listOf str; }
```

Each configuration manifest records them as
`namespaces`, for the lib that its evaluation runs on. `caisson`
holds an entry for each attribute in `lib.caisson`. The entry lists
the names in that attribute when it is an attribute set, and is null
when it is not. `caisson-core` holds the names in `lib.caisson-core`.
They are names alone, so recording them forces nothing past the keys.
`namespaces.caisson.nixos` lists `mkConfiguration`,
`mkConfigurationWithEcosystemArgs`, `mkModule`, and the other names
that the nixos integration holds.

#### `entriesOf`, `publish`, `recordOf`, `displayName`, `topValue`

These functions name and publish the configurations in a flake, such
as each NixOS configuration under `configurations.nixos` and
`nixosConfigurations`, and record where each published name came
from.

```
entriesOf   : attrsOf level -> attrsOf (attrsOf finalized) -> listOf entry
publish     : listOf entry -> attrsOf (attrsOf value)
recordOf    : listOf entry -> attrsOf (attrsOf recordEntry)
entry       = { path; namePath; notes; code; manifest; integration;
                upstream; system; value; description ?; }
level       = { notes : listOf str; code : listOf position; }
recordEntry = { from.namePath; notes; code; } | { from.namePath; derivedFrom; }
position    = { project : str | null; file; line : int | null; }
displayName : listOf str -> str
topValue    : attrsOf manifest -> value | attrsOf value
```

`entriesOf` gives the entries that a configuration exports. It gives
an entry for each configuration nested in that configuration, at any
depth, whose manifest records `exportsTo`. Its second argument is what
the `caisson.exported.<integration>` selector selected for each
integration, by integration and then name. Its first argument is what
the configuration adds to the entries it passes up for each
integration:

- `notes` is its `caisson.exportNote.<integration>`, as a list.
- `code` is the files that define its `caisson.exported.<integration>`.
  A selector left at its default adds no file.

The configuration that passes a child up makes the entry, because it
knows the attribute name the child is declared under, such as
`laptop` in `caisson.children.nixos.laptop`. The entry holds the
integration the child is declared under, the integration's upstream
mapping (`exportsTo.upstream`, null when the integration gives none),
the value that the manifest records, and the path from that
configuration to the child. When the integration defines
`exportsTo.name`, the last segment of the path is the name that it
returns. A name that contains `/` is refused. The structural and
flake-parts configurations on the way, and the systems, are segments
of the path. The caisson core module defines
`caisson.exports.configurations` with `entriesOf`.

`publish` is what a caisson top does with the entries. It groups them
by the integration named in each entry. It computes the names in each
group with `lib.caisson.elide` over the paths, and returns the
values as `configurations.<integration>.<name>`. Entries that still
share a name are refused, with their paths. It then derives the
compatibility outputs from `configurations`. It groups the entries
that carry an upstream mapping by the mapping's `attrset`, names them
in the same way, and gives each name the value it has in
`configurations`. An attribute set that holds the entries of one
integration therefore has the same names as
`configurations.<integration>`. The flake-parts caisson top writes
the result into the flake outputs, and the structural caisson top
writes it into what it returns.

`recordOf` is the export record for the same entries, keyed as
`publish` keys the values. For each name in `configurations`, the
record has these fields:

- `from.namePath` is the path from the caisson top to the
  configuration, by attribute names, before any
  `caisson.exported.<integration>` renamed them. So it addresses the
  configuration manifest under `children` in the caisson top manifest.
- `notes` holds the sentence that `exportsTo.name` in the integration
  wrote, when it wrote one. Then it holds the
  `caisson.exportNote.<integration>` from each configuration that the
  entry passed through.
- `code` holds the files that define `caisson.exported.<integration>`
  in each of those configurations, and the file and line number where
  the integration gives its `exportsTo`. The order is the same, from
  the configuration up to the caisson top.

For each name in a compatibility output, the record has `from.namePath`,
as above, and `derivedFrom`, the path of the value it is derived from,
such as `[ "configurations" "nixos" "laptop" ]` for
`nixosConfigurations.laptop`. The notes and the code are on the entry
under `configurations`.

A position is `{ project; file; line; }`, with the line number in
`line`. A file inside a source in the Nix store is written relative to
that source, such as `configs/flake-parts/proj/default.nix`. `project`
names the project whose source holds the file, as
[`projectOfFile`](#projectoffile) names it from the library manifest:
`caisson` for a file of caisson that the library lists under that
name, and the `name` of the library for a file under its `root`.
`project` is null for a file that no source the library knows holds,
and the file is then written as above. Every position that caisson
records in a manifest has this shape: the `code` of an export record
entry, of a check, of a check category, and of a check stage, the
positions in `childrenCode`, `exportsToPosition`, the `position` in
`moduleImports` and in `evaluatorArgs`, and the `position` of an
`upgrade`. For a `caisson.exported.<integration>` selector, the
position names the file that holds its definition.
The module system records a module imported from a directory under
the directory, and the position names the `default.nix` in that
directory, the file Nix reads. The module system records the file
that holds each definition of an option and not the attribute set the
definition is written in. Nix gives the position of an attribute only
from the attribute set that holds it, through
`builtins.unsafeGetAttrPos`. It has no builtin that gives the
position of a function. A selector is a function, so the position
for a `caisson.exported.<integration>` selector has a null `line`. The
flake-parts and structural caisson tops publish their manifest as
`caisson.manifest`, with the record as `exportRecord`. The manifest
also holds `checkRecord`, the check record of the checks the caisson
top gathers, and `checkCategoryRecord`. `checkCategoryRecord` holds
the categories declared for those checks, by name. They are the
categories that the caisson top, every configuration nested in it,
and the test caisson tops of their `caisson.checks` declare. Each is
`{ description; volatile; }`, as `checkCategories` holds it. The
functions `checkRecordOf` and `checkCategoryRecordOf` of
`lib.caisson.integrations` give the two records from the caisson
top's manifest.

`displayName` writes the segments that `elide` keeps as a name, in path order,
separated by `/`. Each name that caisson publishes is written by it.

`topValue` is what a tool reads from a caisson top that is a
configuration evaluated per system. It takes the evaluation results
by system. They are named as anything published is, and the caisson
top name is left out of each, because the file
that returns the caisson top stands for it. A single evaluation result
is the value, and more than one give the values by system.

#### `publicationOf`, `namedByPath`, `exportsOf`

These functions are the parts of `publish` and `recordOf`, for an
integration or a tool that publishes or records entries in another
way.

```
publicationOf : (entry -> a) -> (listOf str -> a -> b) -> listOf entry
              -> attrsOf (attrsOf (a | b))
namedByPath   : listOf { path; ... } -> listOf { name : str; entry; }
exportsOf     : manifest -> listOf exportsTo
```

`publicationOf of derive entries` applies `of` to each entry and keys
the results as `publish` keys the values. In `configurations`, the
results are keyed by integration and then by name. In a compatibility
output, they are keyed by the mapping's `attrset`, then by system for a
mapping that says `bySystem`, then by name. The value there is
`derive` applied to the path of the value in `configurations`, such as
`[ "configurations" "nixos" "laptop" ]`, and to that value. A
compatibility output whose mapping says `single` holds that value for
its one entry with no name key, under each system for an output keyed
by system. It refuses what `publish` refuses: an output keyed by
system with an entry that lacks `bySystem` or a system, an output with
`single` that would hold more than one entry, and entries that would
share a name in one output or in `configurations.<integration>`. It
also refuses an upstream mapping that names the output
`configurations`. `publish` is
`publicationOf (entry: entry.value) (_path: value: value)`, and
`recordOf` applies `publicationOf` to the record fields of each entry.

`namedByPath members` pairs each member with the name it is published
under. Each member has a `path` of `{ type; name; }` segments. The
names are `lib.caisson.elide` over the paths, written by
`displayName`. A name that is alone stays bare, and names that collide
gain the segments that tell them apart. A member that appears with the
same path more than once gets the same name each time.

`exportsOf manifest` is a list that holds the export that the
manifest records in `exportsTo`. The list is empty when `only`
returns false for the manifest. A configuration that is not published
under a name, such as a structural or flake-parts configuration, has
none. A list recorded as `exportsTo` is refused, since a configuration
is published once.

#### `rootChecksOf`

A caisson top checks its root with `rootChecksOf`. The checks come
from the upstream mappings that give `rootChecks` (see
[`mkModuleConfiguration`](#frameworkmodules-mkmoduleconfiguration-ecosystemunit-inecosystem)).

```
rootChecksOf : { entries : listOf entry; system : str; root : nullOr root; }
             -> attrsOf (check // { code : listOf position; })
```

`entries` are the entries that the caisson top publishes, its
`caisson.exports.configurations`. `root` is the `root` given to
`mkLib`. The result is the checks for `system`, by name. The caisson
top declares them beside its `registries` check, so they are gathered
into `checks.<system>` and listed in the check record.

Each compatibility output whose mapping gives `rootChecks` adds the
checks that `rootChecks` returns. For an output whose mapping says
`bySystem`, only the entries evaluated for `system` count.
`rootChecks` receives the manifest and the value of the first such
entry, `root`, and `system`. The check names are read from that call,
so they do not depend on whether the output refuses its entries. The
derivation of each check fails with the output's refusal when the
output takes more than one configuration. The `code` of a check is
the position of `rootChecks` in the mapping, followed by the `code`
of the entry.

The result is empty when `root` is null, and when no entry's mapping
gives `rootChecks`. Among the integrations caisson provides, only
treefmt-nix gives `rootChecks`. Its mapping for `formatter` gives the
`treefmt` check.

A mapping that gives `rootChecks` without `single = true` is refused.
The message names the output attribute set and says to give
`single = true` or to leave out `rootChecks`. A check name that the
`rootChecks` of two outputs give is refused where the names are read.
The message names the check and both outputs, and says to rename the
check in one of them. A check over the root named `registries`, or
named as a default check of the caisson top's integration, is refused
too (see
[`mkModuleConfiguration`](#frameworkmodules-mkmoduleconfiguration-ecosystemunit-inecosystem)).

#### `exportedSelectionOf`

The caisson `core` module applies a configuration's
`caisson.exported.<integration>` selector with
`exportedSelectionOf`, which checks what the selector returns.

```
exportedSelectionOf :
  { integration : str; manifest; option; configurations; }
  -> attrsOf configuration
```

`option` is the option `caisson.exported.<integration>`, and
`manifest` is the manifest of the configuration that declares it.
`configurations` is the value of `caisson.children.<integration>`. The
result is the option's value applied to `configurations`: the
selected configurations, by the name each is exported under. Each
definition of the selector must return an attribute set whose values
are among `configurations`. A value is a manifest, a deferred entry,
or the evaluation results by system of a configuration declared
there. A configuration of the same name from another integration, or
one nested elsewhere, is not among them.

Anything else is refused. The message names the option, the
configuration that declares it, the file of the definition, the name,
and what the selector returned. The names of the selected
configurations are part of the output names, so the refusal fails
every output of the caisson top.

#### `inlineModuleFile`, `showDefinitionFile`

These functions name the file of a module that has none, so that
error messages can say where its definitions came from.

```
inlineModuleFile   : manifest -> str
showDefinitionFile : str | path -> str
```

`inlineModuleFile manifest` is the file that caisson gives the inline
module of the configuration whose manifest is `manifest`, such as
"the inline module of the nixos configuration `laptop`, at
children.system.x86_64-linux.children.nixos.laptop".
An inline module is a `configModule` given as a function, or as an
attribute set with no `_file` and no `key`. The module system names
the definitions of that module with this file, and so do the
refusals that caisson raises.

`showDefinitionFile file` is a file as a caisson message shows it. A
path is shown in backticks. An inline module file is shown as it
reads, since it holds backticks.

#### `positionAt`, `positionOf`, `projectOfFile`, `definitionFileOf`, `definitionPositionOf`, `definitionCodeOf`, `showCode`, `showPath`

These functions give positions in the shape that the manifests
record, and write positions and paths in messages.

```
positionAt           : path -> nullOr int -> position
positionOf           : nullOr { file; line; ... } -> nullOr position
projectOfFile        : path -> nullOr str
definitionFileOf     : path -> str
definitionPositionOf : path -> position
definitionCodeOf     : option -> str -> listOf position
showCode             : listOf position -> str
showPath             : listOf { type; name; } -> str
position = { project : nullOr str; file : str; line : nullOr int; }
```

`positionAt file line` is a position in `file`: the project whose
source holds the file (`projectOfFile`), the file as the record
writes it, and `line`, which may be null. A file inside a source in
the Nix store is written relative to that source, and any other file
as it is. `positionOf position` is that position for what
`builtins.unsafeGetAttrPos` returns, and null for null.
`projectOfFile file` is `lib.caisson.projectOfFile` applied to
the library manifest: the project whose source holds the file, as
[`projectOfFile`](#projectoffile) describes, or null where no source
holds it. A composition with no manifest knows no source.

`definitionFileOf file` is the file that holds a definition that the
module system records as coming from `file`, written as the record
writes files. The module system records a module imported from a
directory under the directory, and Nix reads that module from the
directory's `default.nix`, so a directory gives that file.
`definitionPositionOf file` is the position of that file, with a null
`line`.

`definitionCodeOf option name` gives the positions of the definitions
of the entry `name` of `option`, an option whose value is an attribute
set. For each definition that defines the entry, the position names
the project, the file, and the line number where the definition writes
the name. A definition that carries no position for the name, because
a function built the attribute set, has the file that the module
system records for it and a null `line`.

`showCode code` writes positions as a message writes them,
`<project>: <file>:<line>`, separated by commas. It leaves out the
project where it is null, and the line number where it is null.
`showPath path` writes a path of `{ type; name; }` segments as
`<type> <name>` for each segment, separated by ` / `, as the refusals
of `publish` print a path.

#### `classOfModule`, `showNamePath`, `checkNodesOf`

These functions read a module and the configurations nested in a
configuration, for an integration that checks modules or walks
configurations, and write the messages about them.

```
classOfModule : module -> str | null
showNamePath  : listOf { type; name; } -> str
checkNodesOf  : manifest -> listOf { manifest; namePath; }
```

`classOfModule module` is the class that a module states, or null for
a module that states none. A module with `_class` states that class.
A registered configuration has the class of its integration as its
`_class`. A module read from the registry states the class in its
key, `modules.<class>.<name>@<project>`, and the module that the
registry entry wraps states it in the key
`registered.modules.<class>.<name>@<project>`. A module with both
`_class` and such a key states the class of its `_class`. A module
registered in the class `generic` states no class, since a module of any class may
import it. A function or a path states no class, since reading one
would call the function or import the file.

`showNamePath namePath` writes a path by the attribute names of
configurations as an address under the `children` of the manifests,
such as `children.structural.rack.children.nixos.nas-1`. The empty
path is written as "the caisson top", so a caller passes a path from
the caisson top, such as `lib.caisson.namePathOf` gives and
`checkNodesOf` holds.

`checkNodesOf manifest` lists the configurations whose checks the
configuration of `manifest` gathers. The list starts with that
configuration and goes on with the configurations nested in it, then
those nested in them, and so on. Each comes with its `namePath`, its
path from the caisson top. The `namePath` of the configuration of
`manifest` is `lib.caisson.namePathOf manifest`, which is empty
for a caisson top, and the `namePath` of each nested configuration
extends it. A configuration evaluated per system has the system as a
segment of type `system` above its name. A deferred configuration and
a package config are left out, with the configurations nested in
them.

#### `checksOf`, `checksOutputOf`, `checkRecordOf`, `checkCategoryRecordOf`

A caisson top publishes its checks, its check record, and its check
category record with these functions. The structural and flake-parts
integrations use them for their caisson tops.

```
checksOf : manifest -> attrsOf (attrsOf derivation)
checksOutputOf :
  {
    gathered : attrsOf (attrsOf derivation);
    published : attrsOf (attrsOf derivation);
  }
  -> attrsOf (attrsOf derivation)
checkRecordOf : manifest -> attrsOf (attrsOf checkEntry)
checkCategoryRecordOf :
  manifest
  -> attrsOf {
    description : str;
    volatile : bool;
  }
checkEntry = {
  name;
  system;
  from = {
    namePath;
    check;
  };
  category;
  description;
  volatile : bool;
  requiredFeatures : listOf str;
  code : listOf position;
  top;
}
```

`checksOf manifest` is the checks gathered in the configuration of
`manifest`, as derivations by system and then name. The checks
gathered are those with `enable` that the configuration and the
configurations nested in it record (`checkNodesOf`). A check is named
as a configuration is named in an output keyed by system
(`namedByPath`). Its path is the `namePath` of the configuration that
declares it without the systems, then `{ type = "check"; name; }`. A
check whose name is alone keeps it, and checks of the same name gain
the segments that tell them apart. The segments that the paths share
are dropped, so the names of the checks that a configuration gathers
do not depend on where it is nested. A check is refused when its
derivation is read, in three cases: no configuration declares its
category, its category is declared with different properties, or a
configuration nested in the configuration of `manifest` declares
stages (`caisson.checkStages`). The other checks evaluate. Checks that
still share a name for a system are refused, with their paths.

`checksOutputOf { gathered, published }` is the `checks` output of a
caisson top, by system and then name. `gathered` is the gathered
checks that `caisson.exportedChecks` selects. `published` is the
checks that the configurations nested in the caisson top publish in
`checks` through their `exportsTo`. A name in both for the same system
is refused, with a message that names it and says to rename the check
or the configuration.

`checkRecordOf manifest` is the check record of a caisson top, keyed
as the `checks` output is. For each check, it holds these fields:

- `name` and `system` are the published name and the system.
- `from.namePath` is the path from the caisson top to the
  configuration that declares the check, by the names declared.
  `from.check` is the name of the check in that configuration.
- `category`, `description`, and `volatile` come from the category.
- `requiredFeatures` is the system features that the check demands of
  the machine that builds it. These are the `requiredSystemFeatures`
  of its derivation, or the features that `config.requiredFeatures`
  of a NixOS test turns on.
- `code` is the positions of the definitions that declare the check.
- `top` is for a check of a test caisson top that a `caisson.checks`
  entry declares with a `top`. It holds the entry's name as `name`,
  the name of the check in the test caisson top as `check`, and the
  test caisson top's check record entry as `record`. `record` is null
  when the test caisson top publishes no check record. `top` is null
  for every other check.

`volatile` is refused for a check of a volatile category whose
derivation is not a fixed-output derivation, one whose `drvAttrs`
declare no `outputHash`. Build such a check with
[`mkVolatileCheck`](#mkvolatilecheck). The `checks` output reads the
category and not this field, so it does not refuse such a check. The
flake-parts and structural caisson tops publish the record in their
manifest as `checkRecord`.

`checkCategoryRecordOf manifest` is a caisson top's check category
record, keyed by category name. It holds the categories that the
caisson top and the configurations nested in it record
(`checkNodesOf`). It also holds the categories that the test caisson
tops in their `caisson.checks` declare. These are the categories
declared for the checks that the caisson top gathers. Each entry is
`{ description; volatile; }`, the shape that a manifest's
`checkCategories` uses. A category declared with different properties
is refused when its entry is read, and the other entries can be read.
The flake-parts and structural caisson tops publish the record in
their manifest as `checkCategoryRecord`.

#### `mkIntegration`

`mkIntegration` builds an integration's namespace, such as
`lib.caisson.nixos`, from a declaration of its module class and its
entry points. The guide
[Writing an integration](../guides/writing-an-integration.md#mkintegration)
walks through one.

```
mkIntegration :
  { name       : string            # the namespace, lib.caisson.<name>
  , class      : string            # the module class this integration owns
    # the entry point, a pattern function
  , mkConfiguration                  : pattern -> result
    # the same pattern plus ecosystemArgs
  , mkConfigurationWithEcosystemArgs : pattern -> result
    # what a configuration with no parent returns
  , top        ? null : manifest -> value
  , extra      ? { } : attrs       # further members of the namespace
  } -> { namespace : attrs }
```

`mkIntegration` builds an integration that owns a module class, from a
declaration. The result has the attribute `namespace`.

`namespace` is the value to publish as `lib.caisson.<name>`. It holds
`class`, `mkConfiguration`, `mkConfigurationWithEcosystemArgs`,
`mkModule`, `types`, and `childrenModule`. It also holds
`mkConfigurations` when `mkConfiguration` takes `configModule` as
optional, `mkTopConfiguration` when the declaration gives `top`, and
each attribute of `extra`.

- `class` is the `class` given in the declaration. The registry of
  configurations states it as the `_class` of each configuration
  registered for the integration.
- `mkConfigurations` takes the `mkConfiguration` arguments without
  `configModule`. It returns, by name, a configuration for each
  configuration registered for the integration
  (`lib.caisson.configs.<name>`). Each returned configuration has the
  module registered under its name.
- `types` holds `module`, the option type of a module of `class`, and
  `configuration`, the option type of a configuration of `name`. They
  come from `lib.caisson.integrations.typesOf`, described under
  [Integration namespaces](#integration-namespaces). The types that
  `extra.types` holds are added beside them.
- The entry points come from the declaration. Each is a pattern
  function that hands the admitted arguments to the integration's
  configuration constructor, such as one built with
  `mkModuleConfiguration`. The `mkConfiguration` pattern names the
  arguments that the entry point takes. They are drawn from
  `ecosystemSrc`, `configModule`, `moduleImports`,
  `extraModuleImports`, `excludedDefaultModuleImports`, `tags`,
  `extraTags`, `excludedDefaultTags`, and `defaultPkgs`, plus the few
  arguments its ecosystem adds. An integration that resolves no
  ecosystem source (`structural`, `nemacs`, `caisson-facter`, and
  `nix-unit`) takes no `ecosystemSrc`. colmena takes its hive as
  `hive` and has no `configModule`. A package config runs on no
  package set, so `nixpkgs` takes no `defaultPkgs`. A package config
  of the nixpkgs integration records no declaration and takes no
  tags. The required arguments are bare, and the others default to
  `null`. A comment beside each argument says what it is, and the `at`
  line of the Nix argument error points to that block.
- The `WithEcosystemArgs` variant repeats the entry point pattern and
  adds `ecosystemArgs`. `ecosystemArgs` is merged over the composed call
  before evaluating, so the caller can set or replace anything that the
  evaluator takes.
- `mkModule` is `lib.caisson.mkModule` bound to `class`.
- `extra` is for the attributes that a declaration cannot generate,
  such as a variant entry point, an adapter, or the composition that
  an alternative integration over this class builds on.

`childrenModule` is the module that lets a configuration declare
child configurations of this integration. It declares
`caisson.children.<name>`, `caisson.exported.<name>`, and
`caisson.exportNote.<name>`. An integration written outside caisson
registers a module that imports it where its configurations may be
declared. The caisson integrations have their options declared by
the `core` module, through `childrenModuleOfLib`, so importing
the `childrenModule` of one of them into a caisson evaluation
declares its options a second time.

`top` is what a configuration of the integration returns when it has
no parent, as a function of its finalized manifest. When the
declaration gives it, the namespace has `mkTopConfiguration`, which
takes the same arguments as `mkConfiguration`, finalizes the
configuration with no parent, and applies `top` to the manifest. Its
argument pattern is the pattern that `mkConfiguration` has.

`mkEvaluation { compose, evaluate }` is a helper that composes an
evaluator call from `compose` and `evaluate`. No integration uses it.
`compose` receives the admitted arguments and
returns an attribute set. That set must hold `ecosystemArgs`, the
arguments to the evaluator call, as the integration composed them. It
can hold anything else that `evaluate` needs, such as the resolved
source. `evaluate` receives that set and the call arguments to use,
and returns the evaluation result.

The constructor returns values, not an overlay, because the attribute
names that an overlay produces must not depend on `final`. The overlay
file writes the key itself:

```nix
overlay = final: prev:
  let
    integration = final.caisson.integrations.mkIntegration { ... };
    prevNs = (prev.caisson or { }).nixos or { };
  in
  {
    caisson = (prev.caisson or { }) // {
      nixos = prevNs // integration.namespace // {
        types = (prevNs.types or { }) // integration.namespace.types;
      };
    };
  };
```

The namespace merges over what an earlier overlay put under its name,
so an attribute that the earlier overlay added stays beside the
integration's attributes. Its `types` merges the same way, so a type
an earlier overlay added stays beside `module` and `configuration`.

#### `mkAltIntegration`

`mkAltIntegration` builds a second integration over a module class
that another integration owns, such as `caisson.nixos-minimal` over
the `nixos` class.

```
mkAltIntegration :
    # its key under lib.caisson, e.g. "nixos-minimal"
  { name     : string
    # the integration that owns the class, e.g. final.caisson.nixos
  , over     : attrs
  , mkConfiguration                  : pattern -> result
  , mkConfigurationWithEcosystemArgs : pattern -> result
  , top      ? null : manifest -> value  # as for mkIntegration
  , extra    ? { } : attrs
  } -> attrs                       # the value of lib.caisson.<name>
```

`over` is the integration that owns the class, read through the lib.
The result is the value to publish as
`lib.caisson.<name>`. It holds the entry points from the declaration,
which are pattern functions as for an owner, and the `class` and the
`types` from the owner. The types that `extra.types` holds are added
beside the owner's types, as for `mkIntegration`.
It also holds `mkConfigurations` when `mkConfiguration` takes
`configModule` as optional, `mkTopConfiguration` when the declaration
gives `top`, and each other attribute of `extra`. `mkConfigurations` is built as
`mkIntegration` builds it, keyed by `name`. It returns a configuration
for each configuration registered for the integration that
`mkAltIntegration` builds (`lib.caisson.configs.<name>`), such as
`configs/nixos-minimal/<name>` for `caisson.nixos-minimal`. The result
has no `mkModule`, because modules of the class are registered through
the owner. It has no `childrenModule`,
because its configurations belong to the owner.

The composition that its entry points evaluate over should build on
the composition that the owner publishes. Then the evaluators cannot
produce different configurations from the same arguments.
`caisson.nixos-minimal` composes through `caisson.nixos.compose`.
`caisson.home-manager-minimal` composes through
`caisson.home-manager.configuration`, which builds on
`caisson.home-manager.compose`.

Each integration that caisson ships is declared with these
constructors. `mkIntegration` declares the owners of a class: nixos,
nixos-test, nix-unit, flake-parts, structural, home-manager, colmena,
caisson-colmena, disko, caisson-disko, terranix, system-manager,
nix-darwin, hjem, caisson-facter, caisson-microvm,
caisson-nixops4-composite, caisson-nixops4-resource, nixops4,
treefmt-nix, nvf, nixvim, nemacs, nix-topology, kubenix, nixidy, and
nixpkgs.
`mkAltIntegration` declares `caisson.nixos-minimal`,
`caisson.microvm`, and `caisson.home-manager-minimal`.
`caisson.nixos-minimal` and `caisson.microvm` evaluate the class that
nixos owns, and `caisson.home-manager-minimal` the class that
home-manager owns. Each overlay file holds the composition, the
evaluator step, the patterns, and the extras for its integration, and
nothing else.

#### `findsModuleByName`, `configurationsOf`

`findsModuleByName` tells whether an integration's `mkConfiguration`
finds its module under the configuration's name. `configurationsOf`
builds such an integration's `mkConfigurations`.

```
findsModuleByName : (pattern -> configuration) -> bool
configurationsOf  : str                           # the integration's name
                 -> (pattern -> configuration)    # its mkConfiguration
                 -> (pattern -> attrsOf configuration)
```

`findsModuleByName` returns true when `mkConfiguration` takes
`configModule` as optional, and false when it requires `configModule`
or does not take it. It reads the argument pattern and calls nothing.

`configurationsOf name mkConfiguration` returns a function with
`mkConfiguration`'s argument pattern without `configModule`. Called
with arguments, it returns, by name, a configuration for each
configuration registered for the integration
(`lib.caisson.configs.<name>`). It builds each as `mkConfiguration`
builds it from those arguments, so each configuration has the module
registered under its name. It refuses a call that passes
`configModule`.

`mkIntegration` and `mkAltIntegration` use both functions. Each gives
the integration it builds `mkConfigurations = configurationsOf name
mkConfiguration` when `findsModuleByName mkConfiguration` holds, with
the integration's name as `name`. An integration written without
`mkIntegration` or `mkAltIntegration` can give itself the same
`mkConfigurations` with `findsModuleByName` and `configurationsOf`.

#### `typeOfFinalized`

`typeOfFinalized` tells which integration a configuration belongs to
from what calling it returned, so an option can refuse a
configuration of the wrong integration.

```
typeOfFinalized : value -> nullOr str
```

The integration is the `type` of a manifest, of a deferred entry, of a
per-system configuration's evaluation results, or of what a per-system
configuration returns where no system is in force
([`mkConfiguration`](#mkconfiguration)). It returns null for any other
value. The configuration option type uses it to read the integration
of a plain function of `{ name, parent }`.

#### `typesOf`

`typesOf` builds an integration's option types, which `mkIntegration`
publishes as `lib.caisson.<name>.types`.

```
typesOf : lib -> { name : str; class : str; }
        -> { module : type; configuration : type; }
```

`typesOf lib { name, class }` gives the option types of the
integration `name`, whose modules are of the class `class`, built on
the nixpkgs library in `lib`. `module` is the nixpkgs `deferredModule`
type, which refuses a definition whose module states another class
(`classOfModule`). A module that states no class is taken as it is.
`configuration` is the type of a configuration or a deferred
configuration of `name`, which refuses a configuration of another
integration (`typeOfFinalized`). `mkIntegration` builds them on the
library that the integration is composed into, and
[Integration namespaces](#integration-namespaces) describes how they
read a definition.

#### `belongsHere`

`belongsHere` tells which entries that a configuration exports belong
to it, for a reader of one integration's configurations.

```
belongsHere : str -> entry -> bool
```

`belongsHere type entry` takes `entry`, an entry of a configuration's
`caisson.exports.configurations`. It is true when no configuration of
the integration `type` sits between the entry and that configuration.
The entry's path runs from that configuration's children down to the
entry. So the entry belongs to the configuration when no segment of
the path before the last is of `type`. Segments of other integrations
and systems do not count. The caisson-colmena integration builds its
nodes from the NixOS configurations that belong to it in this sense.
`belongsHere "nixos"` keeps a NixOS configuration nested in a disk
layout or a structural group, and leaves out a NixOS configuration
that a node declares, such as an image. The nix-topology integration
reads entries the same way.

#### `activatingAncestorOf`, `activatedByOf`, `activatedApartOf`, `checkedAncestorsOf`, `checksMarkerOf`

These functions say which configuration activates a nested
configuration, and which configurations its standalone activation
checks for drift, as
[Drift detection](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift)
describes. The activation and profile modules of caisson read them,
and so does an integration whose configurations are activated.

```
activatingAncestorOf : manifest -> nullOr manifest
activatedByOf        : manifest -> entry -> bool
activatedApartOf     : manifest -> bool
checkedAncestorsOf   : manifest -> listOf manifest
checksMarkerOf       : manifest -> entry -> bool
```

`activatingAncestorOf manifest` is the nearest configuration above
`manifest` that has an activation, the `activation` that
`mkModuleConfiguration` records. It is that configuration's childless
manifest, or null when there is none. A home-manager configuration
nested in a NixOS configuration finds the NixOS configuration. An nvf
configuration nested in that home-manager configuration finds the
home-manager configuration.

`activatedByOf manifest entry` takes `entry`, an entry of the
`caisson.exports.configurations` of the configuration of `manifest`.
It is true when that configuration activates the entry: the entry has
an activation that does not stand alone, and the configuration is the
nearest one above the entry with an activation.

`activatedApartOf manifest` is true when the configuration can be
activated apart from the configurations above it. The configuration
is published under a name (`exportsOf`). The caisson top, the first
configuration above it other than the library and the systems, is not
published under a name, as a structural or flake-parts configuration
is not. A caisson top that is published under a name, such as a NixOS
or a hjem configuration, publishes none of the configurations nested
in it. The `caisson.exported.<integration>` selectors of the
configurations in between are not read, so a configuration that a
selector leaves out counts as published.

`checkedAncestorsOf manifest` lists the configurations above that the
standalone activation checks for drift, nearest first. They are the
configurations with an activation above it, up to and including the
first that stands alone, such as a NixOS configuration. The list is
empty for a configuration that has no activation, that stands alone,
or that cannot be activated apart (`activatedApartOf`).

`checksMarkerOf manifest entry` is true when the standalone activation
of `entry` checks the marker of the configuration of `manifest`, that
is, when that configuration is in `checkedAncestorsOf` of the entry's
manifest. The `activation-marker` modules write the marker only then.

#### `systemConfigurationActivation`, `markerOf`, `markerFileName`, `profilesSetBySystemConfiguration`

An integration whose configurations are activated describes the
activation with these values, and the marker modules write the
marker with them.

```
systemConfigurationActivation :
  { standsAlone = true; identity : manifest -> nullOr str;
    marker : manifest -> str; }
markerOf :
  manifest -> nullOr { path : str; identity : str; text : str; }
markerFileName                   : manifest -> str
profilesSetBySystemConfiguration : manifest -> attrsOf str
```

The `activation` that an integration passes to
`mkModuleConfiguration` holds `identity` and `marker`, each a function
of a manifest. It also holds `standsAlone`, true for a configuration
that is applied on the computer it describes.
`systemConfigurationActivation` is that value for a NixOS, nix-darwin,
or system-manager configuration. Its identity is the store path of
the configuration's system, `outputs.toplevel`, and null for a
configuration that builds none, as the nixos-minimal integration can
produce. Its marker is `/etc/caisson/marker.json`, which the module
`activation-marker` of its class writes. It stands alone. A NixOS
configuration nested in another NixOS configuration, such as an
image, is applied on a different computer, and the marker under
`/etc` that it finds there is the marker it wrote. The nixos,
nix-darwin, system-manager, and microvm integrations pass it.

`markerOf manifest` is what the configuration's activation writes into
its marker, computed from its childless manifest. `path` is the shell
text of the marker's path, `identity` is the SHA-256 digest of the
store path of the identity, and `text` is the JSON
`{ "identity": "<digest>" }`. It is null when the configuration has no
activation or no identity.

`markerFileName manifest` is the file name of the marker of a
configuration that is activated for a user,
`<integration>-<name>.json`. `<name>` is the configuration's attribute
name, `default` when it has none, with each `/`, `"`, `$`, backtick,
and `\` replaced by `_`. The home-manager and hjem integrations name
their markers with it, and a NixOS configuration's marker records the
profiles of a nested configuration under it.

`profilesSetBySystemConfiguration manifest` gives, by profile name,
the profiles of the configuration that a switch of the NixOS or
nix-darwin configuration above sets. Those are the profiles with
`setBy = "systemConfiguration"` in the configuration's profile
adapter, `activation.profileAdapter`. Each value is the SHA-256 digest
of the store path that the profile holds once the configuration is
applied. The result is empty for a configuration without a profile
adapter, or whose profiles the configuration above does not set. The
marker of the configuration above records these digests, and the
drift check of the configuration compares them (`driftCheckOf`).

#### `driftCheckOf`, `standaloneActivationOf`

An integration whose configurations are activated builds its
standalone activation with these functions.

```
driftCheckOf :
  { jq : str; optionText : str; profiles ? attrsOf str; }
  -> manifest -> str
standaloneActivationOf :
  { pkgs; package : derivation; check : str; omit ? listOf str;
    arguments ? str; } -> derivation
```

`driftCheckOf { jq, optionText, profiles } manifest` is the shell text
with which the standalone activation checks for drift. For each
configuration in `checkedAncestorsOf manifest` that has an identity,
it compares that configuration's marker with the digest of its
identity as this configuration was built for it. It prints a warning
to standard error when the marker is missing or holds another
identity, and does not stop the activation. `jq` is the path of a jq
executable. `optionText` names the option that turns the warning off,
for the message. `profiles` are the profiles of this configuration
that the configuration above, which stands alone, sets
(`profilesSetBySystemConfiguration`). For each of them, the check also
compares the digest that the marker above records with the digest of
what the profile holds in this configuration, and prints a warning
when they differ. The text is empty when no configuration above has
an identity to check.

`standaloneActivationOf { pkgs, package, check, omit, arguments }`
builds the standalone activation from `package`, the activation
without a check. Its `activate` is a program that runs `check`, then
`arguments`, then `activate` from `package` with the same arguments.
`arguments` is shell text that can change the arguments with `set --`.
The other entries are links to those of `package`, except the entries
that `omit` names, so a tool that reads more than `activate` finds
them. The program is also the `passthru` attribute `activate`, whose
`text` is the program. When `check` is empty, the result is `package`,
so a configuration with nothing above it to check has one activation.
The home-manager integration omits `gen-version`, so that
`home-manager switch` does not set the profile itself.

#### `profileOf`, `profilesActivatedBy`, `profileClashAssertionOf`, `safeName`, `profileFontDirsOf`, `profileFontsConfOf`, `profileTopValue`

The nvf, nixvim, and nemacs integrations keep their programs in Nix
profiles with these functions, as
[Profiles](#profiles-caissonprofile-activation) describes. The profile
activation modules of caisson activate the profiles with them.

```
profileOf :
  { pkgs; manifest; kind : str; package : derivation; warn ? true; }
  -> { activationPackage; standaloneActivationPackage; profile; }
profile = { path : str; kind : str; name : str; package : derivation;
            scope : "system" | "user"; }
profilesActivatedBy     : manifest -> listOf entry -> listOf entry
profileClashAssertionOf :
  manifest -> str -> listOf entry -> { assertion : bool; message : str; }
safeName           : nullOr str -> str
profileFontDirsOf  : listOf str -> str
profileFontsConfOf : listOf str -> str
profileTopValue    : attrsOf manifest -> value | attrsOf value
```

`profileOf` gives the outputs of a configuration that is a program
kept in a Nix profile. The profile's path depends on the nearest
configuration above with an activation (`activatingAncestorOf`). When
that configuration stands alone, the profile is a system profile,
`/nix/var/nix/profiles/caisson/<kind>/<name>`, with
`scope = "system"`. Otherwise, and for a caisson top, it is a user
profile, `$HOME/.local/state/caisson/profiles/<kind>/<name>`, with
`scope = "user"`. `<name>` is `safeName` of the configuration's
attribute name. `activationPackage` holds `activate`, which points the
profile at `package` with `nix build --profile` when the profile
points elsewhere. After such a switch, `activate` refreshes the
fontconfig cache of the profile's `share/fonts` directory, when there
is one. `standaloneActivationPackage` is `standaloneActivationOf` over
`activationPackage`, with the check that `driftCheckOf` gives with
``optionText = "`caisson.drift.warn`"``. With `warn = false`, it has no
check.

`profilesActivatedBy manifest configurations` gives the entries of
`configurations`, the configuration's
`caisson.exports.configurations`, that the configuration activates as
profiles. Those are the entries with a `profile` output, evaluated for
the configuration's system, that the configuration activates
(`activatedByOf`). A home-manager configuration nested in this
configuration activates the profiles nested in it, so those are left
out.

`profileClashAssertionOf manifest what profiles` is the assertion with
which a configuration refuses `profiles`, the entries it activates,
when more than one of them has the same profile path. Two
configurations of the same kind and name, nested in different places
under the configuration, would share the profile and its unit. `what`
names the configuration in the message. The message lists each such
path with the places of the configurations that share it, from below
the configuration and without the system nodes, and says to give each
a different name.

`safeName name` is a configuration's attribute name for use in a path:
`default` for null, with each `/`, `"`, `$`, backtick, and `\`
replaced by `_`.

`profileFontDirsOf paths` gives a fontconfig `<dir>` element for the
`share/fonts` directory of each profile in `paths`, the profile paths
as shell text that may name `$HOME`. It writes `~` for `$HOME`, which
fontconfig expands. A profile with no such directory adds no font,
and fontconfig ignores the element. `profileFontsConfOf paths` is the
same elements as a whole fontconfig file, for a configuration that has
no option to add them to.

`profileTopValue evaluations` is what a tool reads from an nvf,
nixvim, or nemacs caisson top. It is `topValue` of the evaluations,
where each evaluated configuration has the standalone activation of
its profile as `activationPackage` and the profile as `profile`, as
those configurations are published where they are nested. The nvf,
nixvim, and nemacs integrations pass it to `mkIntegration` as `top`.

### `eval-weight`

`eval-weight` measures how much work evaluating a flake takes.

- **Source:** `lib-overlays/tooling/eval-weight/`

`eval-weight.mkCheck` builds a check derivation that measures
evaluation scenarios in a sandbox. The check fails when a
deterministic metric exceeds a baseline committed to the repository.
See [Evaluation weight](../eval-weight.md).

`eval-weight.mkReportApp` builds a shell program that measures the
live flake attributes on the machine it runs on and reports where the
evaluation weight goes. Its numbers, especially the CPU and wall
clock columns, compare only between runs on the same machine and
store.

```nix
lib.caisson.eval-weight.mkReportApp {
  # package set: the set the program is built from
  pkgs,
  # string: the name of the program
  name ? "eval-weight-report",
  # package: the Nix the program runs
  nix ? pkgs.nix,
}
```

### `mkMemoizedDerivationRead`

`mkMemoizedDerivationRead` builds functions that read the content of
a derivation and memoize the result.

- **Source:** `lib-overlays/tooling/mk-memoized-derivation-read.nix`

The source file header describes them.

### `mkVolatileCheck`

`mkVolatileCheck` builds a check whose result depends on something
outside the build, such as a service on the network. Such a check
belongs to a category that the configuration declares volatile.

- **Source:** `lib-overlays/tooling/mk-volatile-check.nix`

A configuration declares such a check with the derivation it
returns. This
flake-parts configuration declares the category `online` and a check
in it under `perSystem`:

```nix
{{#include ../../examples/volatile-checks/configs/flake-parts/mirror-probes/default.nix}}
```

The derivation is a fixed-output derivation. Nix lets the builder of a
fixed-output derivation reach the network, and in exchange the
derivation declares its output hash in advance. The builder runs
the program. When the program exits with status 0, the builder writes the
pass marker, a file holding the line `pass`, as its output. When the
program fails, the build fails and leaves nothing in the store.

The program runs with no arguments. It is one of:

- a derivation with `meta.mainProgram`, such as the derivation
  `pkgs.writeShellApplication` returns, whose executable `lib.getExe`
  names;
- a derivation without `meta.mainProgram` whose output is an executable
  file, such as the derivation `pkgs.writeShellScript` returns;
- a string naming an executable inside a store path, such as
  `"${pkgs.curl}/bin/curl"`;
- a path, which Nix copies into the store.

The builder sets no `PATH`, so the program above puts curl on its `PATH`
with `runtimeInputs`. The build sandbox has no CA bundle, so the program
names the `pkgs.cacert` bundle. The Nix process that runs the build
passes on to the program the environment variables that `impureEnvVars`
names.

Nix computes the output path of a fixed-output derivation from its name
and the declared hash alone, and every pass marker has the same hash.
The marker is named `<name>-<identity>`. The identity is a hash of the
derivation's other attributes: the system, the builder, its arguments,
the full path of the program, and `impureEnvVars`. Two checks share a
marker only when their builds run the same executable with the same
builder, for the same system, with the same variables passed to it. Two
executables in the same store path have different markers. While the
build stays the same, the marker path stays the same. A marker already
in the store, or in a cache, counts as a pass without the program
running. `topside check build --rerun-volatile` builds the marker
again with substitution off and `--rebuild`.

## Integration namespaces

An integration connects one tool's module system, such as NixOS or
home-manager, to caisson. It declares that tool's configurations and
evaluates them. This part documents what each integration puts under
`lib.caisson.<name>`. To pick one, see
[Integrations](integrations.md).

Each integration is a library overlay that the caisson flake exports,
as `libOverlays.<ecosystem>`. Composing an integration adds its
attribute set `lib.caisson.<ecosystem>`, documented below. The
flake-parts integration also adds `lib.flake-parts`, a copy of the
flake-parts library instantiated over the composed lib. An entry
point of an integration that resolves an ecosystem source takes its
ecosystem as an `ecosystemSrc` argument. Each
ecosystem, flake-parts included, is resolved from the consumer's
composition.

An integration resolves its ecosystem source in this order:

1. the explicit `ecosystemSrc` argument, applied to `dependencies`
   through `selectedEcosystemSrc`;
2. the source that `defaultEcosystemSrc dependencies` returns for
   `<name>`, where `defaultEcosystemSrc` is a `mkLib` argument that
   the manifest carries;
3. the source named exactly `<name>` in the `dependencies` passed to
   `mkLib`.

A selection that returns null, and a `defaultEcosystemSrc` entry that
is null, give no source, and the next place is used.

The name is the ecosystem that the integration wraps, and
integrations can share an ecosystem. The table in
[Integrations](integrations.md) gives each integration's ecosystem
keys, and [Ecosystem sources](integrations.md#ecosystem-sources) gives
the source each key takes. The integrations `structural`, `nemacs`,
`caisson-facter`, and `nix-unit` resolve no ecosystem source. When
none of these places gives a source, the entry point throws an error
that names them. A composition built without `mkLib` has no manifest,
and accepts only the explicit argument.

The integrations share these conventions:

- Every integration exports `mkConfiguration` (evaluate the ecosystem
  module system with the selected class modules) and, where it has a
  module class, `mkModule`, the form a flake registers modules of that
  class with (`lib.caisson.mkModule` bound to the class). Variants and
  helpers specific to the ecosystem sit beside them under the same
  namespace. An integration whose configurations can stand as a
  caisson top also exports `mkTopConfiguration`; `caisson.nixos-test`
  and `caisson.nix-unit` declare their configurations inside other
  configurations and have none.
- Every integration exports `types`, the option types that
  `mkIntegration` builds from its name and its class. `types.module`
  is the option type for a module of the class. It is the nixpkgs
  `deferredModule` type, and it refuses a definition whose module
  states another class. A module states its class with `_class`. A
  module read from the registry states its class in its key,
  `modules.<class>.<name>@<project>`. A function or a path states no
  class, and the type takes it as it is. `types.configuration` is the
  option type for a configuration of the integration, and it takes
  what `mkConfiguration` returns. A configuration of another
  integration is refused when it is finalized, and the message names
  the option and the file that define it. The type reads the
  integration from the `type` in the configuration manifest, and it
  forces nothing more of the manifest. An integration that evaluates a
  class another integration owns, such as `caisson.nixos-minimal`,
  exports the `types` from the owner.

  ```nix
  { lib, ... }:
  {
    options.hostModules = lib.mkOption {
      type = lib.types.listOf lib.caisson.nixos.types.module;
      default = [ ];
    };
  }
  ```

  A definition of `hostModules` that holds
  `lib.caisson.modules.homeManager.default` fails with a message that
  names the definition, the class `homeManager` and the class `nixos`.
- `configModule` is the top-level module. It is always a single
  module, and further modules are composed with `imports`. The
  selected class modules are applied beside it. A `configModule`
  written inline is a function, or an attribute set with no `_file`
  and no `key`. It gets a `_file` that names it as the inline module
  of the configuration, with its path, such as "the inline module of
  the structural configuration `group`, at children.structural.group".
  A module system error about one of its definitions names it so, such
  as an error about a definition of an option that does not exist.
  The refusals that caisson raises name it so too. A file and a
  registered configuration keep the file they have. When
  `configModule` is absent, the config module is the configuration
  registered under the configuration name for its integration,
  `lib.caisson.configs.<integration>.<name>`. A configuration with
  nothing registered under its name is refused. The error names the
  path the module is expected at, `configs/<integration>/<name>`, and
  lists the configurations registered for the integration. So a name
  that differs from its registered file name fails. A `name` on
  `mkLib` that names no registered caisson top fails too. The file
  registered for a configuration is not available to the
  configurations nested inside it. Suppose a configuration takes the
  file registered as `configs/nixos/laptop` by its name. A lookup of
  `laptop` for nixos by name, in that configuration or in any
  configuration nested in it, is refused. So when the file registered
  for a NixOS configuration `laptop` declares
  `caisson.children.nixos.laptop = lib.caisson.nixos.mkConfiguration { };`,
  the outer `laptop` evaluates and the nested `laptop` is refused. Where
  the `ping` and `pong` files declare each other's configurations, the
  first configuration whose name repeats a name above it is refused.
  Under a `ping`, that is the `ping` nested in its `pong`. The error
  names the configuration refused, its path, and the configuration
  nested above it whose file it is. The refusal fails only the outputs
  that come from the nested configuration. A configuration given
  `configModule` takes no file by its name and is not refused: a NixOS
  configuration `laptop` may declare a NixOS configuration `laptop` with
  another module. The configuration stays registered for the
  configurations beside it and for every other reader of
  `lib.caisson.configs`. A caisson top whose `mkLib` call passes no
  `name` has no name to find a registered configuration under. With
  configurations registered for its integration, it is refused. The
  error lists them and asks for a `name` or a `configModule`. With none
  registered for its integration, such as in a project that only
  registers modules, it has no config module. A configuration that has
  no config module passes `configModule = { }`. A nested structural
  configuration and the package config `default` need no registration.
  Each has no config module when nothing is registered under its name.
  A structural caisson top needs no registration where nothing is
  registered for the structural integration. Where configurations are
  registered for it, a structural caisson top whose name finds none of
  them is refused.
- `defaultPkgs` is taken by the nixos, nixos-minimal, nixos-test,
  nix-unit, nix-darwin, hjem, home-manager, home-manager-minimal, terranix,
  flake-parts, structural, caisson-colmena, colmena, caisson-disko,
  disko, caisson-microvm, microvm, nemacs, caisson-facter,
  caisson-nixops4-composite, caisson-nixops4-resource, nixops4, nvf,
  nixvim, treefmt-nix, nix-topology, kubenix, nixidy, and system-manager entry
  points. It selects the package set that the configuration runs on,
  from the package configs that the composition declares (see
  `caisson.integrations.pkgSetOf`). The modules read each package
  config by name from `lib.caisson.nixpkgs.pkgSets.<name>`.
- An integration whose evaluation result has a system declares default
  checks in its declaration. A NixOS configuration declares
  `toplevel`, a nixos-test configuration declares `test`, and a
  nix-unit configuration declares `unit`. A flake-parts configuration
  is not evaluated for one system. It declares the default check
  `<package>-package` for each package in its `packages` output, for
  each system in its `systems`. A configuration declares or annotates
  its checks under `caisson.checks`. The caisson top gathers them
  under `checks.<system>`, and `caisson.exportedChecks` selects which
  of them it publishes. See the [options reference](./options.md).
- The signature lists all that an entry point takes. An entry point
  takes exactly the arguments listed for it, and composes the
  evaluator call from them. Nothing else is passed on. An unknown or
  missing argument is the Nix function-argument error, raised at the
  call site. The error points at the entry point pattern, whose
  comments name the argument to use instead, where caisson has one.
  So an evaluator argument cannot be silently overwritten, such as
  `modules`. It cannot be silently dropped, such as an argument that
  the `caisson.nixos-minimal` evaluator does not take. It cannot cause
  a conflict inside the evaluator, such as `pkgs` beside the
  `nixpkgs.pkgs` that caisson sets.
- The `mkConfigurationWithEcosystemArgs` variant of each entry point
  gives the caller everything that the evaluator takes, on purpose. It
  takes the same arguments and `ecosystemArgs`, an attribute set merged
  over the composed evaluator call as it is, last. Anything the
  evaluator accepts can be set or replaced there, including what
  caisson composed, such as `modules` and the package set. The name
  says what the caller takes on: from there on, the caller has to know
  how the evaluator behaves.
- Special arguments go in `ecosystemArgs`, under the name that the
  evaluator takes them by. That name is `specialArgs` for most
  evaluators, `extraSpecialArgs` for home-manager and nixidy, and
  `extraArgs` for terranix. They join the special arguments that
  caisson supplies. Those are the composed library as `lib`, and the
  integration arguments, such as `osConfig` and `osClass` for
  home-manager, `pkgs` and `userborn` for system-manager, and
  `resourceProviderSystem` for the NixOps4 integrations. A special
  argument that names one that caisson supplies is refused. The
  message says to pass a fact through a lib overlay entry, and a
  module argument through `_module.args` in a module.
- `moduleImports` is a function of the lib that the evaluation runs
  on, and returns the list of modules to apply, such as
  `lib: [ lib.caisson.modules.<class>.<name> ]`. The default selects
  each entry named `default` (`default`, `<project>/default`).
  `extraModuleImports` has the same shape and adds to the selection,
  whichever it is. A selection refuses a module registered in a class
  other than the one being evaluated, and takes a module in the
  `generic` class (see `moduleImportsOf`). The framework module, each
  entry named `core`, applies before the selection, whatever it is.
  The list is shaped like `libOverlayImports`. For list-typed
  options where order matters, use `mkOrder` and not the position in
  the selection.

### `caisson.structural` (module class `structural`)

A structural configuration groups other configurations, or serves as
a caisson top that only exports registry entries. It evaluates no
tool's modules.

- **Source:** `lib-overlays/structural/default.nix`

This integration evaluates the `structural` class. It wraps no
ecosystem, and its class holds the caisson `core` module and nothing
else: the manifest, the child configurations, the registry selectors,
and `caisson.exports`. A structural configuration has these uses:

- the caisson top of a repository whose point is what it exports, such
  as the `default.nix` in caisson;
- a group of configurations nested in another configuration under
  `caisson.children.structural`.

- `mkModule : freeformModule -> module` registers a structural module.
- `mkConfiguration` builds a structural configuration:

```
mkConfiguration :
    # structural class
  { configModule  ? (the configuration registered under the name)
                  : module
    # selection from lib.caisson.modules.structural
  , moduleImports ? (every entry named default)
                  : lib -> listOf module
    # added to the selection
  , extraModuleImports ? null : lib -> listOf module
    # removed from the default selection
  , excludedDefaultModuleImports ? null : lib -> listOf module
    # in place of the default tags
  , tags          ? null : listOf str
    # added to the tags
  , extraTags     ? null : listOf str
    # removed from the default tags
  , excludedDefaultTags ? null : listOf str
    # the package set selection
  , defaultPkgs   ? null : attrsOf pkgs -> pkgs
  } -> configuration
```

Returns a configuration, called with `{ name, parent }`, built with
`lib.caisson.mkConfiguration`. The parent that declares it under
`caisson.children.structural.<name>` finalizes it, and
`mkTopConfiguration` finalizes it in a caisson top. Nothing is
evaluated until the manifest is read.

caisson evaluates these modules with `evalModules`, over the lib that
the current evaluation runs on:

- the framework module, which is each `core` in the class and the
  caisson `core`, read through the integration closure;
- the selected structural modules;
- the config module.

When `configModule` is absent, the config module is the configuration
registered under the configuration name,
`lib.caisson.configs.structural.<name>`. A nested structural
configuration has no config module when nothing is registered under
its name. A structural caisson top has no config module when nothing
is registered for the structural integration. Where configurations
are registered for it, a caisson top whose name finds none of them is
refused, and the error lists them.

- `value` in the manifest is the evaluation result as `evalModules`
  returned it (`config`, `options`).
- `outputs.exports` is `caisson.exports`: the `lib`, `libOverlays`,
  `modules`, `pkgOverlays`, `evalDataDirs`, and `sourceDirs` that the
  selectors chose.
- `children` holds the child configurations.

The integration wraps no ecosystem, so the signature has no
`ecosystemSrc`.

- `mkConfigurations` builds a configuration for each configuration
  registered for the integration as `configs/structural/<name>`. It
  builds each as `mkConfiguration` builds it without `configModule`.
- `mkConfigurationWithEcosystemArgs` is the `WithEcosystemArgs`
  variant. `ecosystemArgs` is merged over the `evalModules` call
  (`class`, `modules`), and its `specialArgs` join `lib`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration with `lib.caisson.finalizeTop`. It returns
  `outputs.exports`, with the configuration manifest beside it as
  `caisson.manifest` and the composed library that the configuration
  is evaluated with as `lib`. That is what `default.nix` returns, for
  a reader that indexes attributes of what the file returns.

### `caisson.flake-parts` (module class `flake`)

A flake-parts configuration evaluates flake-parts modules into flake
outputs. A flake's caisson top is usually one.

- **Source:** `lib-overlays/flake-parts/default.nix`
- `mkModule : freeformModule -> module` registers a flake-parts
  module. It is `lib.caisson.mkModule` bound to the `flake` class.
- `mkConfiguration` builds a flake-parts configuration:

```
mkConfiguration :
    # flake class
  { configModule  ? (the configuration registered under the name)
                  : module
    # the flake-parts source
  , ecosystemSrc  ? null : dependencies -> source
    # selection from lib.caisson.modules.flake
  , moduleImports ? (every entry named default)
                  : lib -> listOf module
    # added to the selection
  , extraModuleImports ? null : lib -> listOf module
    # removed from the default selection
  , excludedDefaultModuleImports ? null : lib -> listOf module
    # in place of the default tags
  , tags          ? null : listOf str
    # added to the tags
  , extraTags     ? null : listOf str
    # removed from the default tags
  , excludedDefaultTags ? null : listOf str
    # the package set selection
  , defaultPkgs   ? null : attrsOf pkgs -> pkgs
    # pins added to those of the parent
  , dependencies  ? null : attrsOf source
  } -> configuration
```

  Returns a configuration, called with `{ name, parent }`, built
  with `lib.caisson.mkConfiguration`. A parent that declares it
  under `caisson.children.flake-parts.<name>` finalizes it, and
  `mkTopConfiguration` finalizes it in a caisson top. The evaluator
  call is `evalFlakeModule` from flake-parts, over the lib that the
  current evaluation runs on.

  - `value` in the manifest is the evaluation result (`config`,
    `options`).
  - `outputs.flake` is what `mkFlake` from flake-parts returns from it.
  - `outputs.exports` is `caisson.exports`.
  - `children` holds the child configurations.

  When `configModule` is absent, the config module is the
  configuration registered under the configuration name,
  `lib.caisson.configs.flake-parts.<name>`. A configuration with
  nothing registered under its name is refused.

  The flake-parts `inputs` are the pinned `dependencies` from the
  manifest. The integration builds `self` as Nix does for a flake.
  `self` is the evaluation outputs, with the root's source info beside
  them, and with the dependencies as `self.inputs`. The source info is
  the root's fields less `path`, `dirty`, and every field that is
  null. So `self` and `self.sourceInfo` hold the source-info names
  that Nix gives the `self` of the same flake. A composition with no
  root names no source tree, so its `self` holds no source info.
  Reading that `self.outPath` is refused. The flake-parts
  `inputs` hold `self`, and `self.inputs` does not. So flake-parts
  modules receive `self`, `self'`, and `inputs` as they would under
  Nix flake evaluation.

  `dependencies` adds pins to those of the parent, as a pin reader
  returns them, such as
  `lib.caisson.pins.flake-compat lib.caisson.evalDataDirs.flake-pins.dev-dependencies`.
  The flake-parts `inputs` hold both. So do the dependencies that the
  configurations nested in it resolve their ecosystem sources from. A
  name that the parent already pins keeps the parent's pin, and the
  manifest records the added pin under
  `shadowedDependencies.<name>`. The caisson top refuses
  `dependencies`, because its pins are the ones passed to `mkLib` (see
  [Nested configurations](../concepts/nested-configurations.md)).

  `moduleImports` selects from the `flake` class in
  `lib.caisson.modules`, the registry that each integration selects
  from. So a module can be selected whether it was registered locally,
  added by an overlay, or came from a listed project. flake-parts
  itself resolves as each ecosystem does: from `ecosystemSrc`, from the
  source that `defaultEcosystemSrc dependencies` returns for
  `flake-parts`, or from the pinned source named `flake-parts`. It is
  instantiated over the composed library. The configuration name sets
  `moduleLocation`, so the module system deduplicates an exported
  module across revisions. A flake-parts configuration declares its
  checks for each system in its `systems`, under `perSystem`. Each
  entry in `checks` there is a check in the `build` category, such as
  `checks.treefmt` from treefmt-nix.
  `caisson.checks` declares more checks and annotates the others, as
  in any configuration. The integration adds a default check for each
  package in the `packages` output. The check for the package `hello`
  is `hello-package`, in the `build` category, and it builds the
  package. `nix flake check` evaluates the flake packages and builds
  none of them. This check builds them. An entry in `checks` under such
  a check name is refused, and so is a `caisson.checks` entry with a
  `derivation`. The refusal comes when the checks are read. The error
  names the entry and where it is defined. It also names the package
  whose check has that name. The entry takes another name.
  `caisson.checks.hello-package` without a `derivation` annotates the
  check for the package `hello`, and
  `caisson.checks.hello-package.enable = false` turns it off.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalFlakeModule` call last. Its
  `specialArgs` join `lib`, which it may not name.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration with `lib.caisson.finalizeTop`, under the `name`
  given to `mkLib`. Without `configModule`, its config module is
  `configs/flake-parts/<name>`, and a `name` with nothing registered
  there is refused. Without a `name` on `mkLib`, it is refused when
  `configs/flake-parts` holds a configuration. The error lists the
  configurations there. A project with nothing registered there, such
  as a library that only registers modules, gets a caisson top with no
  config module. It returns the flake outputs, `outputs.flake`. A
  `flake.nix` returns that value from `outputs`. A caisson top without a
  flake that keeps flake-parts returns it from `default.nix`.
- `mkConfigurations` builds a configuration for each configuration
  registered for the integration as `configs/flake-parts/<name>`. It
  builds each as `mkConfiguration` builds it without `configModule`.

### `caisson.nixos` (module class `nixos`)

A NixOS configuration describes a NixOS system. caisson evaluates it
with NixOS's `eval-config.nix`, as `nixosSystem` does.

- **Source:** `lib-overlays/nixos/default.nix`
- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `nixos` class.
- `mkConfiguration` builds a NixOS configuration, with this signature:

```
mkConfiguration :
    # nixos class
  { configModule  ? (the configuration registered under the name)
                  : module
    # the source under the `nixos` key
  , ecosystemSrc  ? null : dependencies -> source
    # selection from lib.caisson.modules.nixos
  , moduleImports ? (every entry named default)
                  : lib -> listOf module
    # added to the selection
  , extraModuleImports ? null : lib -> listOf module
    # removed from the default selection
  , excludedDefaultModuleImports ? null : lib -> listOf module
    # in place of the default tags
  , tags          ? null : listOf str
    # added to the tags
  , extraTags     ? null : listOf str
    # removed from the default tags
  , excludedDefaultTags ? null : listOf str
    # the package set selection
  , defaultPkgs   ? null : attrsOf pkgs -> pkgs
  } -> configuration
```

  Returns a configuration, called with `{ name, parent }`, built
  with `lib.caisson.mkConfiguration`. A parent that declares it
  under `caisson.children.nixos.<name>` finalizes it, and
  `mkTopConfiguration` finalizes it in a caisson top. `ecosystemSrc`
  selects a nixpkgs source tree from the dependencies passed to
  `mkLib` (`dependencies: dependencies.nixpkgs`). The source resolves
  under the `nixos` key (see
  [Ecosystem sources](../concepts/ecosystem-sources.md)). The evaluator
  is `nixos/lib/eval-config.nix` from that source, over the selected class
  modules and the config module. When `configModule` is absent, the
  config module is the configuration registered under the
  configuration name, `lib.caisson.configs.nixos.<name>`. A
  configuration with nothing registered under its name is refused.

  When the source under the `nixos` key is a flake, as a flake input
  is, the configuration gets what `nixosSystem` in the nixpkgs flake
  adds from that flake. Each is a default that a module may replace:

  - `nixpkgs.flake.source`, the store path of the flake, which puts
    `nixpkgs` in the flake registry and `nixpkgs=flake:nixpkgs` in
    `nix.nixPath`;
  - the flake date and short revision in `system.nixos.versionSuffix`,
    so in the system version;
  - the flake revision as `system.nixos.revision`.

  A source that is not a flake, such as a tree that npins fetched or a
  path, gets none of these, as with `eval-config.nix` called directly.
  The configurations that other integrations evaluate with NixOS'
  module list get the same: a microvm guest and a node of a colmena,
  nixops4, or caisson-colmena configuration. A nixos-minimal
  configuration has no NixOS module list and gets none of them.

  A NixOS configuration is evaluated per system, so the integration
  passes `perSystem`. A declared configuration has an evaluation result
  for each system that its parent evaluates its children for. In the
  caisson top, those are the `systems` given to `mkLib`. Each
  evaluation result is under the configuration name, below its system,
  in the manifest tree. There is an evaluation result for each system,
  even when there is a single system, and there is none when the
  parent evaluates its children for no system.

  - The `value` of an evaluation result is what the NixOS
    `eval-config.nix` returns.
  - Its `outputs` are `toplevel`, `vm`, `vmWithBootLoader`, and
    `images`, each a reference into `config.system.build`.
  - Its `outputs` also have `exports`, what the configuration exports
    to its parent.

  A module in the NixOS configuration declares child configurations
  under `caisson.children.<integration>`, such as
  `caisson.children.home-manager.alice`. The children see the
  NixOS evaluation result as `nearest.nixos`.

  The package set comes from the composition, through the manifest.
  Each evaluation result runs on the package set that the
  `defaultPkgs` argument selects from the package sets available for
  its system (see `caisson.integrations.pkgSetOf`). caisson defines it
  as `nixpkgs.pkgs`. A configuration that passes no `defaultPkgs` runs
  on what the nearest configuration above it selected. When no
  configuration above selects, it runs on the package set named
  `default`. The modules can also use any package set for that system
  by package config name, from `lib.caisson.nixpkgs.pkgSets`. A
  module reads its configuration name as
  `lib.caisson.evalManifest.name`, and its system as
  `lib.caisson.evalManifest.system`.

  A NixOS configuration records an `exportsTo` whose value is the
  evaluated configuration and whose upstream mapping names
  `nixosConfigurations`. A flake-parts or structural caisson top
  publishes the NixOS configurations exported to it in
  `configurations.nixos`, under names made from their paths. It
  derives `nixosConfigurations` from `configurations.nixos`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration with `lib.caisson.finalizeTop`, and returns what
  a tool reads (see `caisson.integrations.topValue`). With a single
  evaluation result, that is the evaluated NixOS configuration, which
  `nixos-rebuild --file` reads and a test evaluates. With more than
  one, it is the evaluated configurations by system.
- `mkConfigurationFull` is `mkConfiguration`, and also passes the
  nixpkgs `module-list.nix` as `baseModules`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs` (see the conventions above). The eval-config
  argument `baseModules` is one of the arguments it can set. Its
  `specialArgs` join `lib`.
- `mkConfigurations` builds a configuration for each configuration
  registered for the integration as `configs/nixos/<name>`. It builds
  each as `mkConfiguration` builds it without `configModule`.
- `compose : { context?, nixpkgsModule? } -> { lib, manifest } -> args -> { modules, specialArgs, system, pkgSets, src }`
  is the class composition for the current evaluation. It is built
  from what caisson supplies: the framework and selected
  modules, the config module, the package set module, the system, and
  the resolved nixpkgs source. Each entry point here builds on it. An
  integration that evaluates the `nixos` class with another evaluator
  reads it too, so the evaluators cannot build different NixOS systems
  from the same arguments. `nixpkgsModule = false` passes the package
  set as the `pkgs` module argument, for an evaluation without the
  nixpkgs module that NixOS has.

### `caisson.nixos-minimal` (module class `nixos`, owned by `caisson.nixos`)

A nixos-minimal configuration evaluates NixOS modules without NixOS's
base modules, so its config module declares any options it uses.

- **Source:** `lib-overlays/nixos-minimal/default.nix`

It is a second integration over the `nixos` class. Its evaluator is
`evalModules` from `nixos/lib` in its nixpkgs source, with no NixOS base
modules. So the config module declares any options it uses, and the
package set is passed as the `pkgs` module argument, not through
`nixpkgs.pkgs`.

It holds constructors alone. The class, its `mkModule`
(`caisson.nixos.mkModule`), its framework module, and its default
selection belong to the nixos integration. The module list comes from
`caisson.nixos.compose`, so composing it needs the nixos integration
composed beside it. In the manifest tree, its configurations are
nixos configurations. The manifest `type` is `nixos`. A
configuration is declared under `caisson.children.nixos` and
published under `nixosConfigurations`. It is `nearest.nixos` for its
nested configurations.

- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags?, prefix? } -> configuration`
  takes the same arguments as `caisson.nixos.mkConfiguration`, and
  `prefix`.
  It returns the same kind of result, a configuration whose manifest
  has the evaluation result as `value`. The system and the package set
  come from the composition as they do there.
- `mkConfigurations` builds a configuration for each configuration
  registered for the integration as `configs/nixos-minimal/<name>`. It
  builds each as `mkConfiguration` builds it without `configModule`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns the evaluation result.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs` (`prefix`, `modules`). Its `specialArgs` join
  `lib`.

### `caisson.nix-darwin` (module class `darwin`)

A nix-darwin configuration describes the system on a macOS computer.
caisson evaluates it with the `eval-config.nix` that nix-darwin
provides, over the composed library, as `darwinSystem` calls it.

- **Source:** `lib-overlays/nix-darwin/default.nix`

caisson adds to the modules what `darwinSystem` adds:

- `nixpkgs.source`, from the nixpkgs that the composition declares;
- no check of `NIX_PATH`;
- `nixpkgs.flake.source`, the store path of that nixpkgs, where it is a
  flake;
- the nix-darwin source revision, in the system version, where that
  source is a flake.

A source that is not a flake, such as a tree that npins fetched,
leaves `nixpkgs.flake.source`, the version suffix, and the revision to
the nix-darwin defaults.

Like a NixOS configuration, a nix-darwin configuration is evaluated per
system, for each system that its parent evaluates its children for.
It runs on the package set selected for it, which is `defaultPkgs` or
else, when no configuration above selects one, the package set named
`default`. caisson passes that package set
to `nixpkgs.pkgs`. caisson defines `nixpkgs.hostPlatform` as the
system of the evaluation result, so a module that sets another
platform is a definition conflict. nix-darwin records no nixpkgs
revision for a package set that it did not build itself. So the
system carries none, as with `darwinSystem` given `pkgs`.

A flake registers the nix-darwin configuration as
`configs/nix-darwin/macbook-1/default.nix` and declares it with
`caisson.children.nix-darwin.macbook-1 = lib.caisson.nix-darwin.mkConfiguration { };`,
which finds the configuration by its name. It is published as
`darwinConfigurations.macbook-1`, the evaluated configuration with
`system` beside `config`, which is what `darwin-rebuild` reads.
`darwin-rebuild` without `--flake '.#<name>'` looks the nix-darwin
configuration up by the local host name, so we recommend
declaring a nix-darwin configuration under that name.

Every configuration evaluated per system has an evaluation result for
each system its parent evaluates its children for. A flake whose
`systems` hold Linux and darwin systems therefore declares its
nix-darwin configurations under a configuration that narrows the
systems its children are evaluated for, such as a structural
configuration with `caisson.forChildren.systems = [ "aarch64-darwin" ];`,
and its NixOS configurations under a configuration narrowed to its
Linux systems.

By default, a nix-darwin configuration activates its nested
home-manager and hjem configurations with the modules in
[`modules.darwin."caisson/default"`](#modulesdarwincaissondefault).
A home-manager configuration nested in a nix-darwin configuration is
published as `<home>@<name>`, where `<home>` is the home-manager
configuration name and `<name>` is the nix-darwin configuration name.
A home-manager configuration nested in a NixOS configuration is
published the same way. The home-manager configuration gets
`osClass = "darwin"`, and it gets the nix-darwin configuration as
`darwinConfig`. Both match what the home-manager module for
nix-darwin gives.

Tests in caisson evaluate a nix-darwin configuration on Linux, and
compare its system with what `darwinSystem` builds from the same
module and package set. They also evaluate a nix-darwin configuration
with a home-manager configuration and a hjem configuration nested in
it. They compare the hjem manifest with the manifest that the hjem
module for nix-darwin makes. CI builds these nix-darwin systems on a
macOS runner. Activation on a running machine is not tested.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  darwin class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  takes the same arguments as `caisson.nixos.mkConfiguration`.
  `configModule` defaults to the configuration registered under its name
  in `configs/nix-darwin`. `ecosystemSrc` selects the nix-darwin flake
  or source tree from the dependencies passed to `mkLib`
  (`dependencies: dependencies.nix-darwin`). When it is absent, it is
  resolved from the composition under the name `nix-darwin`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns the evaluation result,
  or the evaluation results by system when it is evaluated for more
  than one system.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `eval-config.nix` call
  (`modules`). Its `specialArgs` join `lib`.

### `caisson.home-manager` (module class `homeManager`)

A home-manager configuration describes one user's files, packages,
and services. It stands alone or is nested in the NixOS, nix-darwin,
or system-manager configuration that activates it.

- **Source:** `lib-overlays/home-manager/default.nix`
- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `homeManager` class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags?, osConfig?, check? } -> configuration`

  `mkConfiguration` builds a home-manager configuration. It is
  evaluated with the home-manager evaluator, the modules under
  `modules` in its home-manager source. A home-manager configuration is declared
  under `caisson.children.home-manager.<name>` in a module in any
  configuration, or finalized as a caisson top.
  `mkConfigurationWithEcosystemArgs` also takes `ecosystemArgs`, which
  is how to pass the `lib` argument that home-manager takes. Its
  `extraSpecialArgs` join the special arguments that caisson supplies.
  Those are `osConfig`; `osClass` inside a NixOS, nix-darwin, or
  system-manager configuration; and `darwinConfig` inside a nix-darwin
  configuration.

  A home-manager configuration is evaluated per system, once for each
  system that its parent evaluates its children for. Nested in a
  configuration evaluated per system, such as a NixOS, nix-darwin,
  system-manager, or home-manager configuration, it is evaluated for
  the same system as that configuration. Nested in a configuration
  evaluated once that states its `system`, it is evaluated for that
  system. Nested in any other configuration evaluated once, such as a
  structural configuration or the caisson top, it is evaluated for the
  systems in force there. At the caisson top, those are the `systems`
  given to `mkLib`. A configuration above it lists other systems with
  `caisson.forChildren.systems`. The list applies to the
  configurations nested in that configuration, down to the first
  configuration that is evaluated for a system or states its own list.

  `configModule` defaults to the configuration registered as
  `configs/home-manager/<name>`, where `<name>` is the home-manager
  configuration name. `home.username` defaults to its attribute name:
  `alice` for `caisson.children.home-manager.alice`. A module in
  the home-manager configuration may set a different username.

  The home-manager configuration runs on the package set `defaultPkgs`
  selects (see `caisson.integrations.pkgSetOf`). A home-manager
  configuration constructed with no `defaultPkgs` and nested in a
  NixOS configuration runs on the package set that the NixOS
  configuration runs on, unless the NixOS configuration sets
  `caisson.forChildren.defaultPkgs`. `pkgs` in the home-manager
  configuration is that package set. The evaluation leaves out the
  nixpkgs module in home-manager, as the NixOS module from
  home-manager does under `useGlobalPkgs`. So
  `nixpkgs.config` and `nixpkgs.overlays` belong in the package config.
  The modules can also use any package set for that system by package
  config name, from `lib.caisson.nixpkgs.pkgSets`.

  A home-manager configuration nested in a NixOS, nix-darwin, or
  system-manager configuration reads the childless evaluation result
  from the nearest such configuration above it. The integration passes
  `config` from that result to the home-manager configuration as the
  module argument `osConfig`, and that configuration's class as
  `osClass`. That class is `nixos`, `darwin`, or `system-manager`.
  These are the arguments that home-manager's NixOS and nix-darwin
  modules pass to a home-manager configuration they embed. The childless
  evaluation leaves out the child configurations, because the
  home-manager configuration is one of them. A home-manager
  configuration with none of these configurations above it gets
  `osConfig = null`, as a home-manager configuration evaluated by
  home-manager alone does. An `osConfig` passed to `mkConfiguration`
  takes the place of that `config`.

  By default, a home-manager configuration nested in a NixOS
  configuration also imports the home-manager module `nixos-parent`,
  which the NixOS configuration adds, and which sets the home-manager
  options that come from the NixOS configuration. A system-manager
  configuration adds `nixos-parent` as well, and a nix-darwin
  configuration adds `darwin-parent`. The home-manager `default`
  module gives the home-manager configuration `activation-drift`,
  which declares `caisson.drift.warn`. The home-manager standalone
  activation prints a warning when it is activated on a system other
  than the system it was built for. The
  NixOS configuration activates the home-manager configuration with
  the `generic` module `home-manager-activation`. See
  [`modules.nixos."caisson/default"`](#modulesnixoscaissondefault-moduleshomemanagercaissonnixos-parent).

  A home-manager configuration that passes `moduleImports` selects all
  of its modules itself. Such a home-manager configuration gets
  `modules."caisson/nixos-parent"` and
  `modules."caisson/activation-drift"` only if its list names them.
  `extraModuleImports` adds to the default selection and keeps them.

  home-manager's legacy argument `nixosConfig` stays null. Its
  fontconfig module reads `nixosConfig.home-manager.useUserPackages`,
  an option that only home-manager's NixOS module declares, and
  caisson does not use that module.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  home-manager configuration in a caisson top, and returns what a tool
  reads (see `caisson.integrations.topValue`). With a single
  evaluation result, that is the evaluated home-manager configuration
  with its `activationPackage`, which is what the home-manager CLI
  reads. With more than one, it is the evaluated configurations by
  system. A composition with the systems `x86_64-linux` and
  `aarch64-linux` gives an attribute set with the attributes
  `x86_64-linux` and `aarch64-linux`, and the `activationPackage` of
  each configuration is under its system. With no system, it is the
  empty set.
- A caisson top publishes home-manager configurations as
  `homeConfigurations.<name>`. A home-manager configuration declared
  inside a NixOS, nix-darwin, or system-manager configuration is
  published under the name the home-manager configuration is declared
  under, `@`, and the name of the nearest such configuration above it.
  The home-manager CLI looks up `$USER@$(hostname)`, so that is the
  name it finds when the names are the user and the hostname. A
  home-manager configuration with no such configuration above it is
  published under its name.

### `caisson.hjem` (module class `hjem`)

A hjem configuration holds the files and packages for a single user,
written with the options of the hjem user module (`files`,
`xdg.config.files`, `packages`, and `directory`).

- **Source:** `lib-overlays/hjem/default.nix`

hjem evaluates a user only in its NixOS and nix-darwin modules, as an
entry of `hjem.users`. caisson evaluates the user module itself, with
the arguments that those modules pass:

- the hjem library as `hjem-lib`;
- the attribute name the configuration is declared under, as `name`,
  such as `alice` for `caisson.children.hjem.alice`;
- the package set as `pkgs`;
- when a NixOS, nix-darwin, or system-manager configuration is above
  the hjem configuration, its `config` as `osConfig` and its `options`
  as `osOptions`.

A hjem configuration with no such configuration above it gets neither
`osConfig` nor `osOptions`, because hjem evaluates a user nowhere else.

A hjem configuration is evaluated per system, once for each system
that its parent evaluates its children for. It runs on the package set
selected for it: `defaultPkgs`, else what the nearest configuration
above selected, else the package set named `default`. `user` defaults
to its attribute name. `clobberFiles` defaults to false, as in the
hjem NixOS module.

A flake registers the user as `configs/hjem/alice/default.nix` and
declares it with
`caisson.children.hjem.alice = lib.caisson.hjem.mkConfiguration { };`,
which finds the configuration by its name. Its outputs are what the
hjem tools read:

| Output | Value |
| --- | --- |
| `manifest` | the version 3 manifest that lists the files for the user, as the hjem OS modules write it |
| `manifestFile` | that manifest as a JSON file, checked against the hjem schema with `cue vet` when it is built |
| `packages` | `packages` from the user module |
| `cli` | the hjem CLI, built from the hjem source that the configuration is evaluated with |
| `activationPackage` | `activate`, which runs `hjem standalone switch --config` with `manifest` and `packages`, without a drift check |
| `standaloneActivationPackage` | `activationPackage` after the drift check; `activationPackage` itself when there is nothing to check |

A failed assertion in the user module fails `manifest`,
`manifestFile`, and `packages` with its message.

A caisson top publishes the configuration as `hjemConfigurations.alice`,
with `manifest`, `packages`, and `caisson.activationPackage`. The
`activate` script from `caisson.activationPackage` checks for
[drift](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift)
against the configurations above, then runs `activate` from the
`activationPackage` output. That runs `hjem standalone switch --config`
with `manifest` and `packages`. When a configuration above the hjem
configuration has an activation, the `activate` script from
`activationPackage` then activates the profiles nested in the hjem
configuration. Otherwise the hjem module `profile-activation`,
imported by default, adds units to the hjem files, and those units
activate the profiles. Run directly, `hjem standalone switch --flake`
does not check for drift.
`hjem standalone switch --flake .` reads `hjemConfigurations."$USER"`
from the flake in the current directory. So it finds the
configuration for the user who runs it, when the names are the same.
`--flake-attr` names another attribute. A hjem configuration that is
a caisson top has `manifest` and `packages` in its value too, which
is what `hjem standalone switch --config` reads from a file.

**Nested in a NixOS configuration.** By default, a NixOS configuration
activates its nested hjem configurations with
[`caisson/hjem-activation`](#modulesgenericcaissonhjem-activation), and
gives each of them the hjem module
[`caisson/nixos-parent`](#moduleshjemcaissonnixos-parent), which sets
`directory` from the account for the user in the NixOS configuration.
Such a hjem configuration also imports `modules/nixos/systemd.nix`
from hjem, with the NixOS `utils` and options, as a user that the hjem
NixOS module embeds does. So it can declare systemd user units under
`systemd.services` and the other unit types. The hjem NixOS module is
not used.

**Nested in a nix-darwin configuration.** By default, a nix-darwin
configuration applies its nested hjem configurations with the launchd
agent from
[`caisson/hjem-activation`](#modulesdarwincaissonhjem-activation). It
gives each of them the hjem module `caisson/darwin-parent`, which sets
`directory` from the account for the user in the nix-darwin
configuration.
The module with the agent refuses a hjem configuration whose user has
no account there, or whose account sets no home directory.

**Nested in a system-manager configuration.** By default, a
system-manager configuration activates its nested hjem configurations
with the same
`caisson/hjem-activation` module and units as a NixOS configuration.
It gives each of them the hjem module `caisson/nixos-parent`, which
gets the settings of the nearest NixOS or system-manager configuration
above the hjem configuration. See
[`modules.systemManager."caisson/default"`](#modulessystemmanagercaissondefault).

Tests in caisson compare the manifest of a hjem configuration nested
in a NixOS configuration with the manifest that the hjem NixOS module
makes from the same user module. They also build its
manifest file and the units that activate it. Activation on a running
machine is not tested.

- `mkModule : freeformModule -> module` is `mkModule` bound to the hjem
  class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a hjem configuration. `configModule` defaults to the
  configuration registered under its name in `configs/hjem`.
  `ecosystemSrc` selects the hjem flake or source tree from the
  dependencies passed to `mkLib` (`dependencies: dependencies.hjem`).
  When it is absent, it is resolved from the composition under the
  name `hjem`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns its value, or the values
  by system when it is evaluated for more than one system.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call (`modules`). Its
  `specialArgs` join the special arguments that caisson supplies.
  Those are `lib`, `pkgs`, and `hjem-lib`, the user `name` when there
  is one, `osConfig` and `osOptions` inside a system configuration,
  and `utils` inside a NixOS configuration.
- `manifestOf : hjemLib -> config -> manifest` returns the manifest of
  an evaluated user, from the hjem library and the evaluated `config`.

### `caisson.home-manager-minimal` (module class `homeManager`, owned by `caisson.home-manager`)

A home-manager-minimal configuration is a home-manager configuration
evaluated with home-manager's minimal module list, so it imports the
modules it uses beyond that list.

- **Source:** `lib-overlays/home-manager-minimal/default.nix`

It is a second integration over the `homeManager` class. It uses the
minimal evaluation that home-manager selects with its `minimal` flag.
That module list leaves out what a standalone activation needs. A
configuration imports the modules it uses beyond that list from
`modulesPath`, a special argument that the configuration receives.

In the home-manager revision that the tests in caisson pin, the
minimal module list holds `programs/autojump.nix`, which defines
`programs.fish`, and leaves out `programs/fish.nix`, which declares
that option. A
configuration evaluated with that list fails until it imports
`programs/fish.nix`. That module reads `programs.man`, which
`programs/man` declares. The configuration therefore imports
`programs/fish.nix` and `programs/man`:

```nix
{ modulesPath, ... }:
{
  imports = [
    "${modulesPath}/programs/fish.nix"
    "${modulesPath}/programs/man"
  ];
}
```

The minimal module list leaves out `programs/home-manager.nix`, which
declares home-manager's command-line program. In a configuration
that imports it, caisson sets `programs.home-manager.path` to the
home-manager source the configuration is evaluated with, as it does
for every `caisson.home-manager` configuration.

It holds constructors alone. The class, its `mkModule`
(`caisson.home-manager.mkModule`), its framework module, and its
default selection belong to the home-manager integration. The
configuration it builds comes from
`caisson.home-manager.configuration`, so composing it needs the
home-manager integration composed beside it.

- `mkConfiguration` takes the arguments of
  `caisson.home-manager.mkConfiguration` and returns the same result.
  The configuration is a home-manager configuration: it is declared
  under `caisson.children.home-manager` and published under
  `homeConfigurations`.
- `mkTopConfiguration` takes the same arguments. With a single
  evaluation result, it returns the evaluated home-manager
  configuration. With more than one, it returns the evaluated
  configurations by system. With no system, it returns the empty set.
- `mkConfigurations` builds a configuration for each configuration
  registered for the integration as
  `configs/home-manager-minimal/<name>`. It builds each as
  `mkConfiguration` builds it without `configModule`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`.

### `caisson.nixpkgs` (module class `nixpkgsConfig`)

The nixpkgs integration builds package sets from package configs,
which set nixpkgs options such as `allowUnfree`. See
[Package configs](../guides/package-configs.md).

- **Source:** `lib-overlays/nixpkgs/default.nix`

A package config is a module evaluation of the class that nixpkgs
evaluates `pkgs/top-level/config.nix` in. The nixpkgs options, such
as `allowUnfree`, are at the configuration root, as nixpkgs declares
them. The options that caisson adds are under `caisson.nixpkgs`. By
default, a package config module is at
`configs/nixpkgs/<name>/default.nix`.
Further class modules are registered under
`modules/nixpkgsConfig/<name>`.

#### `mkConfiguration`

`lib.caisson.nixpkgs.mkConfiguration` declares one package config, in
the `pkgSets` passed to `mkLib`.

```
lib.caisson.nixpkgs.mkConfiguration :
    # the config's module
  { configModule  ? null : module
    # selection from lib.caisson.modules.nixpkgsConfig
  , moduleImports ? null : lib -> listOf module
    # added to the selection
  , extraModuleImports ? null : lib -> listOf module
    # removed from the default selection
  , excludedDefaultModuleImports ? null : lib -> listOf module
    # the nixpkgs source tree for this config
  , ecosystemSrc  ? null : dependencies -> path
  } -> configuration
```

`configModule` defaults to the configuration registered under the
same attribute name as the package config, such as
`lib.caisson.configs.nixpkgs.stable` for `pkgSets.stable`. The
package config `default` with neither evaluates with no module from
the flake. Another package config with neither is refused, and passes
`configModule = { }` to evaluate with no module from the flake.
`moduleImports` selects from the `nixpkgsConfig` module registry, and
defaults to each entry named `default`. `excludedDefaultModuleImports`
removes registered modules from that default, matched by registry
key, and refuses a module with no registry key.

`ecosystemSrc` is a function that takes `dependencies` and returns the
nixpkgs source tree for this package config. It replaces the `nixpkgs`
key for this evaluation and nothing else. A value given in place of the
function is refused. A package config on another nixpkgs revision
writes `ecosystemSrc = dependencies: dependencies.nixpkgs-stable;`.
When `ecosystemSrc` is absent, the source tree resolves from what the
composition declares (see
[Ecosystem sources](../concepts/ecosystem-sources.md)).

It returns a configuration that `mkLib` calls as a function
`{ name, parent }: manifest`. The manifest has these attributes:

- `type = "nixpkgs"`;
- `name`, the package config name;
- `systems`;
- `value`, the evaluation result;
- `config`, the config passed to nixpkgs;
- a package set for each system under `children.nixpkgs.<system>`,
  whose `value` is the package set.

A package config takes the names that the nixpkgs `config` takes. The
nixpkgs `config.nix` declares options such as `allowUnfree`, and it
keeps any other name as a free-form value. The options under `caisson`
are not free-form. A definition under `caisson` that no option
declares is refused. The module system reports it with its error for
an option that does not exist. The error names the undeclared option.
It suggests a declared option when one has a close name. These options
under `caisson.nixpkgs` declare the package sets:

- `caisson.nixpkgs.systems` is the systems to build a package set for.
  It defaults to the `systems` given to `mkLib`. A package config
  that ends up with no systems is an error, which says to declare them.
- `caisson.nixpkgs.overlays` is the entries of the package overlay
  registry that the package sets apply. Each entry comes after the
  entries it imports, and each key appears once. It defaults to each
  entry named `default` or `<project>/default`, and a definition
  replaces that default.
- `caisson.nixpkgs.extraOverlays` is entries applied in addition to
  `overlays`, whichever selection that is. A package config that adds
  an entry with it keeps the default:
  `caisson.nixpkgs.extraOverlays = [ lib.caisson.pkgOverlays.<name> ];`.

`pkgs/top-level/default.nix` in the nixpkgs source builds each package
set. A package set is checked, refused, or warned about as
`import nixpkgs` at the same revision checks, refuses, or warns about
it. caisson passes `pkgs/top-level/default.nix` the stdenv stages,
and each stage builds `stage.nix` on the library for the package set.
That library is the composed library with `pkgsManifest` filled in
and with the package-set libraries of the package set's source merged
over it.
[Ecosystem sources](../concepts/ecosystem-sources.md#the-nixpkgs-keys)
describes that merge. `pkgs.lib` is that library, and
`pkgs.lib.caisson.pkgsManifest` is the manifest for the package
set. The derivations are those that
`import nixpkgs { system; config; overlays; }` produces.
`mkConfigurationWithEcosystemArgs` also takes `ecosystemArgs`, merged
into each instantiation (`crossSystem`, `crossOverlays`,
`stdenvStages`).

#### `mkConfigurations`

`lib.caisson.nixpkgs.mkConfigurations` declares a package config for
each configuration registered in `configs/nixpkgs`, by its name.

```
lib.caisson.nixpkgs.mkConfigurations :
  { moduleImports ? null; extraModuleImports ? null;
    excludedDefaultModuleImports ? null; ecosystemSrc ? null; }
  -> attrsOf configuration
```

It builds each as `mkConfiguration` builds it without `configModule`.
It takes every argument of `mkConfiguration` except `configModule`.
The arguments apply to every package config it declares.
`pkgSets = lib: lib.caisson.nixpkgs.mkConfigurations { };` is the
usual declaration. The `pkgSets` that [`conventions`](#conventions)
gives calls it, and declares the package config `default` where
`mkConfigurations` declares none. A flake that wants only some package configs, or a package
config that differs, declares them with `mkConfiguration`.
`mkIntegration` generates this function for each integration whose
`mkConfiguration` finds its module by name.

#### `mkTopPkgSet`

`mkTopPkgSet` makes a repository that is a package set readable the
way a nixpkgs checkout is, such as with `nix-build -A`.

```
lib.caisson.nixpkgs.mkTopPkgSet : manifest -> pkgs
```

It turns a package config into what the tools that read a nixpkgs
checkout take. The repository's `default.nix` ends with
`lib.caisson.nixpkgs.mkTopPkgSet lib.caisson.nixpkgs.pkgSets.default`.

The result is the package set for the current system, with a
`__functor`. The functor takes `system`, `localSystem`, `crossSystem`,
`config`, and `overlays`, the `import nixpkgs` arguments that a
package set is built from. It returns the package set for the
platforms asked for.

The commands that evaluate a file, such as `nix-build`,
`nix-instantiate`, `nix repl -f`, and `nix eval -f`, call a functor
the way they call a lambda. They pass it the arguments given with
`--arg` and `--argstr`. Nix has done this since 1.11, and Lix does
the same. So `nix-build -A hello` builds `hello` from the package set
that the functor returns for the current system. `nix-build -A hello
--argstr system aarch64-linux` builds it from the package set for
`aarch64-linux`. An expression that imports the file and does not call
it, such as `(import ./.).hello`, reads the package set for the
current system. `import ./. { system = "aarch64-linux"; }` calls the
functor.

- `system` defaults to `builtins.currentSystem`. Pure evaluation has
  no current system. The result is then the functor alone, and a call
  without `system` is refused. A command passes `--argstr system`, and
  an expression passes `system`. A system that the package config
  builds no package set for is refused, with the systems it does
  build. The result is the functor alone as well when the package
  config builds no package set for the current system. A call for a
  system that it does build gives that package set. The refusals name
  `lib.caisson.nixpkgs.mkTopPkgSet`.
- `localSystem` takes the place of `system`, as a system string or an
  attribute set that `lib.systems.elaborate` takes. A call that passes
  both is refused, as `import nixpkgs` refuses it. Its `system` picks
  the package set. A `localSystem` that elaborates to another platform
  than that `system`, such as one that sets `gcc.arch`, gives the
  package set built from it with the arguments from the package
  config.
- `crossSystem` gives the package set that cross-compiles for it. That
  package set is built with the arguments from the package config, as
  the package sets in `pkgsCross` are built. A `crossSystem` that
  elaborates to the local platform gives the package set for the local
  platform. The derivations are those that
  `import nixpkgs { system; crossSystem; config; overlays; }` produces.
- `overlays` are applied over what the package config selects, through
  `appendOverlays` in the package set.
- `config` must be empty. The nixpkgs config is the package config,
  declared in `configs/nixpkgs/<name>`.

The package set carries its manifest in
`pkgs.lib.caisson.pkgsManifest`, whose parent is the package
config, so nothing else is added to it.

#### `traced`, `traceChainOf`

`traced` and `traceChainOf` show how each package in a package set
was made, through each `callPackage` and override.

```
<package config manifest>.traced.children.nixpkgs.<system>.value : pkgs
lib.caisson.nixpkgs.traceChainOf : drv -> nullOr (listOf step)
step = { step : "callPackage" | "override" | "overrideAttrs"
              | "overrideDerivation";
         drvPath : str; from : nullOr str;
         touched : nullOr (listOf str); position : nullOr { file; line; };
         # on the callPackage step:
         file : nullOr str; resolved : listOf str;
         set : { config : str; system : str; }; }
```

nixpkgs keeps no link from the result of an override to what it
overrode, so the trace is recorded while a package set is built. A
package config records `traced` in its manifest. It holds the same
package sets, built on the same lib, with `callPackageWith` replaced
by a version that records each call. Only an inspection reads
`traced`, so an ordinary evaluation builds no traced package set.

In a traced package set, each derivation that a `callPackage` returns
carries `caissonTrace`. So does each derivation that its `override`,
`overrideAttrs`, and `overrideDerivation` return. Each record names
the step, the derivation it was applied to, the names the step was
given, and the position of the argument set that the caller wrote. The
first `callPackage` also names the file that holds the package
function, the arguments it took from the scope, and the package set. The
trace is attributes beside the derivation, so a traced package has the
`drvPath` of the same package untraced.

`traceChainOf` reads a trace as plain data, from the last step back to
the `callPackage`, with each derivation given by its `drvPath`. It
gives null for a value that carries no trace. Take a `hello` made by
`(hello.override { }).overrideAttrs (_: { pname = "hello-traced"; })`
in the traced package set for the `default` package config. Its steps
are `overrideAttrs`, `override`, and `callPackage`. The `callPackage`
step names `pkgs/by-name/he/hello/package.nix` and
`{ config = "default"; system = "x86_64-linux"; }`.

#### `pkgSets`

A module uses any of the project's package sets by name through
`pkgSets`.

```
lib.caisson.nixpkgs.pkgSets : attrsOf manifest # the package configs, by name
```

`pkgSets` is read from the manifest. It holds the package configs
`mkLib` recorded, by name.

#### Overlay constructors and types

These functions build the nixpkgs overlays that a project registers
as package overlays.

- `mkScope : pkgs -> (callPackage -> attrs) -> scope` calls
  `makeScope`, and passes the scope function its `callPackage`.
- `mkPackagesOverlay : pkgsFn -> name -> overlayFn` turns a scope
  function, or the path of a file that holds one, into an overlay. The
  function takes `callPackage`, or named arguments from
  `{ callPackage, lib }`, and gets the ones it names. The
  overlay merges the scope under the attribute `name`. The function
  reads the sources that the composition pins as
  `lib.caisson.dependencies.<name>`.
- `mkPolyfillOverlay : overlayFn -> name -> overlayFn` wraps an
  overlay, or the path of a file that holds one, for registration
  beside package overlays. The overlay can take the named argument
  `{ lib }`, and reads the pinned sources as
  `lib.caisson.dependencies.<name>`. The name is ignored.
- `types.nixpkgsOverlay` and `types.nixpkgs` are option types.
  `types` also holds `module` and `configuration`.

### `caisson.caisson-colmena` (module class `caisson-colmena`)

`caisson-colmena` is the native colmena integration, and the
integration we recommend for writing new configurations. Its nodes are
NixOS configurations declared like any other. So they share modules
through the registry and through structural groups, and they take
their package sets from caisson's package configs. The integration
named `colmena`, below, exists for porting a hive written for colmena
as it is.
[Native and upstream-compatible integrations](integrations.md#native-and-upstream-compatible-integrations)
describes the difference.

- **Source:** `lib-overlays/caisson-colmena/default.nix`

A colmena configuration is a module in the `caisson-colmena` class.
caisson defines that class itself, because the hive format that
colmena reads is not a module class. The class has the `caisson-` prefix
because the name `colmena` belongs to the colmena project. The
integration is not compatible with the hive format that colmena
evaluates (`makeHive`, `defaults`, `meta.nixpkgs`). Here, the word hive
names only the output that the colmena CLI reads.

A colmena configuration declares `meta` (`name`, `description`,
`machinesFile`, `allowApplyAll`), and the nodes colmena deploys, as
NixOS configurations under `caisson.children.nixos.<name>`, the
way any configuration declares them:

```nix
caisson.children.caisson-colmena = {
  colmenaHive = lib.caisson.caisson-colmena.mkConfiguration {
    configModule = { lib, ... }: {
      meta.allowApplyAll = false;
      caisson.children.nixos.nas-1 = lib.caisson.nixos.mkConfiguration {
        configModule = { deployment.targetHost = "nas-1.lan"; /* ... */ };
      };
    };
  };
};
```

The nodes are the NixOS configurations that the colmena configuration
exports, each under the name it is published under. The default
module in the class adds the NixOS module `colmena-deployment` from
caisson to the default selection of the NixOS configurations nested in
the colmena configuration. That module declares the colmena
`deployment` options. It imports the colmena modules for assertions
and keys, from the colmena configuration's colmena source, which
builds the hive. The colmena configuration publishes that source as
the `ecosystemSrc` output. A NixOS configuration nested in no
caisson-colmena configuration takes the colmena source that the
composition declares or pins under the name `colmena`. A NixOS
configuration that passes `moduleImports` lists the module itself, as
`caisson/colmena-deployment` in a flake that lists caisson in
`projects`.

The module `colmena-deployment` defaults `deployment.targetHost` to
`networking.fqdnOrHostName` in the node. The node `nas-1` has the
target host `nas-1`. The node `db.example.org` has the host name `db`
and the domain `example.org`, so its target host is `db.example.org`.
A node published under a name that names its parent as well, such as
`a/web`, has its host name `web` as its target host. A node that sets
`deployment.targetHost` to `null` is deployed only locally, as in
colmena.

The integration reads `deployment` back from each node and builds the
hive: `__schema`, `nodes`, `toplevel`, `deploymentConfig`,
`evalSelected`, and the other attributes that the colmena CLI reads.
The hive refuses these nodes:

- a node that declares no `deployment` options;
- a node whose name the colmena `--on` filter cannot select:
  a name that contains a comma, starts with `@`, or is empty;
- a NixOS configuration evaluated per system for more than one system,
  because a node is a single evaluation result. An example is a NixOS
  configuration nested in a colmena configuration that sets
  `caisson.forChildren.systems` to two systems. The message names the
  configuration and its systems.

The names that colmena reserves in a hive (`meta`, `defaults`, and
`network`) are ordinary names here. The schema version is
asserted against `makeHive` in the colmena source, so a colmena
revision that changes it fails during evaluation.

A colmena configuration is published as its hive in
`configurations.caisson-colmena.<name>`. A caisson top derives
`colmenaHive` from that entry. `colmenaHive` holds a single value, so
a caisson top publishes one colmena configuration in it, under any
name, and refuses a second one. The configuration's nodes are also
published as
`nixosConfigurations.<name>`, from the same evaluation result, so
`nixos-rebuild` and `colmena apply` build the same system.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `caisson-colmena` class.
- `mkConfiguration : { configModule?, system?, defaultPkgs?, ecosystemSrc?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? }`
  builds a colmena configuration, called with `{ name, parent }`.
  The configuration that declares it under
  `caisson.children.caisson-colmena.<name>` finalizes it.
  `system` is the system that the colmena configuration is evaluated
  for, such as `"x86_64-linux"`, from the systems in force where it is
  declared. Its nested NixOS configurations are evaluated for it, and
  `colmena eval` receives the package set for it.
  `configModule` defaults to the configuration registered under its
  name in `configs/caisson-colmena`. `ecosystemSrc` selects the colmena
  flake from the dependencies passed to `mkLib`
  (`dependencies: dependencies.colmena`). When it is absent, it is
  resolved from the composition. The NixOS configurations nested in the
  colmena configuration take their `deployment` options from that
  colmena source. `colmena eval` hands its expression
  (`introspect`) a package set. The `defaultPkgs` selection that
  applies to the colmena configuration picks it for the system that
  the colmena configuration is evaluated for. A colmena configuration
  constructed without `system`, and declared outside every
  configuration that confers a system, takes `builtins.currentSystem`,
  the system that the evaluating machine reports, for `colmena eval`. A
  pure evaluation lacks `builtins.currentSystem`. There, reading `pkgs`
  fails with a message that names `system` and `colmena eval --impure`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call (`class`,
  `modules`). Its `specialArgs` join `lib`.
- `metaOptions` is the `meta` options. `hiveOf` builds the hive from an
  evaluated colmena configuration. `exportsTo` says how a colmena
  configuration is published. `ecosystemSrcOf` resolves the colmena
  source. `introspectPkgsOf manifest` is the package set that
  `colmena eval` hands the expression it evaluates as `pkgs`: the set
  that the package set selection for the colmena configuration picks,
  for the configuration's `system`. A colmena configuration constructed
  without `system` takes `builtins.currentSystem`, which
  `colmena eval --impure` provides. In a pure evaluation, such a
  configuration is refused with a message that says to construct it
  with `system` or to run `colmena eval --impure`. The `colmena` integration, which is compatible with colmena
  itself, builds on them.

### `caisson.colmena` (module class `colmena`)

`colmena` is the colmena integration that is compatible with colmena
itself. A hive written for colmena can move to caisson with it as it
is.

- **Source:** `lib-overlays/colmena/default.nix`

Modules written for colmena can be used with caisson through it, so
a project with many of them can port without rewriting them. For a new
configuration, we recommend `caisson-colmena`, which works like the
other caisson integrations. To do that, it gives up compatibility with
Nix code written for colmena: a hive file or a module written for
colmena does not work with it. It keeps compatibility with the colmena
CLI, which deploys from `colmenaHive` with each integration.

It takes a hive in the format that colmena reads: `meta` (or
`network`, its older name), `defaults`, and a module or list of
modules for each node. Each node
becomes a caisson NixOS configuration nested in the colmena
configuration, and is published as `nixosConfigurations.<node>`:

```nix
caisson.children.colmena = {
  colmenaHive = lib.caisson.colmena.mkConfiguration {
    hive = {
      meta.allowApplyAll = false;
      defaults = { name, ... }: { networking.hostName = name; };
      nas-1 = ./hosts/nas-1.nix;
    };
  };
};
```

A node is built as colmena builds it. Its modules are the colmena
deployment, assertion, and key modules, the `defaults` in the hive,
and the modules that the hive gives for the node. Its special arguments
are `name`, `nodes`, `meta.specialArgs`, and
`meta.nodeSpecialArgs.<node>`. With `name` given,
`deployment.targetHost` defaults to the node name, as in colmena.
`nodes` holds each node by name, including the node that reads it. Each
node in `nodes` is a NixOS configuration nested in the colmena
configuration, as caisson evaluates it. The colmena configuration
builds `nodes` in its full evaluation, from the NixOS configurations
that its manifest holds as children. It hands `nodes` to each node as
a special argument. Nodes that read each other in a loop are a Nix
infinite recursion, as they are in colmena.

A node runs on `meta.nodeNixpkgs.<node>`, else `meta.nixpkgs`, else
the package set that caisson selects for it. Those values are package
sets that are already built, such as the package sets that caisson
builds. A path to nixpkgs, a nixpkgs function, or an uninitialized
flake input is refused. The package set is passed to NixOS whole, so its
overlays and its config are those it was built with. As a caisson NixOS
configuration, a node also gets the framework modules and the default
selection of `caisson.nixos`.

For a hive to which caisson adds nothing, each node builds the same
system that colmena builds from the same hive. The colmena
configuration builds its hive from the NixOS configurations it passes
up, as caisson-colmena does, and is published as `colmenaHive`.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `colmena` class.
- `mkConfiguration : { hive, system?, defaultPkgs?, ecosystemSrc?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? }`
  builds a colmena configuration, called with `{ name, parent }`.
  The configuration that declares it under
  `caisson.children.colmena.<name>` finalizes it. `hive` is an
  attribute set, or a function that returns one, as colmena accepts.
  `system` is the system that the colmena configuration is evaluated
  for, as in `caisson-colmena`. Its nodes are evaluated for it. Where
  the hive names no `meta.nixpkgs`, the expression that `colmena eval`
  evaluates receives the package set for it. Messages from the hive
  name `lib.caisson.colmena`. `defaultPkgs` selects the package set for
  a node for which the hive names none. The expression that
  `colmena eval` evaluates receives `meta.nixpkgs` as `pkgs` when the
  hive names it. Otherwise it receives the package set that
  caisson-colmena hands it.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call for the colmena
  configuration.

### `caisson.caisson-nixops4-composite` (module class `caisson-nixops4-composite`)

`caisson-nixops4-composite` and `caisson-nixops4-resource` are the
native NixOps4 integrations. We recommend them for writing new
NixOps4 roots. The integration named `nixops4`, below, exists for
porting root modules written for NixOps4 as they are.

- **Source:** `lib-overlays/caisson-nixops4-composite/default.nix`

NixOps4 deploys from a root component. A component is a resource or a
composite. A resource represents a real-world entity that a provider
creates, updates, and destroys. It has `inputs`, which the provider
receives, and `outputs`, which the provider reports back after an
apply. A composite holds further components as its members. NixOps4
evaluates the root when it deploys, and again each time it learns
outputs from a resource. A component can therefore read the outputs
of another, and a composite can compute its members from them.

A composite and a resource are deferred configurations (see
[Deferred configurations](#deferred-configurations)). Their args are
`outputValues` and `resourceProviderSystem`. `resourceProviderSystem`
is the system NixOps4 runs providers on. For a composite,
`outputValues` holds the outputs from its members, by member name.
For a resource, `outputValues` holds its outputs. No component is
evaluated at flake time, so a NixOS configuration deployed through
NixOps4 is not published as `nixosConfigurations`.

The root is a composite that no composite holds, here declared under
the name `nixops4`. Its members are the composites and resources
nested in the root. A resource may hold the caisson configurations it
deploys, such as a NixOS configuration. A caisson top declares the
root with

```nix
{{#include ../../examples/nixops4/configs/flake-parts/homelab/default.nix:root}}
```

and the flake registers its module as
`configs/caisson-nixops4-composite/nixops4/default.nix`:

```nix
{{#include ../../examples/nixops4/configs/caisson-nixops4-composite/nixops4/default.nix}}
```

The resource `nas-1` takes its module from
`configs/caisson-nixops4-resource/nas-1/default.nix`:

```nix
{{#include ../../examples/nixops4/configs/caisson-nixops4-resource/nas-1/default.nix}}
```

The NixOS configuration nested in the resource takes its module from
`configs/nixos/nas-1/default.nix`:

```nix
{{#include ../../examples/nixops4/configs/nixos/nas-1/default.nix}}
```

These files are the flake
[`examples/nixops4`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/nixops4).

The root is published in `configurations.caisson-nixops4-composite`.
A caisson top derives the flake output `nixops4` from that entry, and
the NixOps4 command reads `nixops4`. The output holds a single value,
so a caisson top publishes one root in it, under any name, and refuses
a second one. A composite nested in another composite is a member and
is not published. The output holds `_type = "nixops4Component"`,
`rootFunction`, and `getProviders`, as NixOps4's `mkRoot` returns them.
Only NixOps4 calls `rootFunction`. It takes the `outputValues` and the
`resourceProviderSystem` NixOps4 passes, finalizes the root with them,
and returns what the root exports. `getProviders { system }` finalizes
the root with the system alone. It builds the providers the root
declares, as NixOps4's `getProviders` does. Reading an output there
fails, as it does in NixOps4. Providers declared by the root's members
are not built there, and NixOps4 builds none of them there either.

A composite finalizes each member once, with that member's part of its
args. A member `x` receives `outputValues.x` from the composite as its
`outputValues`, and the `resourceProviderSystem` that the composite
was given. When a composite is finalized, its manifest holds a
manifest for each member under `children`, by integration and then
name. A tool that walks the manifest tree ahead of time, such as
topside, therefore finalizes only the root entry. What NixOps4 reads
of a composite is its export, which holds the export from each member
by name.

A composite declares providers with the NixOps4 `providers` option.
Its module reads its members through the `members` module argument.
`members.<name>.outputs` holds the outputs from that member, taken
from the args that the composite was given.
`members.<name>.absoluteMemberPath` holds the member path, which
NixOps4's `state` option takes. These come from the args and the names
the members are declared under. The config in a member is not
reachable through `members`. A member gets the childless evaluation
result from its composite, as every configuration gets the childless
evaluation result from its parent. Data the members share is therefore
declared on the composite. A composite connects one member to another
by setting an option of a member from `members` in the module it gives
that member.

The modules in a composite receive the deploying system as the special
argument `resourceProviderSystem`. A composite has no `type` and no
resource options. A composite that sets them is refused where it sets
them, as an undeclared option. A name declared both as a composite and
as a resource is refused, since NixOps4 holds a single member under a name.

For a composite, `argsNeeded` names `resourceProviderSystem`, which is
cacheable. By member name, it names the outputs each member names in
turn. An output is cacheable when its resource lists it in
`cacheableOutputs`. The name and kind that a member has must not
depend on args. A composite whose members, or their kinds, read
`members` or outputs fails with an error that names the composite. In
a resource, `outputsSkeleton` must not read outputs from the same
resource, and a resource that does fails with an error that names it. It
may read the outputs of another member.

The root gives `discoverArgs`, which reads the outputs NixOps4
recorded. It reads the `state` option of each resource under the
root. That option names the state resource that the resource is
tracked in. When no resource sets `state`, `discoverArgs { system }`
returns null. Otherwise it returns a program built for `system`, the
system of the tool that asks. The program runs `nixops4 state dump`
for each state resource, in the working directory, which NixOps4
finds the flake from. It passes the arguments it was given on to
NixOps4, such as `--override-input`. It prints the outputs NixOps4
recorded as `outputValues`, with the system as
`resourceProviderSystem`. Only tracked resources have recorded
outputs. NixOps4 refuses to dump a state resource that does not exist
yet, so the program fails until an apply creates every state
resource. A composite nested in the root gives no discovery program.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `caisson-nixops4-composite` class.
- `mkConfiguration : { configModule?, defaultPkgs?, ecosystemSrc?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? }`
  builds a deferred configuration. Declared where no composite holds
  it, it is the root, finalized when NixOps4
  calls `rootFunction`. Declared under
  `caisson.children.caisson-nixops4-composite.<name>` in a
  composite, it is a member, which that composite finalizes.
  `configModule` defaults to the configuration registered under its
  name in `configs/caisson-nixops4-composite`. `defaultPkgs` selects
  the package set that the composite and its members run on.
  `ecosystemSrc` selects the NixOps4 flake from the dependencies
  passed to `mkLib` (`dependencies: dependencies.nixops4`). When it is
  absent, it is resolved from the composition under the name
  `nixops4`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged last over the `evalModules` call for the
  composite.
- `mkCompositeConfiguration` is the builder that the `nixops4`
  integration builds its composites with. It takes another class,
  other base modules, and another `members` argument.

### `caisson.caisson-nixops4-resource` (module class `caisson-nixops4-resource`)

A caisson-nixops4-resource configuration is a NixOps4 resource, such
as a machine that NixOps4 deploys a NixOS configuration to.

- **Source:** `lib-overlays/caisson-nixops4-resource/default.nix`

It is a member of the composite that declares it under
`caisson.children.caisson-nixops4-resource`, and a deferred
configuration like the composite. The composite finalizes it with its
part of the args that the composite was given. A resource is evaluated
with the NixOps4 resource options (`inputs`, `outputs`, `state`, and
the others), its `type` option, and its `providers` option. `type` is
a resource type from a provider, such as `providers.local.exec`.

A resource reads its outputs as `config.outputs`, which holds the
`outputValues` its composite gives it. An output NixOps4 has not
passed fails when it is read, and the error names the output.
`absoluteMemberPath` holds the member path to the resource, built from
the attribute names that the components are declared under, such as
`nas-1` for
`caisson.children.caisson-nixops4-resource.nas-1`. A resource
receives no `members` module argument. What a resource reads of the
other members of its composite, the composite sets in the module it
gives the resource. A resource holds no NixOps4 members. A resource
that sets `members` is refused where it sets it.

`cacheableOutputs` lists the resource outputs that a tool which
evaluates the components ahead of time may keep in a cache only its
user can read. NixOps4 marks no output as secret, so an output is not
cacheable unless it is listed. For a resource, `argsNeeded` names
`resourceProviderSystem` and an arg for each output in its
`outputsSkeleton`.

A resource may declare caisson configurations as children. NixOps4
does not see them. A module in the class turns them into inputs for
the resource. The NixOS adapter is registered as `nixos` in the class,
and the default module in the class selects it. It deploys the
NixOS configuration that belongs to a resource as the NixOS resource
in nixops4-nixos does. That NixOS configuration is nested in the
resource, directly or through a structural group or a disk layout
that the resource declares. A NixOS configuration nested in that NixOS
configuration does not belong to the resource. The adapter reads it
from the configurations the resource exports, so the
`caisson.exported.<integration>` selectors in the resource decide
which it sees. It makes the resource an `exec` resource of the
NixOps4 `local` provider, unless the resource sets `type` itself. The
provider comes from the resource's NixOps4 source. That source
is the source its `ecosystemSrc` selects, or else the source that the
composition declares or pins under the name `nixops4`. The
adapter gives that resource inputs that copy the toplevel with
`nix copy` to the computer that the configuration describes, and run
its `bin/apply switch` over SSH.

The SSH settings take the names that nixops4-nixos gives them:

- `ssh.host` is the host, and defaults to the resource name.
- `ssh.user` is the user, and defaults to `root`.
- `ssh.hostPublicKey` is the only key that the SSH client accepts for
  the host.
- The other settings are `ssh.opts`, `copy.substituteOnDestination`,
  and `sudo.enable`.

`nixos.configuration` is the NixOS configuration as caisson evaluated
it. The shell that runs the script is `bash` from the package set that
caisson selects for the resource, for the deploying system. A resource
deploys a single evaluation result of a single NixOS configuration.
The adapter refuses more, and names the path of each.

The default module in the class also adds the NixOS module
`nixops4-apply` from caisson to the default selection of the nearest
NixOS configurations nested in a resource. That module imports the
`apply` NixOS module from nixops4-nixos, which adds `bin/apply` to the
toplevel. It comes from the source that the composition declares or
pins under the name `nixops4-nixos`. A NixOS configuration that
passes `moduleImports` lists the module itself, as
`caisson/nixops4-apply` in a flake that lists caisson in `projects`.
A NixOS configuration nested in a resource, and the home-manager
configurations nested in that NixOS configuration, keep their markers
and drift checks as anywhere else. Composites and resources have none.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `caisson-nixops4-resource` class.
- `mkConfiguration : { configModule?, defaultPkgs?, ecosystemSrc?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? }`
  builds a deferred configuration. The composite that declares it
  under `caisson.children.caisson-nixops4-resource.<name>`
  finalizes it. `configModule` defaults to the configuration
  registered under its name in `configs/caisson-nixops4-resource`.
  `defaultPkgs` selects the package set that the configurations nested
  in the resource run on.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged last over the `evalModules` call for the
  resource.
- `mkResourceConfiguration` is the builder that the `nixops4`
  integration builds its resources with.
- `componentModule : src -> str -> path` is the NixOps4 component
  module named `name` in the NixOps4 source `src`, the file
  `nix/component/<name>.nix`. A resource evaluates the components
  `resource`, `provider-values`, and `provider-declarations`.
- `resourceOptions` is the module that declares the options of the
  class beside the options that NixOps4 declares. It declares
  `cacheableOutputs`, the names of the resource's outputs that a tool
  which evaluates the components ahead of time may keep in a cache
  that only its user can read. NixOps4 marks no output as secret, so
  an output is not cacheable unless the list names it. It defaults to
  `[ ]`.
- `ecosystemSrcOf`, `pkgsFor`, `nixosConfigurationOf`,
  `absoluteMemberPathOf`, `discoverArgsOf`, `systemArg`, and other
  helpers are what the composite integration, the `nixops4`
  integration, and the NixOS adapters build on.

### `caisson.nixops4` (module class `nixops4Component`)

`nixops4` is the NixOps4 integration that is compatible with NixOps4
itself.

- **Source:** `lib-overlays/nixops4/default.nix`

Its configuration module is a root module, as NixOps4 users
write root modules for `mkRoot`, in the `nixops4Component` class.
caisson evaluates each component. A nixops4 configuration is the
root. It is a composite and a deferred configuration, as a native
composite is. It is published in `configurations.nixops4`. A caisson
top derives the `nixops4` output from it, as it does from the native
root:

```nix
caisson.children.nixops4 = {
  nixops4 = lib.caisson.nixops4.mkConfiguration { };
};
```

Here the flake registers the root module as
`configs/nixops4/nixops4/default.nix`, which the configuration takes
because it is declared under that name. A root written as a list
of root modules passes `configModule.imports = [ … ];`.

Each component is evaluated with the NixOps4 class name, so a module
that sets `_class = "nixops4Component"` loads. Each component has the
NixOps4 resource, `type`, and `providers` options. It does not have
the NixOps4 `members` option. In its place, a composite
declares a `members` option of type `lazyAttrsOf deferredModule`. The
composite decides what each member becomes with the test that NixOps4
applies. A member whose
`resourceType` is defined, which setting `type` does, becomes a
caisson-nixops4-resource configuration nested in the composite. Any
other member becomes a caisson-nixops4-composite configuration. Each
is evaluated with the class `nixops4Component`. A member that sets
`type` and also declares members is refused, where NixOps4 drops the
members. NixOps4 requires the root to be a composite, so a root module
that sets `type` is refused where the members of the root are read.

In a composite, the `members` module argument and `config.members`
hold the member configs, as NixOps4 gives them. Upstream code that
reads `members.db.outputs.address` or `config.members.db.outputs.address`
works, and so does `state = members.state`. A composite reads the
member configs through its full evaluation, so every composite sets
`caisson.forDirectChildren.unsafeCrossChildReferences.nixops4Component`.
In a resource, `members` is empty, as it is in NixOps4.

A member that imports the nixops4-nixos NixOS resource module gets
its `nixos.module` evaluated as a caisson NixOS configuration nested
in the member, under the member name. Its special arguments are
`nixos.specialArgs`. The nixops4-nixos `nixosSystem` call does not
evaluate it. The `nixos` module in the `nixops4Component` class makes
`nixpkgs.lib.nixosSystem` return that configuration instead. The
shell of its deploy script comes from the package set caisson selects.
For a module with nothing caisson adds to it, the NixOS configuration
builds the system NixOS builds from the same module and the
nixops4-nixos `apply` module.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `nixops4Component` class.
- `mkConfiguration : { configModule?, cacheableOutputs?, defaultPkgs?, ecosystemSrc?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? }`
  builds the root, which is a composite and a deferred configuration
  of class `nixops4Component`. The root is declared as
  `caisson.children.nixops4.nixops4`. `configModule` is the
  root component module, a root module as `mkRoot` takes them.
  It defaults to the configuration registered under its name in
  `configs/nixops4`. `cacheableOutputs` is the list of outputs that a
  tool may cache, by member path, which is the names from the root
  joined with `.`. The list `{ "web.address" = [ "stdout" ]; }` lets a
  tool cache the output `stdout` of the member `address` of the
  composite `web`.
  `moduleImports` selects from the `nixops4Component` class in the
  registry for the root. The root gives its discovery program as a
  native root does.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`. Its `ecosystemArgs.specialArgs` are the special
  arguments that every component gets, as `mkRoot` takes them for the
  root.
  They join those that caisson supplies, `lib` and
  `resourceProviderSystem`.

### `caisson.caisson-disko` (module class `caisson-disko`)

`caisson-disko` is the native disko integration, and the integration
we recommend for new configurations. A disko configuration is a disk
layout.

- **Source:** `lib-overlays/caisson-disko/default.nix`

The NixOS configurations installed onto the layout are nested in the
disko configuration. Those NixOS configurations get the file
systems, boot settings, and swap that the layout produces. The scripts
that format and destroy the disks are outputs of the layout. The
layout and each NixOS configuration installed onto it are separate
configurations, and a layout can hold more than one NixOS configuration.
The integration named `disko`, below, supports the forms that disko
itself uses: a NixOS configuration and its layout as a single
configuration, or a layout that stands alone.

A disko configuration is a module in the `caisson-disko` class. It
sets `disko.devices`, the disko grammar for the disks. The option is
typed with the disko type library, from the disko source that the
composition declares or pins under the name `disko`. It declares the
NixOS configurations installed onto the layout under
`caisson.children.nixos.<name>`, as any configuration declares
them. It can declare none, as for a data array.

A flake registers the layout as `configs/caisson-disko/nas-1/default.nix`:

```nix
{ ... }:
{ lib, ... }:
{
  disko.devices.disk.main = {
    device = "/dev/disk/by-id/nvme-Samsung_SSD_980_PRO_1TB_S5GXNX0T123456";
    type = "disk";
    content = { type = "gpt"; partitions = { /* ... */ }; };
  };
  # The NixOS configuration registered as `configs/nixos/nas-1`.
  caisson.children.nixos.nas-1 = lib.caisson.nixos.mkConfiguration { };
}
```

and declares it where it belongs, here at the top of its flake.
`mkConfiguration` without `configModule` takes the configuration
registered under its attribute name, here
`configs/caisson-disko/nas-1`:

```nix
caisson.children.caisson-disko = {
  nas-1 = lib.caisson.caisson-disko.mkConfiguration { };
};
```

The layout is evaluated with an `evalModules` call in caisson over
`disko.devices`, the framework modules, the selection, and the
configuration module. The class also declares `assertions`, a list of
`{ assertion, message }` as in NixOS. A module in the class refuses a
layout with an assertion that is false. Each layout output then fails
with the messages from those assertions.

The layout outputs are:

- `serializableLayout`, the device tree as data, without the disko
  internal attributes and functions;
- `layoutHash`, the sha256 of `serializableLayout` as JSON, which
  identifies the disks that the layout describes;
- `nixosConfig`, the NixOS settings that the devices produce
  (`fileSystems`, `boot`, and `swapDevices`), each a definition for a
  NixOS option;
- `meta`, the disko record of which device depends on which;
- `scripts`, by system, the scripts that disko makes from the layout:
  `format`, `mount`, `unmount`, `destroy`, `formatMount`,
  `destroyFormatMount`, and each of them without its dependencies
  (`formatNoDeps` and so on);
- `packages`, by system, the packages that the scripts run;
- `rootMountPoint`, the directory that the mount script mounts the
  layout under.

`scripts` and `packages` are keyed by the systems that the NixOS
configurations declared beside the layout are evaluated for. A layout
nested in a NixOS configuration has the same system as that NixOS
configuration. On each system, the scripts are built with the package
set that the layout selects, as a NixOS configuration selects its
package set. That is the package set that `defaultPkgs` selects where
the layout is constructed, else what the nearest configuration above
selected, else the package set named `default`.

The default check is `format`, in the `build` category. It builds the
format script for the layout on each system. A layout turns it off
with `caisson.checks.format.enable = false`.

The default module in the class adds the NixOS module
`caisson-disko-layout` from caisson to the default selection of the
NixOS configurations nested in the layout. That module defines
`fileSystems`, `boot`, and `swapDevices` from the layout's
`nixosConfig`, at default priority, and refuses a layout that produces
settings under any other key. A NixOS configuration that passes
`moduleImports` lists the module itself, as
`caisson/caisson-disko-layout` in a flake that lists caisson in
`projects`. A module in a NixOS configuration that needs more of its
layout uses it through `lib.caisson.evalManifest.nearest.caisson-disko`.

A layout exports its NixOS configurations under the names they are
declared with. So the NixOS configuration declared as `nas-1` in the
layout `nas-1` is published as `nixosConfigurations.nas-1`, and is
the node `nas-1` in a colmena configuration that declares the layout.

Where a layout holds a single NixOS configuration, we recommend naming
the NixOS configuration after the layout. The layout's module declares
it under the layout's name, read from the manifest, and caisson's
default NixOS module sets the host name to the name the NixOS
configuration is declared under:

```nix
{ lib, ... }: {
  caisson.children.nixos.${lib.caisson.evalManifest.name} =
    lib.caisson.nixos.mkConfiguration { };
}
```

`mkConfiguration` without `configModule` takes the NixOS configuration
registered under its attribute name. So the layout `nas-1`
holds the NixOS configuration registered as `configs/nixos/nas-1`, and
publishes it as `nixosConfigurations.nas-1`, whose host name is, by
default, `nas-1` unless its modules set another.

A disko configuration is published as `diskoConfigurations.<name>`, in
the form that the disko CLI reads:
`{ disko.devices = <serializableLayout>; }`. The disko CLI evaluates
it again with the disko evaluator, so
`disko --mode format --flake '.#nas-1'` formats the disks that the
layout describes.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `caisson-disko` class.
- `mkConfiguration : { configModule?, defaultPkgs?, ecosystemSrc?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags?, rootMountPoint?, checked? }`
  builds a disko configuration, called with `{ name, parent }`. The
  configuration that declares it under
  `caisson.children.caisson-disko.<name>` finalizes it.
  `configModule` defaults to the configuration registered under its
  name in `configs/caisson-disko`. `ecosystemSrc` selects the disko
  source, a disko flake or source tree, from the dependencies passed to
  `mkLib` (`dependencies: dependencies.disko`). When it is absent, it
  is resolved from the composition. `defaultPkgs` selects the package
  set that the scripts are built with, and that the NixOS
  configurations nested in the layout run on. `rootMountPoint`
  defaults to `/mnt`. `checked` says whether the scripts are checked
  with shellcheck when they are built, and defaults to false.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call.
- The attribute set also holds what the `disko` integration, which is
  compatible with disko itself, builds on:
  - `ecosystemSrcOf` resolves the disko source.
  - `diskoLibOf` builds the disko type library from a source.
  - `devicesOptions` is the module that declares `disko.devices`.
  - `layoutOf` makes the outputs of an evaluated layout.
  - `pkgsBySystemOf` selects the package set for its scripts on each
    system.
  - `checkDeclarationsOf` reads the checks that it declares for each
    system.
  - `checks` is its default check, `format`.
  - `exportsTo` says how a layout is published.

### `caisson.disko` (module class `disko`)

`disko` is the disko integration that is compatible with disko itself.

- **Source:** `lib-overlays/disko/default.nix`

caisson supports each of the forms that disko has, as disko has them,
so a layout or a NixOS configuration written for disko is used with
caisson as it is.

- **A standalone layout.** A disko configuration is a module in the
  `disko` class. What a file written for the disko
  `diskoConfigurations` sets, `disko.devices`, is its module as it is.
  It is published as `diskoConfigurations.<name>`, which the disko CLI
  formats and mounts with `disko --flake .#<name>`.
- **A NixOS configuration that includes its layout.** A NixOS
  configuration that selects the NixOS module `disko` from caisson, and
  writes its layout as `disko.devices`, is the disko NixOS form,
  with the NixOS configuration and its layout in a single
  configuration. `disko-install`, the image builder, and the install
  test read this form.

For a NixOS configuration installed onto a layout that is a separate
configuration, we recommend `caisson-disko`, above.

A flake registers a layout as `configs/disko/data-array/default.nix`:

```nix
{ ... }:
{ ... }:
{
  # As written for disko.
  disko.devices.disk.main = { /* ... */ };
}
```

and declares it with
`caisson.children.disko.data-array = lib.caisson.disko.mkConfiguration { };`.

The layout is evaluated as disko evaluates a standalone layout. That
is `evalModules` over `disko.devices`, typed with the disko type
library, with the framework modules, the selection, and the
configuration module beside it. The outputs are those of
`caisson-disko`, without assertions, with the scripts and their
packages by system. The default check is `format`, as there.

The NixOS module `disko` imports the disko NixOS module, from the
disko source that the composition declares or pins under the name
`disko`. A NixOS configuration selects it with
`extraModuleImports = lib: [ lib.caisson.modules.nixos.disko ];`, or
with `lib.caisson.modules.nixos."caisson/disko"` in a flake that lists
caisson in `projects`. It sets `disko.devices`, and the other disko
module options such as `disko.imageBuilder`, in its modules. For a
layout and a NixOS module to which caisson adds nothing, it builds
the same system, with the same format script, that NixOS builds from
the disko module and the same modules.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `disko` class.
- `mkConfiguration : { configModule?, defaultPkgs?, ecosystemSrc?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags?, rootMountPoint?, checked? }`
  builds a disko configuration, called with `{ name, parent }`. The
  configuration that declares it under
  `caisson.children.disko.<name>` finalizes it. `configModule`
  defaults to the configuration registered under its name in
  `configs/disko`. The other arguments are those of `caisson-disko`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call.

### `caisson.caisson-facter` (module class `caisson-facter`)

A caisson-facter configuration describes the hardware of one computer,
from the hardware report that nixos-facter writes. See
[Hardware and disks](../guides/hardware-and-disks.md).

- **Source:** `lib-overlays/caisson-facter/default.nix`

It is a module in the class that holds that report as data, in
`facter.report`. Each value in `facter.reportPath`, the report's
`facter.json` file, is a default for `facter.report` at the same
attribute path. A module that defines a
single report value, such as `facter.report.uefi.supported = true;`,
replaces that value or adds it, and the other values in the file
stay. A definition of a list replaces the list in the file whole. The
configuration declares the NixOS configurations that run on the
hardware under `caisson.children.nixos`, and the disk layouts
on it under `caisson.children.caisson-disko`. A project can
extend the class
with further options about the hardware.

caisson evaluates the configuration with `evalModules`, on the
composed library, over the report options, `assertions`, the framework
modules, the selection, and the configuration module. Its outputs
are:

| Output | Value |
| --- | --- |
| `report` | the report, refused unless its `version` is one of `supportedReportVersions` or the report is empty |
| `reportFile` | the report as a JSON file |
| `serializableConfig` | the configuration as data, without caisson's options and without functions or attributes whose names begin with `_` |
| `hash` | the hash of `serializableConfig` |

Every output fails with the messages from the assertions that do not
hold.

The nearest NixOS configurations nested in the caisson-facter
configuration get the NixOS module `caisson-facter-hardware` from
caisson by default. That module defines each value in
`hardware.facter.report` from the report, at `mkDefault` priority. The
nixpkgs `hardware.facter` module turns the report into hardware
settings. A module in such a NixOS configuration replaces a report value
by defining it. A module that needs more of the hardware uses the
caisson-facter configuration through
`lib.caisson.evalManifest.nearest.caisson-facter`.

The nearest disk layouts nested in the caisson-facter configuration
get the caisson-disko module `caisson-facter-hardware` from caisson
by default. That module declares `facter.report` in the layout and
defines each value in it from the report, at `mkDefault` priority. A
module in the layout can compute what it lays out from
`config.facter.report`, and replaces a report value by defining it.
The module defines no other layout option.

A flake registers the hardware as
`configs/caisson-facter/box-1/default.nix`, with `facter.reportPath =
./facter.json;` and the NixOS configuration
`caisson.children.nixos.${lib.caisson.evalManifest.name} =
lib.caisson.nixos.mkConfiguration { };`. It is not published under an
output attribute set, and its outputs are on its manifest. The NixOS
configuration takes `configs/nixos/box-1` by its name. The same
declaration in that NixOS file is refused, since the file registered
for a configuration is not available to the configurations nested
inside it
(`configModule`, under the common arguments above).

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `caisson-facter` class.
- `mkConfiguration : { configModule?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a caisson-facter configuration. `configModule` defaults to
  the configuration registered under its name in
  `configs/caisson-facter`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call.
- `supportedReportVersions` is the list of report versions that the
  integration accepts, which is `[ 1 ]`.

Tests in caisson declare a NixOS configuration nested in a
caisson-facter configuration, from the report in the nixpkgs facter
test. It gets the same report, and the same kernel modules in its
initrd, that a NixOS configuration gets when it sets
`hardware.facter.reportPath` itself.

A NixOS configuration with no caisson-facter configuration above it
reads a `facter.json` by setting the nixpkgs option
`hardware.facter.reportPath`.

### `caisson.caisson-microvm` (module class `caisson-microvm`)

A caisson-microvm configuration holds the guests that a NixOS
configuration runs as microvm.nix virtual machines. `caisson-microvm`
is the native microvm.nix integration.

- **Source:** `lib-overlays/caisson-microvm/default.nix`

It is nested in that NixOS configuration as
`caisson.children.caisson-microvm.<name>`, and it declares its
guests as NixOS configurations, under `caisson.children.nixos`.
Each guest sets its `microvm.*` options in its modules. The
configuration itself is not published, and its guests are published
as `nixosConfigurations.<guest>`.

caisson evaluates the configuration with `evalModules`, on the composed
library, over the start options `autostart` and `restartIfChanged`,
the framework modules, the selection, and the configuration module.
The start options say how the NixOS configuration that runs the
guests starts them. The NixOS module `microvm-host` from caisson
defines them as the microvm.nix options `microvm.vms.<guest>.autostart`
and `microvm.vms.<guest>.restartIfChanged`. A NixOS configuration
selects that module to run the guests. It imports the microvm.nix host
module, and defines `microvm.vms.<guest>` from the start options. It
imports the host module from the microvm.nix source that the
composition declares or pins under the name `microvm`. It refuses the
NixOS configuration when a guest runs on another microvm.nix source,
such as a source that its caisson-microvm configuration's
`ecosystemSrc` selects. The
default module in the class adds the NixOS module `microvm-guest` from
caisson to the default selection of the nearest NixOS configurations
nested in the
caisson-microvm configuration, which are the guests. That module imports
the microvm.nix guest module, from the microvm.nix source that this
configuration resolved.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `caisson-microvm` class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a caisson-microvm configuration. `ecosystemSrc` resolves
  under the `microvm` key. `configModule` defaults to the configuration
  registered under its name in `configs/caisson-microvm`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call.

### `caisson.microvm` (module class `nixos`, owned by `caisson.nixos`)

A microvm configuration is a microvm.nix guest, written as users of
microvm.nix write one.

- **Source:** `lib-overlays/microvm/default.nix`

It is a NixOS configuration whose modules set the `microvm.*` options
of the microvm.nix guest module.
`caisson.microvm` is a second integration over the `nixos` class, as
`caisson.nixos-minimal` is. It holds constructors alone. Its modules
are registered with `caisson.nixos.mkModule`. The module list comes
from `caisson.nixos.compose`, with the microvm.nix guest module after
it. In the manifest tree, a guest is a NixOS configuration. Its
manifest `type` is `nixos`. It is declared under
`caisson.children.nixos` in the configuration that runs it, and
it is published as `nixosConfigurations.<name>`.

```nix
{ lib, ... }:
{
  # The guest registered as `configs/microvm/builder`.
  caisson.children.nixos = {
    builder = lib.caisson.microvm.mkConfiguration { };
  };
}
```

Here a NixOS configuration declares the guest `builder`, whose module
is the configuration registered as `configs/microvm/builder`. The
guest outputs are `toplevel`, `runner`, and `microvmSrc`, the
guest's microvm.nix source. `runner` is the program
that microvm.nix builds to start the guest, and the default check
`runner` builds that program. When the NixOS configuration selects
the NixOS module `microvm-host` from caisson, it runs the guest. That
module tells the guest apart from other NixOS configurations by its
`runner`, and defines the microvm.nix option `microvm.vms.builder`
from it. The microvm.nix source is resolved under the name `microvm`,
or given as `microvmSrc`, a function of `dependencies`. A refusal of
that source names `microvmSrc` and
`lib.caisson.microvm.mkConfiguration`. `ecosystemSrc` selects the
nixpkgs source for the guest from the dependencies, as it does for any
NixOS configuration.

- `mkConfiguration : { configModule?, ecosystemSrc?, microvmSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a guest. `configModule` defaults to the configuration
  registered under its name in `configs/microvm`.
- `mkConfigurations` builds a guest for each configuration registered
  for the integration as `configs/microvm/<name>`. It builds each as
  `mkConfiguration` builds it without `configModule`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the NixOS `eval-config.nix` call.

### `caisson.nixos-test` (module class `nixosTest`)

A nixos-test configuration is a NixOS VM test, which runs as a check
of the configuration it is nested in.

- **Source:** `lib-overlays/nixos-test/default.nix`

Its class is the class of the test modules that the NixOS test
framework evaluates with `evalTest`, from `nixos/lib` in a nixpkgs
source tree. A test such as the nixpkgs `nixos/tests/login.nix` is a
module in this class: it names the test, declares its nodes under
`nodes.<name>`, and gives the Python test script as `testScript`.

A test is evaluated per system, once for each system that its parent
evaluates its children for. The package set that the test selects for
that system is `hostPkgs` in the test framework, which the test
driver and the VMs run with. Its `pkgsLinux` is `node.pkgs`, the
package set that the nodes run on. The nixpkgs
`pkgs.testers.runNixOSTest` sets these options the same way. So a
test declared through this integration builds the same derivation as
that call with the same test module.

The test framework evaluates the test nodes itself, so the nodes are
not caisson NixOS configurations. The test manifest records the
modules that each node is given, as `declaration` events that carry
the node name. A test leaves the flake only as a check.
Its default check `test`, in the `vm` category, is the test driver
run, and no output attribute set publishes the test. A test nested in
a NixOS configuration gets the childless evaluation result from that
NixOS configuration as `nearest.nixos` in its manifest,
`lib.caisson.evalManifest.nearest.nixos.value.config`.
A home-manager configuration nested there gets it the same way.

A test is always nested in another configuration, so the integration
has no `mkTopConfiguration`.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `nixosTest` class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a test. `ecosystemSrc` resolves under the `nixos` key.
  `configModule` defaults to the configuration registered under the
  test name in `configs/nixos-test`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`.

### `caisson.nix-unit` (module class `nixUnit`)

A nix-unit configuration runs a file of nix-unit tests as a check of
the configuration it is nested in.

- **Source:** `lib-overlays/nix-unit/default.nix`

The `nixUnit` class is the class of the modules in a nix-unit
configuration. A nix-unit configuration names a file of unit tests,
`tests`, and the nix-unit program that runs them, `package`
(`modules/nixUnit/core`). The file is a function that returns the
nix-unit suite: an attribute set of test cases whose names begin with
`test`, each an `expr` and its `expected` value.

A nix-unit configuration is evaluated per system, once for each system
that its parent evaluates its children for. Its default check `unit`,
in the `unit` category, runs nix-unit over the file in a derivation. A
nix-unit configuration is published in no output attribute set, and
leaves the flake as its check alone.

nix-unit runs inside the build sandbox, where Nix can fetch nothing,
and it evaluates the file there. The file receives these arguments:

- `lib`, the library that a module in the configuration that declares
  the nix-unit configuration receives, except for its package configs,
  its source pins, and its evaluation manifest;
- `manifest`, the manifest in that library;
- `dependencies`, the dependencies that the nix-unit configuration
  pins.

A library cannot be passed from this evaluation to the evaluation in
the sandbox. So the check composes the library again there, from its
record:

- Each source that the library and the configuration use is named by
  its store path and its source information. A source that is a flake
  is evaluated again with `lib.caisson.callFlake` over its inputs. A
  source that is not a flake is its source information, with
  `sourceInfo` and `outPath`. Nix gives an input with `flake = false`
  in that form.
- The library root is named by its store path and by its source
  information. That information includes every field of the root,
  null or not. A file under `root.path` is named at the same position
  in the store path of the root. In the sandbox, `root.path` is the
  same position in the store path. For a root that `roots.git` reads,
  `root.path` is the directory in the working tree that the root was
  fetched from. `mkLib` writes the pin files of a directory under
  `root.path` in the same way.
- Each registry entry in the library is named by the file it was
  registered from, and registered again from that file. An eval data
  directory registered as a path is a path in the sandbox. An eval
  data directory registered as a string with a store path in it is
  the same string in the sandbox.
- The applied lib overlays are named by registry name, in the order
  that the library applied them.
- The default updaters that `upgrades` declares are recorded and
  declared again. The position that the manifest records for each
  updater is the position in the file that the sandbox evaluates.

The library composed in the sandbox differs from the library that a
module in the declaring configuration receives in its package configs,
its source pins, and its evaluation manifest. A test that reads a
package config, a pin, or the evaluation manifest fails with a message
that names it:

- The record does not hold the package config declarations in the
  library, which are functions. So the library holds the package
  config names and no package config.
- The record does not hold the source pins. No pin reader runs in the
  sandbox, since a pin reader fetches. So each source that has a `pin`
  holds the names of its pin and no pin. That covers the dependencies
  and projects of the library, and the dependencies of the nix-unit
  configuration.
- The record holds no evaluation. So the library has no evaluation
  manifest, `lib.caisson.evalManifest`. That manifest holds the
  evaluation of the declaring configuration, the configurations above
  it, and those nested in it. A test of what that evaluation holds is
  a check on the declaring configuration.

The check refuses six things during evaluation, each with a message
that names it:

- A registry entry that was given as a value, with no file. The
  sandbox cannot register it again. Register it from a file, as the
  caisson-core directory readers do.
- A file outside the Nix store, which is not in the sandbox. Nix
  copies the files of a flake to the store. Evaluate the caisson top
  as a flake, or move the file into a source that the caisson top
  pins.
- A file under `root.path` that the store path of the root does not
  hold, such as a file that git does not track. Git copies only
  the files it tracks. Track the file in git.
- A source directory that a derivation built. No copy of a directory
  gives its store path. The sandbox therefore cannot register it
  again. Register the directory with `lib.caisson.mkSourceDir`.
- A `defaultEcosystemSrc` that returns a source that is none of the
  dependencies of the library.
- A project with no `outPath`, such as the caisson top that
  `import dependencies.<name>` returns. The sandbox evaluates each
  project again from its source tree. Select the project from the
  dependencies that `pins.flake` or `pins.flake-compat` returns.
  These flake pin readers hand over the flake with its source tree.

A nix-unit configuration is always nested in another configuration,
and its tests receive the library that the parent configuration
receives. So the integration has no `mkTopConfiguration`.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `nixUnit` class.
- `mkConfiguration : { configModule?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a nix-unit configuration. `configModule` defaults to the
  configuration registered under its name in `configs/nix-unit`.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`.

### `caisson.terranix` (module class `terranix`)

A terranix configuration is a Terraform configuration written as
terranix modules.

- **Source:** `lib-overlays/terranix/default.nix`

It is evaluated with the terranix core, the `core/default.nix` in the
terranix flake or source tree, for each system that its parent
evaluates its children for. It runs on the package set selected for
it, which is `defaultPkgs` or else, when no configuration above
selects one, the package set named `default`. A flake registers it as
`configs/terranix/infra/default.nix` and declares it with
`caisson.children.terranix.infra = lib.caisson.terranix.mkConfiguration { };`,
which finds the configuration by its name.

Its value and its output `json` are the `config.tf.json` file that
Terraform reads, written as `terranixConfiguration` in the terranix
flake writes it, with the evaluated configuration under
`passthru.config`. caisson does not evaluate the terranix flake. So
the closure that the configuration builds leaves out the nixpkgs and
the other inputs that the terranix flake pins. A caisson top
publishes it as `terranixConfigurations.infra`, the name that the
terranix flake-parts module gives its configurations. A terranix
configuration that is a caisson top is that file.

terranix evaluates its modules itself, on the library in the package
set, and caisson cannot pass it the composed library as the library
for the evaluation. The modules get the composed library as the `lib`
argument. terranix merges and checks the options with the library in
the package set. terranix returns only the configuration that Terraform
reads and its `_meta`. So caisson passes the `caisson` option values
through `_meta.caisson`, a list that holds them. It passes the options
themselves through `_meta.caissonOptions`, a list that holds them too.
caisson reads both back from there. A terranix configuration therefore
declares checks in `caisson.checks`, check categories, check stages, and
configurations nested in it, as a NixOS configuration does.
`caisson.checks.json.enable = false;` turns off its default check
`json`.

terranix merges `_meta` as `anything`. A read through that merge
evaluates every value beside the value read, at each level of the
attribute path. A list of one element passes through the merge
unchanged. So a read of a configuration nested in a terranix
configuration evaluates no more of it than the same read in a
structural configuration. When a nested configuration fails, only the
outputs built from it fail.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `terranix` class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a terranix configuration. `configModule` defaults to the
  configuration registered under its name in `configs/terranix`.
  Special arguments go in `ecosystemArgs.extraArgs`, the name that
  terranix takes them by, through the `WithEcosystemArgs` variant.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns its `config.tf.json`, or
  the files by system when it is evaluated for more than one system.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the terranix core call (`pkgs`,
  `modules`, `extraArgs`, `strip_nulls`).

### `caisson.treefmt-nix` (module class `treefmt`)

A treefmt-nix configuration declares the formatters for a source
tree, written as treefmt-nix modules (`projectRootFile`,
`programs.<name>.enable`, `settings`).

- **Source:** `lib-overlays/treefmt-nix/default.nix`

It is evaluated per system, once for each system that its parent
evaluates its children for. It runs on the package set selected for
it, which is `defaultPkgs` or else, when no configuration above
selects one, the package set named `default`.

treefmt-nix evaluates its modules on a nixpkgs library. caisson
evaluates them with `evalModules`, on the composed library, over
`submodule-modules`, with `pkgs` set to the selected package set.
`submodule-modules` is the modules that treefmt-nix publishes for a
configuration embedded in another. The special arguments that those
modules need are read from the type that the treefmt-nix
`submoduleWith` returns.

| Output | Value |
| --- | --- |
| `wrapper` | treefmt with its configuration, the program `nix fmt` runs |
| `configFile` | the `treefmt.toml` |
| `programs` | the formatters by name |
| `check` | a function from a source tree to a derivation that fails when the tree is not formatted |

A flake registers the configuration as `configs/treefmt-nix/formatter/default.nix`
and declares it with
`caisson.children.treefmt-nix.formatter = lib.caisson.treefmt-nix.mkConfiguration { };`.
A caisson top publishes the wrapper of each exported treefmt-nix
configuration in `configurations.treefmt-nix`. It derives
`formatter.<system>` from `configurations.treefmt-nix`, and `nix fmt`
runs that output. `formatter` holds one configuration. A caisson top
with a second treefmt-nix configuration chooses one with
`caisson.exported.treefmt-nix`. Otherwise `formatter` refuses the two.

A caisson top whose `mkLib` is given a `root` has the `treefmt` check,
in the `format` category. The check is the `check` that the
treefmt-nix configuration in `formatter` builds over that root,
whatever the configuration's name. The caisson top gathers it into
its `checks`, as `checks.<system>.treefmt` when no other check has
that name, and lists it in its check record. So `nix flake check`
builds it, and fails when the source tree is not formatted. A caisson
top that exports no
treefmt-nix configuration has no `treefmt` check. One that exports two
has a `treefmt` check that fails with `formatter`'s refusal. The
check is listed whether or not the configuration evaluates. When the
configuration's package set fails, or caisson refuses its treefmt-nix
source, the `treefmt` check and `formatter` fail, and the other checks
evaluate. The treefmt-nix integration declares no default check for a
configuration, so each treefmt-nix configuration has the `evaluation`
check.

Tests in caisson check that the wrapper is the derivation that the
treefmt-nix `mkWrapper` builds from the same module on the same
package set. They also check that the gathered check is the `check`
that the exported configuration builds over the root, with no check
when none is exported and a failing check when two are. Another test
checks that a configuration whose package set fails, or whose source
caisson refuses, fails the `treefmt` check and leaves the other checks
evaluating.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `treefmt` class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a treefmt-nix configuration. `ecosystemSrc` selects the
  treefmt-nix flake or source tree from the dependencies passed to
  `mkLib` (`dependencies: dependencies.treefmt-nix`). When it is
  absent, it is resolved from the composition under the name
  `treefmt-nix`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns its evaluation result,
  or the evaluation results by system when it is evaluated for more
  than one system.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call.

### `caisson.nvf` (module class `nvf`)

An nvf configuration is a Neovim, written as nvf modules (`vim.*`).

- **Source:** `lib-overlays/nvf/default.nix`

It is evaluated per system, once for each system that its parent
evaluates its children for. It runs on the package set selected for
it, which is `defaultPkgs` or else, when no configuration above
selects one, the package set named `default`.

nvf evaluates its modules with `neovimConfiguration`, on the nixpkgs
library extended with the nvf `lib.nvim`. caisson evaluates the same
module list, `modules/modules.nix`, with the special arguments that
`neovimConfiguration` passes. It evaluates them on the composed
library extended with `lib.nvim` from the same nvf source. The nvf
modules read the nvf flake inputs, so `ecosystemSrc` selects the nvf
flake from the dependencies passed to `mkLib`
(`dependencies: dependencies.nvf`). When it is absent, it is resolved
from the composition under the name `nvf`.

The output is `neovim`, the wrapped Neovim that `neovimConfiguration`
returns. A caisson top publishes the configuration as
`configurations.nvf.<name>`, in the shape that
`neovimConfiguration` returns, `neovim`, `config`, and `options`, with
the [profile](#profiles-caissonprofile-activation) outputs
`activationPackage` and `profile` added. Tests in caisson check that
the Neovim is the derivation that `neovimConfiguration` builds from
the same module on the same package set.

An nvf configuration is kept in a separate Nix profile, and its parent
configuration, such as a home-manager configuration, activates it by
default. See
[profiles](#profiles-caissonprofile-activation). Its outputs
`activationPackage` and `profile` are that profile.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `nvf` class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds an nvf configuration. `configModule` defaults to the
  configuration registered under its name in `configs/nvf`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns its evaluation result,
  or the evaluation results by system when it is evaluated for more
  than one system.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call.

### `caisson.nixvim` (module class `nixvim`)

A nixvim configuration is a Neovim, written as nixvim modules
(`plugins.*`, `opts`, `keymaps`).

- **Source:** `lib-overlays/nixvim/default.nix`

It is evaluated per system, once for each system that its parent
evaluates its children for. It runs on the package set selected for
it, which is `defaultPkgs` or else, when no configuration above
selects one, the package set named `default`.

nixvim evaluates its modules with `evalNixvim`. That is `evalModules`
over `modules/top-level`, on a library extended with the nixvim
library overlay. caisson makes the same evaluation on the composed
library extended with that overlay, imported from `lib/overlay.nix`,
with `nixpkgs.pkgs` set to the selected package set. That is how
`evalNixvim` evaluates outside a flake. `ecosystemSrc` selects the
nixvim flake or source tree from the dependencies passed to `mkLib`
(`dependencies: dependencies.nixvim`). When it is absent, it is
resolved from the composition under the name `nixvim`. caisson does not evaluate the
nixvim flake, and leaves the nixvim `flake` option unset. So the
closure that the configuration builds leaves out the nixpkgs and the
other inputs that the nixvim flake pins. nixvim takes its man pages
from its flake packages, so the Neovim that a nixvim configuration
builds has none.

The output is `package`, the Neovim (`config.build.package`). A
caisson top publishes the evaluated configuration as
`nixvimConfigurations.<system>.<name>`, the name that the nixvim flake
publishes configurations under, with the
[profile](#profiles-caissonprofile-activation) outputs
`activationPackage` and `profile` added. Tests in caisson check that
the package is the derivation that `evalNixvim` builds outside a
flake from the same module on the same package set.

A nixvim configuration is kept in a separate Nix profile, as an nvf
configuration is, and its parent configuration activates it by
default. See
[profiles](#profiles-caissonprofile-activation).

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `nixvim` class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a nixvim configuration. `configModule` defaults to the
  configuration registered under its name in `configs/nixvim`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns its evaluation result,
  or the evaluation results by system when it is evaluated for more
  than one system.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call.

### `caisson.nemacs` (module class `nemacs`)

A nemacs configuration is an Emacs, written as nemacs modules
(`bundles`, `init`, `packages`, `overrides`).

- **Source:** `lib-overlays/nemacs/default.nix`

It is evaluated per system, once for each system that its parent
evaluates its children for. It runs on the package set selected for
it, which is `defaultPkgs` or else, when no configuration above
selects one, the package set named `default`. The integration needs no
ecosystem source. The nemacs core module is the module named
`core` that the nemacs flake registers for the class. The nemacs
flake registers it when the composition lists the nemacs project in
the `projects` given to `mkLib`, as in
`projects = dependencies: { inherit (dependencies) caisson nemacs; };`.
A nemacs configuration in a composition that does not list the nemacs
project has no `build.package` option. Such a configuration is
refused, with an error that names the configuration and the project to
list. Its outputs and its checks fail with the refusal, and the
configurations beside it evaluate. The evaluator is the module system
on the composed library, with `pkgs` given as a module argument, as
the nemacs `evalNemacs` function gives it.

The output is `package`, the editor, which is `config.build.package`
in the evaluation. A caisson top publishes the configuration as
`configurations.nemacs.<name>`, with `package`,
`activationPackage`, `profile`, `config`, and `options`.
`activationPackage` holds the `activate` script for the profile
described next, after the drift check, and `profile` says where that
profile is.

A nemacs configuration is kept in a separate Nix profile, as a
home-manager configuration keeps its generations
(`lib.caisson.integrations.profileOf`). Its output `activationPackage`
holds `activate`, which points the profile at the editor, and
`profile` says where the profile is. A NixOS, nix-darwin, or
system-manager configuration, a home-manager configuration, or a hjem
configuration activates its nested nemacs configurations by default
each time it is activated, with the `profile-activation` module in its
class. `activate` switches the editor alone.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `nemacs` class.
- `mkConfiguration : { configModule?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a nemacs configuration. `configModule` defaults to the
  configuration registered under its name in `configs/nemacs`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns its evaluation result,
  or the evaluation results by system when it is evaluated for more
  than one system.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the `evalModules` call.

### `caisson.nix-topology` (module class `topology`)

A nix-topology configuration is a network diagram.

- **Source:** `lib-overlays/nix-topology/default.nix`

It holds the NixOS configurations nested in it, whose `topology`
options nix-topology reads, and modules in the class that add nodes
and networks. It is
evaluated per system, once for each system that its parent evaluates
its children for. It runs on the package set selected for it,
extended with the nix-topology packages.

caisson evaluates the nix-topology `topology` modules with
`evalModules` on the composed library. It sets `nixosConfigurations`
to the NixOS configurations that belong to the nix-topology
configuration. They are evaluated for the system that the
nix-topology configuration is evaluated for. Each is keyed by the name
that the nix-topology configuration publishes it under, relative to the
nix-topology configuration, and not by the name that the caisson top
publishes it under. A NixOS configuration `h1` in the nix-topology
configuration `topology` is keyed `h1`. The caisson top publishes it as
`topology/h1` when another `h1` sits beside `topology`. A NixOS
configuration belongs to the nix-topology configuration when no other
NixOS configuration sits between them. A NixOS configuration nested in
the nix-topology configuration, directly or through a structural group,
is drawn. A NixOS configuration nested in such a NixOS configuration is
not drawn. They are read from the configurations the nix-topology
configuration exports, so its `caisson.exported.nixos` selector decides
which are drawn.

The default module in the class adds the NixOS module `topology` from
caisson to the nearest NixOS configurations nested in a nix-topology
configuration, through `caisson.forNearestChildren`. That module
imports the nix-topology NixOS module from the nix-topology source
that the nix-topology configuration resolved. The nix-topology NixOS
module declares the `topology` options. A NixOS configuration that
passes `moduleImports` lists it as `caisson/topology` in a flake that
lists caisson in `projects`. `ecosystemSrc` selects the nix-topology
flake or source tree from the dependencies passed to `mkLib`
(`dependencies: dependencies.nix-topology`). When it is absent, it is
resolved under the name `nix-topology`.

The outputs are `output`, the rendered diagram, and `ecosystemSrc`, the
nix-topology source. A caisson top publishes each exported
nix-topology configuration in `configurations.nix-topology`, and
derives `topology.<system>` from the one exported configuration.
`topology` refuses a second one, and `caisson.exported.nix-topology`
chooses which one it takes. The value is the evaluation result, where
the nix-topology flake module publishes it,
so `nix build '.#topology.x86_64-linux.config.output'` builds the
diagram. The NixOS configurations nested in a nix-topology
configuration are published as `nixosConfigurations` like any NixOS
configuration. Tests in caisson build a nix-topology configuration
with NixOS configurations nested in it directly and through a
structural group.
They check that its nodes and diagram are what nix-topology gives for
the same NixOS configurations evaluated with its NixOS module. They
also check that a NixOS configuration nested in one of those NixOS
configurations is not drawn.

### `caisson.kubenix` (module class `kubenix`)

A kubenix configuration is Kubernetes resources written as kubenix
modules.

- **Source:** `lib-overlays/kubenix/default.nix`

The modules import the kubenix modules they use from the `kubenix`
argument (`imports = [ kubenix.modules.k8s ];`). caisson makes the
evaluation that the kubenix `evalModules` makes, on the composed
library extended with the kubenix `upstreamables.nix`, with the same
`kubenix` argument. It does so for each system that its parent
evaluates its children for, on the selected package set.
`ecosystemSrc` selects the kubenix flake or source tree from the
dependencies passed to `mkLib` (`dependencies: dependencies.kubenix`).
When it is absent, it is resolved under the name `kubenix`.

The output is `result`, the resources as the JSON file that
`kubectl apply -f` reads. It is the `kubernetes.result` from the
kubenix `k8s` module. A caisson top publishes the configuration as
`configurations.kubenix.<name>`, the evaluation result that
the kubenix `evalModules` returns, whose `config.kubernetes.result`
is the result. Tests in caisson check that the result is the result
that the kubenix `evalModules` gives the same module.

### `caisson.nixidy` (module class `nixidy`)

A nixidy configuration is an Argo CD environment written as nixidy
modules (`nixidy.target`, `applications.*`).

- **Source:** `lib-overlays/nixidy/default.nix`

caisson evaluates it with the nixidy `mkEnv`. It gives `mkEnv` the
composed library as the evaluation library. Through the `mkEnv`
argument `libOverlay`, it also gives the attribute sets in the
composed library that the nixidy library lacks, such as `caisson`.
`mkEnv` returns no options. So caisson adds a module that passes the
options under `caisson` through the configuration, as the internal
option `_caissonOptions`. caisson reads them back from there. A nixidy
configuration therefore declares checks in `caisson.checks`, check
categories, check stages, and configurations nested in it, as a NixOS
configuration does. `caisson.checks.environment.enable = false;` turns
off its default check `environment`.
`ecosystemSrc` selects the nixidy flake from the dependencies passed
to `mkLib` (`dependencies: dependencies.nixidy`). When it is absent,
it is resolved under the name `nixidy`.

caisson sets the environment for a nixidy configuration as `mkEnvs`
in nixidy sets it for each of its `envs`. `nixidy.env` is the name the
configuration is declared under, and `nixidy.target.rootPath` is
`./manifests/<name>`. caisson sets `nixidy.env` and
`nixidy.target.rootPath` with `mkDefault`, so a module in the
configuration can set other values. The nixidy configurations `prod`
and `staging` render into `./manifests/prod` and
`./manifests/staging`, and the prune selector in each environment
names that environment. A nixidy configuration nested in another
configuration takes the name it is declared under there, not the name
it is published under. Two nixidy configurations declared under the
same name in different configurations render the same environment
into the same root path, unless a module in one sets other values. A
nixidy configuration that is a caisson top is declared under no name,
so caisson sets neither `nixidy.env` nor `nixidy.target.rootPath`. It
keeps the nixidy defaults, the environment `default` and the root
path `./`.

The outputs are `environmentPackage`, the rendered manifests,
`activationPackage`, and `bootstrapPackage`. A caisson top publishes
the configuration as `nixidyEnvs.<system>.<name>`, which the nixidy CLI
reads. Tests in caisson check that the environment for a nixidy
configuration is the environment that `mkEnvs` renders under the same
name from the same module. For a nixidy configuration that is a
caisson top, they check that its environment is the environment that
`mkEnv` renders from the same module.

The nix-topology, kubenix, and nixidy integrations each take the same
arguments as `caisson.treefmt-nix`:

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  integration class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a configuration. `configModule` defaults to the configuration
  registered under its name in `configs/<integration>`.
- `mkTopConfiguration` takes the same arguments.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the call to the evaluator (the `mkEnv`
  arguments for nixidy).

### `caisson.system-manager` (module class `systemManager`)

A system-manager configuration is the system on a computer running
another Linux distribution.

- **Source:** `lib-overlays/system-manager/default.nix`

It is evaluated as the system-manager `makeSystemConfig` evaluates
it, for each system that its parent evaluates its children for. A
flake registers it as `configs/system-manager/default/default.nix`
and declares it with
`caisson.children.system-manager.default = lib.caisson.system-manager.mkConfiguration { };`.
Its value and its output `toplevel` are the system, with the evaluated
configuration under `passthru.config`. A caisson top publishes it as
`systemConfigs.default`, which `system-manager switch --flake .` reads
when it is given no name. By default, a system-manager configuration
activates its nested home-manager and hjem configurations, and the
profiles for its nested nvf, nixvim, and nemacs configurations, with
[`modules.systemManager."caisson/default"`](#modulessystemmanagercaissondefault).

A system-manager configuration runs on the package set selected for
it, which is `defaultPkgs` or else, when no configuration above
selects one, the package set named `default`, as with each other
integration. It also runs on the source resolved under
the `nixos` key, as a NixOS configuration does (see
[Ecosystem sources](../concepts/ecosystem-sources.md)). The
system-manager flake publishes `makeSystemConfig` from its
`nix/lib.nix`, called with the nixpkgs that the flake pins. caisson
reproduces `makeSystemConfig` against the flake's source tree. The
reproduction runs with the source resolved under the `nixos` key and
the composed library, as the NixOS integration calls
`nixos/lib/eval-config.nix` with them. caisson imports `nix/lib.nix`
for `printAttrPos` alone.
The library and the evaluation come from the composed library. The
NixOS modules that system-manager imports come from the source
resolved under the `nixos` key.

`makeSystemConfig` makes `pkgs` itself, and declares `nixpkgs.pkgs`
read-only. caisson passes the selected package set as the `pkgs`
special argument, which the module system takes before
`_module.args`. So the selected package set is `pkgs` in each module,
and `nixpkgs.pkgs`. `userborn`, the user manager that system-manager
pins, is built from the same source on the selected package set.
caisson defaults `nixpkgs.hostPlatform` to the platform that the
selected package set is built for.

The selected package set makes `nixpkgs.overlays`, `nixpkgs.config`,
and the `makeSystemConfig` argument `overlays` have no effect. So a
configuration that sets one of them is refused. A configuration whose
`nixpkgs.hostPlatform` differs from the platform that the selected
package set is built for is refused too. Package configs and package
overlays are declared in the `mkLib` call. The modules get the composed
library as `lib`.

A system-manager configuration evaluates on a nixpkgs from
nixos-unstable, where the NixOS nix module has changed in ways that
system-manager does not handle yet. caisson adds these modules so that
such a configuration evaluates:

- The option `services.displayManager.hiddenUsers` is declared, with
  the default `[ ]`. A system-manager configuration has no display
  manager, so setting it changes nothing.
- When the NixOS nix module declares `nix.enable` and `nix.package`,
  the system-manager module that also declares them is disabled.
  `nix.enable` then defaults to false, as it does in system-manager.
  When a configuration sets `nix.enable`, the `/etc/nix/nix.conf` that
  it writes replaces a file already at that path, and the experimental
  features `nix-command` and `flakes` are on by default.

Each module is added only while the nixpkgs and system-manager
sources need it.

- `mkModule : freeformModule -> module` is `mkModule` bound to the
  `systemManager` class.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?, excludedDefaultModuleImports?, tags?, extraTags?, excludedDefaultTags? } -> configuration`
  builds a system-manager configuration. `configModule` defaults to
  the configuration registered under its name in
  `configs/system-manager`.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  configuration in a caisson top, and returns its system, or the
  systems by system when it is evaluated for more than one system.
- `mkConfigurationWithEcosystemArgs` is the variant with
  `ecosystemArgs`, merged over the arguments of caisson's reproduction
  of `makeSystemConfig`. It can set `modules` and
  `allowUnsupportedNixpkgs`, and it is refused when it sets
  `overlays`. Its `specialArgs` join the special arguments
  that caisson supplies, which are `lib`, `pkgs`, and `userborn`.
