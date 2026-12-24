# Library Reference

A composed library carries the framework namespaces `lib.caisson-core`
and `lib.caisson`. `lib.caisson-core` holds the machinery, injected by
`mkLib` itself (its code lives in
[caisson-core](https://github.com/nix-caisson/caisson-core), which
caisson pins internally). `lib.caisson`
holds the integrations and the pkgs-dependent tooling, contributed by
the overlays this flake exports. The `lib` output of the caisson flake
is its composed library, so both namespaces are in it
(`caisson.lib.caisson-core`, `caisson.lib.caisson`).

Type notation used below:

- `lib`: a composed nixpkgs-style library attrset
- `module`: a module for some module class's module system
- `overlayFn`: `final: prev: attrs`, the standard overlay function
- `libOverlay`: `{ imports : listOf libOverlay; overlay : overlayFn }`,
  the built overlay produced by `mkLibOverlay` (both keys always present)
- `path` arguments are imported before the rules below apply

## The caisson-core namespace

- **Source:** caisson-core's `lib/default.nix` (the `compose`
  primitive, and the composition of the entries below) and
  `lib-overlays/<name>/default.nix` (`compose`, `resolve`,
  `lifecycle`, `readers`, `lists`, `attrsets`, `strings`,
  `functions`). caisson-core is a composition of those entries.
  `mkLib` composes them into the library it builds under the keys
  `caisson-core/<name>`, and an entry registered under the same key
  replaces the entry of that key.

### `mkLib`

```
mkLib :
  { dependencies      : attrs                              # the tree's pinned trees, as a pin reader returns them
  , root              ? null : root                        # the tree's identity; null for a composition that is not a caisson top
  , name              ? null : str                         # the project's name, also the namespace it contributes
  , modules           ? (lib: { })
                      : lib -> attrsOf (attrsOf module)    # class -> name -> module
  , configs           ? (lib: { })
                      : lib -> attrsOf (attrsOf module)    # class -> name -> configuration
  , libOverlays       ? (lib: { })
                      : lib -> attrsOf libOverlay          # given the core lib
  , libOverlayImports ? (lib: <every project and local registration>)
                      : lib -> listOf libOverlay           # given the core lib
  , extraLibOverlayImports ? (lib: [ ])
                      : lib -> listOf libOverlay           # given the core lib
  , pkgOverlays       ? (lib: { })
                      : lib -> attrsOf pkgOverlay          # given the bootstrap lib
  , pkgSets           ? (lib: { })
                      : lib -> attrsOf configuration       # package configs by name, given the registered lib
  , defaultEcosystemSrc ? (dependencies: { })
                      : dependencies -> attrs              # the tree's default source per ecosystem key, as a function of dependencies
  , upgrades          ? { }
                      : attrsOf { updater : str; args ? attrsOf (str | number | bool); }
                                                           # the default updater of each dependency, by dependency name
  , systems           ? null : listOf str                  # the platforms the tree builds on
  , projects          ? { } : attrs                        # consumed upstream contributions, by project name
  } -> lib
```

Builds a composed library over the seed, the empty attribute set: the
`caisson-core` entry (registered under that name, so a registration
under the same name replaces it), the selected registered overlays,
then the synthetic overlays: the local module registrations (so local
names win over overlay-borne contributions) and the manifest. In a
flake that uses caisson, the selected overlays include the
`nixpkgs-lib` entry, which is the `lib` of nixpkgs loaded from the
source `ecosystemSrc "nixpkgs-lib"` resolves: the source
`defaultEcosystemSrc dependencies` returns for the `nixpkgs-lib` key, else
the source pinned under exactly that name in `dependencies`. The caisson
integration overlays import it. Every source arrives as an argument
or a declaration; the exact-name fallback over `dependencies` applies to
ecosystem resolution only (see
[Ecosystem sources](../concepts/ecosystem-sources.md)).

The library is built in stages, each a new fixpoint over the
seed with a manifest in `lib.caisson-core.libManifest`. Each stage
exists because some argument is a function of it:

- The **core lib** holds the `caisson-core` entries and nothing else,
  with the lib overlay registry grafted onto its manifest.
  `libOverlayImports` receives it.
- The **bootstrap lib** adds the selection, and with it the
  `nixpkgs-lib` entry and every integration namespace. `modules` and
  `configs` receive it; its manifest has no `modules`,
  `moduleProjects`, `configs`, `pkgOverlays` or `pkgSets`.
- The **registered lib** is the same entries with the module
  registrations, the configurations and the package overlay registry
  grafted on. `pkgSets` receives it, since a package config selects
  from those registries; its manifest has no `pkgSets`. It is built
  only when a package config is read.
- The **full lib** adds `pkgSets`. `mkLib` returns it.

The core, bootstrap and registered manifests have `childless = true`.
A registration made at an earlier stage still closes over the full
lib. The constructors the earlier libs hold (`mkModule`,
the integrations' `mkModule`, `mkLibOverlay`, `mkPkgOverlay`) give the
entry the full lib as `closure-lib`. The manifest of that lib holds
the registry the entry joins, which `closure-lib.caisson.modules.<class>`
reads, so a module imports a sibling by name. A registration under a
`caisson-core/<name>` key replaces that entry from the bootstrap stage
on; the core lib keeps the original.

`dependencies` and `root` come from a pin reader (see `pins` below); in a
flake, `inherit (caisson-core.lib.caisson-core.pins.flake inputs)
dependencies root;`. The manifest records `dependencies` as
`lib.caisson-core.libManifest.dependencies`, and the registered overlays
and modules read them as `closure-lib.caisson.dependencies`, so a
registered file sees the pinned trees under their input names and no
`self`. The signature is the pattern
of `mkLib`, with no `...`: a missing or unexpected argument, a
leftover `inputs` included, is Nix's error at the call site,
naming `mkLib` and pointing at the pattern.

- `modules` receives the bootstrap lib and returns the class-keyed
  registration, built with the
  integrations' `mkModule` helpers (`lib.caisson.nixos.mkModule`,
  `lib.caisson.flake-parts.mkModule`, and so on).
  `lib.caisson.mkModule "<class>"` is for a class no integration
  covers. `lib: lib.caisson.mkModules ./modules` reads the
  conventional layout.
- `configs` receives the bootstrap lib the same way and returns the
  configurations of the flake, keyed by integration then name, the
  layout `configs/<integration>/<name>` on disk
  (`configs/nixos-minimal/<name>` for a NixOS configuration of
  nixos-minimal); `lib: lib.caisson.mkModules ./configs` reads that
  layout. Each configuration has the class of its integration as its
  `_class`. They come back in the manifest, which
  `lib.caisson.configs.<integration>.<name>` reads, so a caisson top and a
  configuration that evaluates another configuration declared inside
  it read them by name rather than by a path out of their directory.
- `libOverlays` receives the core lib and returns the registered
  overlays. An entry is made with `lib.caisson.mkLibOverlay`,
  which closes it over the composition;
  `lib: lib.caisson.mkLibOverlays ./lib-overlays` reads the
  layout.
- `pkgOverlays` receives the bootstrap lib and returns the registered
  package overlays. An entry is made with
  `lib.caisson.mkPkgOverlay`;
  `lib: lib.caisson.mkPkgOverlays ./pkg-overlays` reads the
  layout (see `pkgOverlays` below).
  These four arguments take exactly the function shape shown; passing
  anything else is an error. [`conventions`](#conventions) gives them for the
  conventional layout.
- `pkgSets` receives the registered lib and returns the package
  configs of the flake by name, each a configuration that the
  constructor of an integration built:
  `pkgSets = lib: lib.caisson.nixpkgs.mkConfigurations { };` declares
  a package config for every configuration in `configs/nixpkgs`
  (see `caisson.nixpkgs` below), and `conventions` gives that
  function. `mkLib` finalizes each with the name
  it is declared under and the registered manifest as its parent, and
  records them in the manifest's `pkgSets`; the flake reads its
  package sets from there. Where `pkgSets` is left out or returns an
  empty attribute set, `lib.caisson.mkLib` declares
  `default = lib.caisson.nixpkgs.mkConfiguration { };`, provided the
  library composes the nixpkgs integration, a source resolves under
  the `nixpkgs` key, and the call declares `systems`.
- `libOverlayImports` selects which registered overlays apply to the
  `lib` of this flake. It receives the core lib and names entries from
  the `libOverlays` registry described below.
  `libOverlayImports = lib: [ lib.caisson.libOverlays.my-overlay ];`
  selects the entry registered as `my-overlay`. The default selects
  the project and local registrations, and a selection given here
  replaces it.
- `extraLibOverlayImports` has the same form and adds to the
  selection, whichever it is: a flake that names a further entry with
  it keeps the default.
  Registration also feeds export, so what is registered and what is
  selected can differ.
- `defaultEcosystemSrc` is a function of `dependencies` returning the
  default source of the flake per ecosystem key, keyed by the exact names
  the integrations resolve
  (`dependencies: { nixpkgs-lib = dependencies.nixpkgs; nixos = dependencies.nixpkgs; }`
  gives the library and the NixOS module collection from a checkout
  pinned under the `nixpkgs` key). An attribute set given in place of
  the function is refused. mkLib records what the function selects in
  the manifest as `defaultEcosystemSrc`, and the name of each selected
  source among `dependencies` as `defaultEcosystemSrcNames`, null for a
  value the function builds in another way. The `nixpkgs-lib` entry it
  composes reads its source
  through `ecosystemSrc "nixpkgs-lib"`, the same resolution every
  ecosystem uses; the integrations interpret the rest.
- `upgrades` names the default updater of a dependency, the program
  on the workstation that `topside upgrade` runs to move it to a newer
  revision, with the arguments of that updater. It is plain data, an
  attribute set by dependency name:
  `upgrades.colmena = { updater = "tag"; args.pattern = "^v[0-9.]+$"; };`.
  An entry leaves `args` out where the updater takes none. mkLib
  records each entry on its dependency in the manifest, as
  `dependencies.<name>.upgrade` (see `manifest` below). A dependency
  that `upgrades` does not name moves by the updater of its pin
  system (`nix flake update <name>`, `npins update <name>`). The
  updater name is a string and not a registry key, because the updater
  is a program installed on the workstation and not part of the
  composition. mkLib refuses an entry that names a dependency
  `dependencies` does not hold, and the message names the dependencies
  it holds. It refuses an entry with fields other than `updater` and
  `args`, an updater that is not a non-empty string, and an argument
  that is not a string, a number or a boolean. A function, a path, a
  derivation, a list or a string with a store path in it could carry
  code for the workstation to run, and the composition supplies none.
  It refuses an entry for a dependency given as a bare path or string,
  which has no pin system to move it. `upgrades` is an argument of
  `mkLib` alone: a configuration declared inside the caisson top takes
  none.
- `projects` consumes whole upstream contributions
  (`{ my-dep = inputs.my-dep; }`). A project contributes the
  dictionaries `libOverlays`, `pkgOverlays` and class-keyed `modules`.
  For a flake built with caisson, mkLib reads these dictionaries from
  the manifest of the flake, at `lib.caisson-core.evalManifest` in the
  `lib` output, where they are under `outputs.exports`. mkLib ignores
  the other outputs of that flake. A value with no manifest is read as
  an attribute set that holds these dictionaries itself.
  A project's overlays and package overlays join
  their registries and its modules join the class registry under
  `<project>/<name>`, so the existing selections keep per-item
  choice: `libOverlayImports` decides which overlays apply, the
  registry selection at each use site decides which modules load, and
  a local registration beats a same-named project entry. Registering
  a single overlay by hand is the way to cherry-pick or rename it.

### `mkModules`, `mkLibOverlays`, `mkPkgOverlays`

```
mkModules     : path -> attrsOf (attrsOf module)   # <dir>/<class>/<name>/default.nix
mkLibOverlays : path -> attrsOf libOverlay         # <dir>/<name>/default.nix
mkPkgOverlays : path -> attrsOf pkgOverlay         # <dir>/<name>/default.nix
```

The directory readers. A reader belongs to the lib it is read from:
it takes a directory and returns the registrations, built with the
entry constructors of that lib. Each registry
function of `mkLib` receives a lib, so a flake with the conventional
layout takes the reader from it and names the directory:

```nix
modules = lib: lib.caisson.mkModules ./modules;
configs = lib: lib.caisson.mkModules ./configs;
libOverlays = lib: lib.caisson.mkLibOverlays ./lib-overlays;
pkgOverlays = lib: lib.caisson.mkPkgOverlays ./pkg-overlays;
```

The readers are the registered entry `caisson-core/readers`, so a
composition that registers another entry under that name reads its
directories with that entry.

`mkModules` reads the first directory level as the class, whatever
its name, and registers each entry directory through `mkModule` of
the lib, given the name of that directory as the class. caisson keeps
no list of classes: the integration that evaluates a class names it
in its declaration. `mkLibOverlays` applies `mkLibOverlay`, and
`mkPkgOverlays` applies `mkPkgOverlay`. An entry is
a directory holding a `default.nix`, a symlink to such a directory
included; anything else in a directory being read is an error, so a
stray file cannot silently vanish from a registry. A directory that
does not exist registers nothing: the reader gives the empty set. In a
flake, a directory git does not track is not in the source of the
flake, so it registers nothing too. A flake with another layout
writes the registration by hand.

`defaultDirs root` gives `modules`, `configs`, `libOverlays`, and
`pkgOverlays` as above, for the directories under `root`. A caisson
top calls
[`lib.caisson.conventions`](#conventions), which gives them with
`pkgSets` beside them.

### `pkgOverlays`, `mkPkgOverlay`, `pkgOverlaysFor`

```
mkPkgOverlay   : freeformOverlay -> pkgOverlay
pkgOverlay     : { key; imports : listOf pkgOverlay; overlay : final -> prev -> attrs; origin; project; }
pkgOverlaysFor : listOf pkgOverlay -> listOf (final -> prev -> attrs)
```

The package overlay registry, recorded as
`caisson-core.libManifest.pkgOverlays`. An entry has the lib overlay
entry's shape with a nixpkgs overlay under `overlay`: a file handed to
`mkPkgOverlay` takes the closure
`{ closure-lib, mkPkgOverlay, ... }` and returns
`{ imports ? [ ], overlay }`. An entry imports a sibling from the
registry of the composition that registered it,
`closure-lib.caisson-core.libManifest.pkgOverlays.<name>`:

```nix
# pkg-overlays/default/default.nix
{ closure-lib, ... }:
{
  imports = [ closure-lib.caisson-core.libManifest.pkgOverlays.extra ];
  overlay = final: prev: { my-project = prev.callPackage ./my-package.nix { }; };
}
```

Every registered entry carries its registry name as `key`, the file
it was read from as `origin` (null for an entry built from a
function), and `project`: null for a local registration, the
contributing project's name for an entry from `projects`, so the
local entries alone are a filter on that field. A project's entries
join under `<project>/<name>`; a key the project registered itself (a key
without a `/`) becomes `<project>/<key>` in its imports too, so an
import still meets its sibling, and a key naming another project's
entry (a key with a `/`) is kept, so two projects importing the same
entry import one entry.

`pkgOverlaysFor` turns a selection, a list of registry entries, into
the list of nixpkgs overlays a package set applies: each entry after
the entries it imports, each key once where it first occurs. One key
reached through two paths is one entry when both carry the same
origin; two entries with different origins under one key are refused.
By convention the entries named `default` (`default`,
`<project>/default`) are the default selection, as for modules; the
layer that builds package sets applies it. caisson-core applies
nothing itself.

### `mkLibOverlay`

```
mkLibOverlay : freeformOverlay -> libOverlay

freeformOverlay = path | (closure -> { imports ? listOf libOverlay
                                     ; overlay : overlayFn })
closure = { closure-lib        : lib      # the defining composition's lib, lazily bound
          ; mkLibOverlay       : freeformOverlay -> libOverlay
          ; mkModule           : string -> freeformModule -> module
          }
```

Applies the closure attrset to an overlay given as a function or a path
to it, and normalizes the result: the built `libOverlay` always carries
both keys, with `imports` defaulted to `[ ]`. Already-built overlays are
registered directly rather than wrapped.

The closure's `closure-lib` is the composed library of the composition
that registered the overlay, bound lazily. Read it inside the
`overlay` function or a function it defines. It is not available
while the overlay is being registered. An integration reaches the registry of its
composition through it (`closure-lib.caisson.modules.<class>`),
wherever it is later composed, and reads the pinned trees of that
composition as `closure-lib.caisson.dependencies.<name>`, which is
read from `closure-lib.caisson-core.libManifest.dependencies`. The `imports`
list is read during registration, so it names registry entries as
strings and never reads `closure-lib`. The closure's `mkModule` is
bound to the defining composition, so modules an overlay makes close
over the dependencies and library of the definer. A lib overlay does not add to the
registry; see [Module classes](../concepts/module-classes.md) for the
ways modules enter it.

### `mkModule`

```
mkModule : string -> freeformModule -> module

freeformModule = path | (closure -> module)
closure = { closure-lib           : lib      # the defining flake's composed lib
          ; mkModule              : freeformModule -> module   # bound to the class
          }
```

Factory for class-specific module normalizers. Given a class name, returns a normalizer that applies the closure attrset to a module given as a function or a path to it; the module takes the closure as its first arg list (`{ ... }:` when unused). Plain modules are imported/registered directly rather than wrapped. Path modules gain `_file` and a path-based dedup `key`.

The `mkModule` closure member is bound to the same class, so nested module composition stays in that class. A module imports a sibling by name through `closure-lib.caisson.modules.<class>.<name>`, the registry of the composition that registered it, and reads a pinned tree of that composition as `closure-lib.caisson.dependencies.<name>`.

### `modules`

```
modules : attrsOf (attrsOf module)    # class -> name -> module
```

The class-keyed module registry of this composition: the registrations
of the flake merged with every consumed project's entries
(`<project>/<name>`), locals winning on name conflicts. It is read
from the manifest of the library (`caisson-core.libManifest.modules`).
Integration adapters read their class from here
(`lib.caisson.modules.<class>`): every entry named `core` (`core`,
`<project>/core`) is the framework module of the class, forced into
every evaluation, and every entry named `default` is the default
default, what an evaluation gets when it passes no `moduleImports`.

### `manifest`

```
manifest : { _type : "caisson-manifest"; type : "lib";
             name ? str;
             entries : listOf { key : str; opaque : bool; };
             history : listOf event;
             dependencies : attrs; root : nullOr root;
             modules : attrsOf (attrsOf module);
             configs : attrsOf (attrsOf module);
             libOverlays : attrsOf libOverlay;
             pkgOverlays : attrsOf pkgOverlay;
             defaultEcosystemSrc : dependencies -> attrs; systems : nullOr (listOf str);
             projects : attrs;
             childless : bool; inputs : list; parent : nullOr manifest;
             ancestors : listOf manifest; nearest : attrsOf manifest;
             children : attrs }
```

The composition's self-description, injected as its final overlay.
`name` is the `name` argument, and is absent when the
composition declares none. `entries` lists the lib overlay selection
in composition order, caisson-core's forced entries first. An entry
is `opaque` when its key names no registry entry, as with an overlay
imported by value; a keyless entry gets a synthesized `keyless/<n>`
key. The lib `mkLib` returns is the full lib of a root declaration,
so `childless` is false, `parent` is null, and `ancestors`, `inputs`,
`nearest` and `children` are empty. The manifests of the core,
bootstrap and registered libs have `childless = true`, and the core
manifest lists only the `caisson-core` entries in `entries`.
`pkgSets` holds the package configs declared in the `pkgSets`
argument, each the manifest its configuration returned, with the
registered manifest as its `parent`.
`dependencies`, `root`, `defaultEcosystemSrc`, `systems`,
`projects` and `configs` are the `mkLib` arguments as given, except
that a directory reader's pin files are stated relative to the root
when the directory lies in the root's tree (`pin.dir` is kept
otherwise), and that each dependency carries `upgrade`, described
below; `libOverlays`, `modules` and `pkgOverlays` are the
registered dictionaries, so consumed projects' entries appear under
`<project>/<name>` beside
the local registrations, with a local winning a name collision. Each
records where an entry came from: a lib overlay or package overlay
entry carries `project` (null for a local registration, the project's
name for a contributed entry, `caisson-core` for the lib overlay entries
caisson-core publishes into every composition), and
`moduleProjects.<class>.<name>` holds the same for modules, beside the
module dictionary. The export selectors default to the entries whose
origin is null. An
mkLib composition self-describes: the composed library of a consumer
carries the manifest of that consumer. Checks live on the export side
only (the flake-parts integration type-checks it and projects the
exports and the `flake.modules` output from it, so an
`exported` selection can re-export a project-borne entry the same
way as a hand-registered entry); a producer validates the manifest it
publishes in its CI.

Each dependency that is an attribute set, as every pin reader returns
it, carries `upgrade`, its default updater as the `upgrades` argument
of `mkLib` declares it:

```
upgrade : { updater : str;
            args : attrsOf (str | number | bool);
            position : nullOr { file : str; line : int; }; }
```

```nix
dependencies.colmena.upgrade = {
  updater = "tag";
  args = { pattern = "^v[0-9.]+$"; };
  position = { file = "flake.nix"; line = 42; };
};
dependencies.nixpkgs.upgrade = { updater = "native"; args = { }; position = null; };
```

`args` is `{ }` where the entry leaves it out. `position` is the file
and line number of the entry in `upgrades`. An entry with no position,
as in an attribute set a function built, takes the position of the
`upgrades` attribute. A file inside a source in the Nix store is
written relative to that source, so the `flake.nix` of a flake is
`flake.nix`. A dependency that `upgrades` does not name carries
`{ updater = "native"; args = { }; position = null; }`, and a null
`position` tells that default from a declared `native`. A dependency
that a flake-parts configuration declared inside the caisson top adds
with its `dependencies` argument carries the same default. A
dependency given as a bare path or string is recorded as it is,
without `upgrade`: it has no `pin` and so no pin system whose writer
could move it, and `mkLib` refuses an `upgrades` entry that names it.

`_type = "caisson-manifest"` marks the attrset as a manifest, which
is how `manifestOf` recognizes a manifest.

`history` lists the events recorded on the way to the lib, in stage
order, and the history of each stage begins with the history of the
stage before it. The core stage records one `layer` event per
`caisson-core` entry, then the lib overlay registrations. The
bootstrap stage adds one `layer` event per entry it composes that the
core stage did not, in composition order: the selection, and a
registration replacing a `caisson-core` entry, which so comes after
the entry it replaces. The full stage adds the `modules`, `configs`
and `pkgOverlays` registrations. A layer event carries `prev` and
`result` as the stage that recorded it composed them.

```
event : { manifest : listOf { type : str; name : str; };   # [ ] for the root lib and the caisson top
          type : str;                                        # "lib", or the integration
          operation : "registry" | "layer" | "declaration";
          key : str; index : int;                            # index within its operation
          origin : { project : nullOr str; file : nullOr str; };
          prev ? attrs; result ? attrs; }                    # layer events only, lazy
```

`origin.project` is the project that registered the entry (the
composition's `name` for a local entry, `caisson-core` for its
entries) and `origin.file` the file the entry was built from, where
there is such a file; a lib overlay built from a file records it as its
`origin`. A layer event also keeps `prev` and `result` of its overlay
call `final: prev: result`: `prev` is the accumulation it received and
`result` the attrset it returned. They are the
values the lib was built from, and nothing reads them until
`definers` does.

The manifest of every configuration has a `history` too. The history
of its childless manifest is the history of its parent, then a
`declaration` event for each module its evaluator received, in that
order. The history of its full manifest is the history of the
childless manifest, then what each configuration declared inside it
adds after the history it began with, so the history of a child always
begins with the childless history of its parent. `manifest` is the name
path of the configuration, the `{ type, name }` of each manifest on the
way from the caisson top to the configuration, which gives its attribute path under `children` of the manifest of
the caisson top; a configuration evaluated per system has its system as a
segment. The key of a `declaration` event says what the module is:

- the name of the ecosystem, such as `nixos`, for the module list of
  the ecosystem, recorded as a single event, with the source and the
  file the list comes from (`nixpkgs`, `nixos/modules/module-list.nix`);
- `caisson.<class>` for the framework module of caisson, and
  `caisson.<class>.<purpose>` for each other module an integration
  adds, such as `caisson.nixos.pkgSet`;
- the registry key, such as `modules.nixos.default`, for a module
  selected from the registry, with the project that registered it;
- `configs.<integration>.<name>`, such as `configs.nixos.laptop`, for the
  configuration module taken from the registry by the configuration's
  name, with the project and the file that registered it;
- the path, for a module given as a path;
- `inline/<index>` for any other module, its position among the
  events of the evaluation, with the file the module names, where it
  names a file.

A module recorded as `inline/<index>` was given to the configuration
as a value, through `configModule` or a selection, rather than by a
name. We recommend registering such a module and selecting it by name,
so its history says where it came from.

A file inside a source in the Nix store is written relative to that
source.

A configuration reads the result of the childless evaluation of its
parent, which holds none of the configurations declared inside the
parent, so no loop between a configuration and its parent can be
written. A level that sets `unsafeCrossChildReferences` for a class in
`caisson.forChildren`, `caisson.forNearestChildren` or
`caisson.forDirectChildren` gives the configurations of that class it
applies to the result of the full evaluation of the level instead. Those configurations can read any configuration
declared inside the level. The manifest of such a configuration records the
full manifest of that level as `crossChildLevel`. It records the name
path of that level as `crossChildLevelPath`. On the manifest of any
other configuration, both fields are null. The childless manifest of a
level that sets `unsafeCrossChildReferences` for some class carries
the full manifest of the level as `crossChildFull`, and on any other
manifest that field is null. When several settings apply to a
configuration, the setting through `forDirectChildren` wins over
`forNearestChildren`, which wins over `forChildren`. Within one
container, the nearest parent that sets it wins. A loop among the
configurations it applies to is a Nix infinite recursion.

### `definers`

```
definers : manifest -> listOf str
         -> listOf { key; index; origin; value; position : nullOr { file; line; column; }; }
```

The layers that define an attribute path, in composition order: the
last is the winner and the rest are shadowed. `value` is the path's
value after that layer. `position` is where the layer binds the name,
from `unsafeGetAttrPos`, kept only when it lies within the layer's
file, so a name the layer computes (with `mapAttrs`, say) reports
none. A layer that returns `prev.x // { ... }` carries the names
already under `x` without defining them: a name counts as carried
when its binding position is the same in what the layer returned and
what it received, or, with no position on either side, its value is
equal.

```nix
definers lib.caisson-core.libManifest [ "my-project" "greet" ]
# [ { key = "default"; value = <function>; position = { file = ".../lib-overlays/default/default.nix"; line = 6; ... }; ... } ]
```

### `manifestOf`

```
manifestOf : any -> nullOr manifest
```

Finds the manifest in whatever a file returns, so that a tool reading
a flakeless caisson top needs only its `default.nix`. The value may be:

- a manifest, returned as it is;
- an attrset carrying a manifest at `caisson.manifest`;
- an evaluated configuration carrying a manifest at
  `config.caisson.manifest`;
- a composed library carrying the phase manifests (`libManifest`,
  `pkgsManifest`, `evalManifest` under `caisson-core`), or a package
  set carrying them in `pkgs.lib`. The last of them filled in is the
  manifest: `evalManifest` if set, else `pkgsManifest`, else
  `libManifest`.

A value carrying none of these returns null.

```nix
manifestOf (import ./.)   # the manifest of a flakeless caisson top
manifestOf lib            # lib.caisson-core.libManifest
```

### `libOverlays`, `pkgOverlays`

```
lib.caisson.libOverlays : attrsOf libOverlay
lib.caisson.pkgOverlays : attrsOf pkgOverlay
```

These attributes are the lib overlay registry and the package overlay
registry of the composition that built the library, keyed by registry
name. Both are read from the manifest of the library
(`caisson-core.libManifest.libOverlays` and
`caisson-core.libManifest.pkgOverlays`), which is the only place
caisson-core keeps them. Each has the name of the `mkLib` argument
that fills it.

- `libOverlays` holds the entries `mkLib` registered, the entries
  consumed projects contributed under `<project>/<name>`, and the
  `caisson-core/<name>` entries. A `libOverlayImports` selection
  refers into it.
- `pkgOverlays` holds the package overlay entries: those `mkLib`
  registered and those consumed projects contributed. A package config
  selects from it:
  `caisson.nixpkgs.overlays = [ lib.caisson.pkgOverlays.default ];`.

Both are empty in a library that no `mkLib` call built.

### `ecosystemSrc`

```
lib.caisson-core.ecosystemSrc : name -> source | null
```

`ecosystemSrc` takes an ecosystem name and returns the source the
composition supplies for exactly that name. That is the source
`defaultEcosystemSrc dependencies` selects for that name, or else the
source it pins under that name, or else null. The result is fixed by
the arguments of the `mkLib` call.

An overlay whose added names come from a source calls it on `prev`.
`prev.caisson-core.ecosystemSrc "nixpkgs-lib"` returns the nixpkgs
library source of the flake whose `mkLib` call composes the overlay,
whichever flake registered the overlay. The `nixpkgs-lib` integration
of caisson finds its source this way.

### `withManifests`

```
lib.caisson-core.withManifests :
  { pkgsManifest ? nullOr manifest; evalManifest ? nullOr manifest; } -> lib
```

Carried by every stage of a library `mkLib` builds. It rebuilds that
stage from its declaration with the given phase manifests filled in:
the same entries and the same `libManifest`, composed as a new
fixpoint, so code inside the library that reads
`final.caisson-core.pkgsManifest` sees the manifest, and `manifestOf`
returns it. Merging the attribute onto a built library would leave
those readers seeing `null`. The nixpkgs integration uses it to hand
out `pkgs.lib`, the bootstrap lib with `pkgsManifest` filled in, and a
module evaluation fills in `evalManifest` the same way. The rebuilt
library carries `withManifests` too, and a further call keeps what is
already filled in. Any other name, `libManifest` included, and any
value that is neither a manifest nor null is refused.

### `finalizeChild`

```
lib.caisson-core.finalizeChild :
  { name : str; parent : manifest; what ? str; } -> configuration -> manifest
```

A configuration learns its name and its parent from where it is
declared, so what an integration's `mkConfiguration` returns is a
function `{ name, parent }: manifest`. `finalizeChild` calls it with
the name it is declared under and the parent's childless manifest,
and requires a manifest back. It first reads the function's pattern
with `builtins.functionArgs` and requires exactly `name` and
`parent`, so anything else declared where a configuration belongs is
refused there, with a message saying what a configuration is. `what`
names the declaration in those messages. `mkLib` finalizes each
`pkgSets` entry this way, and the `caisson.<integration>.configurations`
options finalize each entry this way. They hold a deferred
configuration as an entry instead
([Deferred configurations](#deferred-configurations)).

### `mkConfiguration`

```
lib.caisson-core.mkConfiguration :
  { type     : str                                 # the name of the integration
  , evaluate : { lib, manifest } ->
               { value; outputs ? { }; children ? { }; forChildren ? { };
                 argsNeeded ? { }; discoverArgs ? { system } -> nullOr derivation; }
  , record   ? { }                                 # plain data added to the manifest
  } -> configuration
```

Builds the configuration of a module evaluation: the function of
`{ name, parent }` that `finalizeChild` calls. It is what an
integration's `mkConfiguration` is written with. Nothing is evaluated
when it is called; the manifest the configuration returns reads
`value`, `outputs` and `children` from `evaluate` when they are read.

`evaluate` performs the evaluator's call on `lib`, and returns the
evaluation result as the evaluator returned it (`value`), the integration's
references into it (`outputs`) and the finalized configurations
declared inside it, by integration and then name (`children`).
The manifest carries `argsNeeded` and `discoverArgs` from `evaluate`
as well. A configuration whose `evaluate` returns neither takes no
args, and its manifest has an empty `argsNeeded` and a `discoverArgs`
that returns null ([Deferred configurations](#deferred-configurations)).

caisson evaluates a configuration with children twice: a childless
evaluation and a full evaluation. The result of each is a manifest,
and each runs on the declaring lib rebuilt with that manifest as
`evalManifest` (`withManifests`).

- The **childless evaluation** leaves out the configurations declared
  inside the configuration. Its result has `childless = true` and no
  `children`.
- The result of the **full evaluation** is the manifest returned. It
  carries the result of the childless evaluation as
  `childlessManifest`, and children are finalized against that, so a
  child's `parent` and `nearest.<integration>` are the childless
  manifest of the configuration that declares it.

caisson evaluates a configuration with no children once.

`forChildren` is what the evaluation result gives the configurations
declared inside the configuration. It has three fields:

- `extraDefaultModuleImports`, by class a list of selections, each a
  function of a lib returning modules.
- `defaultPkgs`, which selects the package set its children run on by
  default. It is null when the configuration selects no set.
- `systems`, the systems its children are evaluated for. It is null
  when the configuration lists no systems.

They are read from the result of the childless evaluation and recorded on the
manifest as `forChildren`. A configuration declared inside inherits
the selections of its parent, extended by them. Its manifest holds
the selections added above it as `defaultModuleImports`, those from
the caisson top first, each a record `{ select; file; level; }`: `select` is
the selection, `file` the file that defines it, and `level` the name
path of the level that added it. Each level extends them in turn, so
the configurations declared inside the level that added a selection
get it, including configurations nested inside other configurations
and the evaluation results for each system.

The results of both evaluations carry `type`, `name`, `parent`, `ancestors` (the parent's
list with the parent appended), `nearest` (the parent's attrset with
the parent under its integration; a lib is not among them), `inputs`,
and the parent's `dependencies`, `root`, `systems`, `projects`,
`defaultEcosystemSrc`, `pkgSets` and registries. A `record` that names
a field `mkConfiguration` writes is refused.

An integration that evaluates a configuration per system passes
`perSystem = true`. caisson then evaluates a declared configuration
for each system its parent evaluates its children for, and finalizing
the configuration returns those evaluation results by system. In the
tree of manifests the system sits above the name:

```
flake
└── children.system
    ├── x86_64-linux                     type system
    │   └── children.nixos.hostname2     an evaluation result, with a value
    └── aarch64-linux                    type system
        └── children.nixos.hostname2     an evaluation result, with a value
```

There are as many evaluation results as there are systems its parent
evaluates its children for, also for a single system, and none where
the parent evaluates its children for no system; nothing is refused.
Each evaluation result is a manifest as described above, under the
name it is declared by, carrying its system as `system`, and its
parent is the system, a manifest of type `system`. The parent's full
manifest holds each system under `children.system`, beside the
configurations evaluated once for every system, which stay under
`children.<integration>`.

Where a configuration that is evaluated per system is declared inside
another, the system of its parent is the default. A home-manager
configuration declared inside a NixOS configuration has, by default,
an evaluation result for each evaluation result of the NixOS
configuration, for the same system. The manifest of each evaluation
result of the NixOS configuration holds that system as `systems`.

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

```
lib.caisson-core.elide : listOf path -> listOf (listOf str)
path = listOf { type : str; name : str; }
```

The naming rule. A path is the list of segments from a caisson top down to a
thing, ending in the name of the thing; a system is a segment of type
`system`. For each path, in order, `elide` returns the segments
needed to tell the thing apart from the others, as strings in path
order.

It keeps the last segment of every path, and beyond it only the
segments where paths that end in the same name fork. Among those
paths it drops the prefix they share, keeps the segment at which they
first differ, the segment nearest the caisson top that separates them, and
does the same within each branch.

```nix
elide [
  [ { type = "structural"; name = "a"; } { type = "system"; name = "x86_64-linux";  } { type = "nixos"; name = "host-1"; } ]
  [ { type = "structural"; name = "b"; } { type = "system"; name = "aarch64-linux"; } { type = "nixos"; name = "host-1"; } ]
  [ { type = "structural"; name = "a"; } { type = "system"; name = "x86_64-linux";  } { type = "nixos"; name = "host-2"; } ]
]
# [ [ "a" "host-1" ] [ "b" "host-1" ] [ "host-2" ] ]
```

A name that is alone stays bare, whatever sits above it, so the system
above a configuration evaluated for a single system drops out. A
segment is kept as its name, or as `type/name` where the branches of
that fork hold the same name under several types. How the kept
segments are written out as a name, and a clash between equal paths,
are for whoever publishes them (`caisson.integrations.publish`).

### `finalizeTop`

```
lib.caisson-core.finalizeTop : configuration -> manifest
```

Finalizes the configuration a caisson top ends with. A caisson top has no parent that
declares it under an attribute, so its name is the name the composition
declares on `mkLib`, absent when it declares none, and its parent is
the lib's manifest. An integration's `mkTopConfiguration` is this
followed by the step that turns the result into what a tool reads.

### Deferred configurations

```
lib.caisson-core.mkDeferredConfiguration :
  { type : str; class ? str; record ? attrs;
    configuration : { name, parent, args } -> manifest; }
  -> deferredConfiguration
lib.caisson-core.deferChild :
  { name : str; parent : manifest; what ? str; } -> deferredConfiguration -> entry
lib.caisson-core.mkArg : { cacheable ? bool; type ? str; description ? str; } -> arg
lib.caisson-core.isDeferred : value -> bool
lib.caisson-core.isDeferredConfiguration : value -> bool
lib.caisson-core.isArg : value -> bool
entry = record // { _type = "caisson-deferred"; name; type; class; parent;
                    finalize : { args, argsSource } -> manifest; }
```

A deferred configuration is a configuration whose evaluation waits for
args. Args are values a deployment tool supplies after the flake is
evaluated, such as the outputs of the resources a NixOps4 deployment
applies. A deferred configuration is a function of exactly
`{ name, parent, args }`, where a configuration is a function of
exactly `{ name, parent }`. The args are passed to it only through `args`.
Apart from that, it is an ordinary configuration. It is declared under
its parent, and it reads the result of the childless evaluation of
its parent, as every configuration does. Its `type` and `class` are known at flake time, so
the additions for the nearest configurations of its class connect at
it.

`mkDeferredConfiguration` makes a deferred configuration. `type` is
the name of the integration, and `class` is the module class. `record`
is plain data the entry carries, such as how the entry is published
(`exportsTo`, under
[`mkModuleConfiguration`](#frameworkmodules-mkmoduleconfiguration-ecosystemunit-inecosystem)).
`configuration` returns a manifest. It is refused unless it is a
function of exactly `{ name, parent, args }`, so neither kind of
configuration can be finalized as the other.

caisson cannot finalize a deferred configuration while it evaluates
the parent, because the parent has no args to give. The `caisson.<integration>.configurations` options hold the
entry that `deferChild` makes in its place. The entry holds the
`record`, the name, the type and the class. It holds the childless
manifest of the parent as `parent`, and the function `finalize`.
Nothing in the entry is evaluated at flake time. The parent's
`history` and `inputs` leave the entry out, and the entry passes no
registries up. `isDeferred` tells an entry from other values.
`isDeferredConfiguration` tells a deferred configuration from other
values.

`finalize { args, argsSource }` calls the deferred configuration with
its name, its parent and the args. It returns the manifest of the
configuration with `argsSource` added. `argsSource` is a function from
the path of an arg, a list of names, to a sentence saying where the
value of that arg came from. A tool with one source of values passes a
function that ignores the path, such as `_: "NixOps4"`. The manifest
never carries the values of the args. Every caller that finalizes a
deferred configuration calls `finalize`. Those callers are the
deployment tool, a tool that walks the tree of manifests ahead of
time, and caisson when it evaluates a parent that was given args.

Every manifest says which args its configuration takes in `argsNeeded`.
`argsNeeded` is an attribute set whose leaves are made by `mkArg`. It
is empty for a configuration that takes no args. `finalize` fills the
args against the `argsNeeded` of the manifest it returns. A given arg
is passed on without being evaluated. An arg the caller did not give
throws `caisson-deferred: needs <path>` when it is read, where
`<path>` is the names of the arg joined with `.`. A tool reads that
text to learn which arg an evaluation is blocked on. The evaluation
reads `argsNeeded` from its result, so the names at each level of
`argsNeeded` must not depend on the args nested under that level. Args given
as something other than an attribute set, where `argsNeeded` declares
an attribute set of args, fail with an error that names the path they
were given at. That error does not start with
`caisson-deferred: needs`, so a tool reports it as a failure, not as a
missing arg.

`cacheable` says whether a tool may keep a value it found for the arg
in a cache only its user can read. It is false unless the integration
or the user marks the arg. `type` and `description` are optional, for
a tool that checks or shows the args a user gives.

Every manifest also carries `discoverArgs`, a function of
`{ system }`. It returns a derivation whose program prints the args it
finds as JSON on its standard output, in the shape of `args`. The
program is built for and run on `system`, the system of the tool that
runs it. `discoverArgs` returns null where there is no such program,
and it returns null for every configuration whose `evaluate` gives no
`discoverArgs`. A tool reads `discoverArgs` from a finalized manifest,
so it first calls `finalize` with the args it has. A tool keeps only
the leaves marked `cacheable` in its cache.

A finalized configuration gives each of its deferred children their
part of the args it was given, by calling `finalize` on their entries.
It holds the manifests `finalize` returns under `children`. A tool that
walks the tree of manifests finds them as it finds any other child.

Each deferred configuration has a separate entry, a separate
`argsNeeded` and a separate discovery program. Deferred configurations
of several tools can therefore be declared side by side in one flake,
and each entry is finalized separately.

### `importApply`

```
importApply : freeformModule -> attrs -> module
```

Applies static arguments to a module through `_file`/`imports` wrappers while preserving wrapper metadata. Used for threading arguments through module import chains.

### `compose`, `resolve`

`compose` composes entries by key. `resolve` resolves an ecosystem
source from `explicit`, `defaults` and `dependencies`, in that order. See
[How `lib` is composed](../deep-dives/how-lib-is-composed.md) and
the documentation of caisson-core.

### `types`

- **Source:** `modules/generic/core/types.nix` in caisson, published
  by the `integrations` overlay of caisson

The option types the core module of caisson declares its options
with. caisson-core is written on builtins alone, and an option type
is built on the library of nixpkgs. So caisson adds these types to
the `caisson-core` namespace, in every library that composes an
integration of caisson, beside the manifests they type.

- `types.libOverlay`: a built library overlay. Its `check` verifies
  the structure recursively: an attrset with an `overlay` function
  and a (possibly absent) `imports` list whose entries are themselves
  valid `libOverlay`s.
- `types.pkgOverlay`: a registered package overlay, an attrset with an
  `overlay` function.
- `types.libOverlays`, `types.pkgOverlays`: the registered overlays by
  name, as a configuration exports them. The definitions are joined
  with `//`, and an entry is checked when it is read. Used by options
  that carry overlays, such as `caisson.exports.libOverlays`.
- `types.manifest`: a structural type for the caisson-core lib
  manifest (`{ dependencies, root, modules, libOverlays,
  defaultEcosystemSrc, projects, systems }`). The core module reads
  the manifest of the evaluation in progress through `caisson.manifest`, an
  option of this type, before it projects the exports and the
  `flake.modules` output.

```nix
{ lib, ... }:
{
  options.extraOverlays = lib.mkOption {
    type = lib.caisson-core.types.libOverlays;
    default = { };
  };
}
```

## The caisson namespace

The functions, registries and manifests a flake uses are under
`lib.caisson`. It holds those listed in
[Functions and registries](#functions-and-registries-under-libcaisson),
a namespace per integration target (`lib.caisson.flake-parts`,
`lib.caisson.nixos`, and so on; see
[Integration namespaces](#integration-namespaces)), and the
pkgs-dependent tooling documented at the end of this section.
caisson's registered flake modules are listed here too.

### Functions and registries under `lib.caisson`

```nix
lib = caisson.lib.caisson.mkLib {
  inherit (caisson.lib.caisson.pins.flake inputs) dependencies root;
  projects = { inherit caisson; };
  inherit (caisson.lib.caisson.conventions ./.) modules configs libOverlays;
};
```

| Group | Names under `lib.caisson` |
| --- | --- |
| composing | `mkLib`, `pins`, `conventions`, `callFlake`, `callConsumerFlake`, `realizeInputs` |
| making and reading entries | `mkModule`, `mkModules`, `mkLibOverlay`, `mkLibOverlays`, `mkPkgOverlay`, `mkPkgOverlays`, `importApply` |
| registries | `modules`, `configs`, `libOverlays`, `pkgOverlays`, `pkgOverlaysFor` |
| manifests | `libManifest`, `pkgsManifest`, `evalManifest`, `manifestOf` |
| for an integration written outside caisson | `finalizeTop`, `elide`, `ecosystemSrc` |

- `pins`, `conventions`, `callFlake`, `callConsumerFlake`, and
  `realizeInputs` are defined in caisson and documented below.
- `modules`, `configs`, `libOverlays` and `pkgOverlays` are read from
  the manifest of the library (`lib.caisson-core.libManifest`). They
  are empty in a library that no `mkLib` built.
- Every other name is the value of the same name under
  `lib.caisson-core` in the same library, documented in
  [The caisson-core namespace](#the-caisson-core-namespace).
  caisson-core is the library caisson is built from.
- Several arguments of `mkLib` are functions of a library that is
  still being built. In the `mkLib` of caisson-core, `libOverlays` and
  `libOverlayImports` receive a library that holds only the
  caisson-core names. `lib.caisson.mkLib` adds the names above, under
  `lib.caisson`, to the library each of those functions receives.

### Overlay imports

An entry of `libOverlays` or `pkgOverlays` states what it imports as
names or as entries, and both registries treat them the same way.

- A name is looked up in the registry of the flake that registers the
  importer. `imports = [ "base" ];` imports an entry of the same
  flake, and `imports = [ "caisson/nixpkgs-lib" ];` imports an entry
  of a consumed project.
- When a project is consumed, its entries become `<project>/<name>`,
  and the names in their imports are renamed the same way. An entry
  that imports another entry of its project is therefore composed
  once.
- Registering under a name replaces that entry for everything that
  imports it.
- Two entries built from different files under one key are refused.

### `pins`

```
lib.caisson.pins.flake        : inputs -> { dependencies; root; }
lib.caisson.pins.flake-compat : path -> { dependencies; }
lib.caisson.pins.npins        : path -> { dependencies; }
lib.caisson.pins.gitRoot      : path -> root
```

`pins` holds a reader per pin system. Each reads the files of its pin
system into `dependencies`: the pinned source trees, each as its pin system
hands it over (a flake input keeps its outputs), with `pin`, the
record of how it is pinned.

- `pin.system` is `"flake"` from either flake reader and `"npins"`
  from `pins.npins`. It says which tool moves the source.
- `pin.files` is `{ refs; revisions; }`: the file that holds the ref
  and the file that holds the revision, relative to `pin.dir` when
  present and to the root of the flake otherwise.
- `pin.dir` is the directory holding the pin files, for a reader given
  a directory.
- `pin.url` is the ref as the pin files write it.
- `pin.rev`, `pin.narHash` and `pin.lastModified` identify the source
  tree, where the pin system records them.
- `pin.follows` is, for a flake input declared as a `follows`, the
  path of input names it follows. Its source tree is that of the input
  it lands on.
- `pin.overridden` is set by `pins.flake` alone. It is true when an
  `--override-input` replaced the input, in which case `pin.url`
  describes the lock and not the source tree.

`pins.flake inputs` reads the inputs Nix's flake evaluator resolved for
the flake being evaluated, the `inputs` its `outputs` receives, and
returns the `root` from `self`.

`pins.flake-compat ./dir` resolves the `flake.lock` beside a
`flake.nix` in that directory the way flake-compat does, stopping
before the flake's `outputs`. Nix's flake evaluator does not see that
pair of files, so no `--override-input` applies to it and it has no
root. It stays valid under read-only evaluation (`nix flake check
--no-build`). A flake-parts partition takes the inputs of its
lockfile'd subflake from this reader.

`pins.npins ./npins` reads `sources.json` format 8 and fetches each
pin as npins' generated `default.nix` does. It refuses Container
pins, which need nixpkgs.

A root is `{ outPath; dirty; rev; shortRev; dirtyRev; dirtyShortRev;
lastModified; lastModifiedDate; narHash; }`. It identifies the source
tree being built, with the source-info fields a flake's `self` has,
each null where the reader has no value for it. The names are fixed
and the values lazy, since inside a flake's `outputs` asking which
attributes `self` has forces the outputs being computed. The names of
a flake input's `pin` are fixed for the same reason, and `pin.url` and
`pin.follows` are null where they do not apply. A flakeless caisson top in a
git working tree reads its root with `pins.gitRoot ./.` under an
impure evaluation. The result has the revision of a clean working
tree, or `dirty = true` with `dirtyRev` for a dirty working tree.

```nix
# flake.nix outputs
inherit (caisson.lib.caisson.pins.flake inputs) dependencies root;

# test-only pins beside the pins of the flake
inherit (lib.caisson.pins.flake-compat ./tests/dependencies) dependencies;

# a flakeless caisson top pinned with npins
inherit (lib.caisson.pins.npins ./npins) dependencies;
root = lib.caisson.pins.gitRoot ./.;
```

### `conventions`

```
conventions : path -> { modules; configs; libOverlays; pkgOverlays; pkgSets; }
```

`conventions root` returns the arguments of `mkLib` that the layout
settles for the tree under `root`. Each value is the function that a
`mkLib` call site would otherwise write by hand:

| Name | Value |
| --- | --- |
| `modules` | `lib: lib.caisson-core.mkModules (root + "/modules")` |
| `configs` | `lib: lib.caisson-core.mkModules (root + "/configs")` |
| `libOverlays` | `lib: lib.caisson-core.mkLibOverlays (root + "/lib-overlays")` |
| `pkgOverlays` | `lib: lib.caisson-core.mkPkgOverlays (root + "/pkg-overlays")` |
| `pkgSets` | `lib: lib.caisson.nixpkgs.mkConfigurations { }` |

`pkgSets` declares a package config for each configuration registered
in `configs/nixpkgs`. Where that directory registers nothing, it
returns the empty set, and `mkLib` declares the package config
`default`, `lib.caisson.nixpkgs.mkConfiguration { }`.

The root is any directory, whatever pins it: a flake, a `default.nix`
reading `pins.npins`, or a plain path. `conventions` takes no lib, so
it is called at the `mkLib` call site, before any library exists,
from the library `mkLib` is called from. The `mkLib` call inherits
the ones it uses; in a flake:

```nix
lib = caisson.lib.caisson.mkLib {
  inherit (caisson.lib.caisson.pins.flake inputs) dependencies root;
  name = "my-flake";
  projects = { inherit caisson; };
  inherit (caisson.lib.caisson.conventions ./.) modules configs libOverlays pkgSets;
};
```

The arguments that the layout does not settle stay in the `mkLib`
call: `dependencies` and `root` from a pin reader, and `name`,
`systems`, `defaultEcosystemSrc`, `upgrades`, and the selections.
`projects` names the dependencies that are caisson projects, which
only evaluating each dependency would show.

Each function takes its reader from the lib `mkLib` hands it, as the
hand-written form does. Every name is present whatever the root
holds, and one whose directory does not exist registers nothing. To
register more, bind the result in a `let` and append to the function
it gives:

```nix
let
  conventions = caisson.lib.caisson.conventions ./.;
in
caisson.lib.caisson.mkLib {
  # …
  inherit (conventions) modules configs pkgSets;
  libOverlays = lib: conventions.libOverlays lib // {
    extra = lib.caisson.mkLibOverlay ./some/path;
  };
}
```

### `callFlake`, `callConsumerFlake`

```
lib.caisson.callFlake : { src, inputs, sourceInfo ? { } } -> flakeOutputs

lib.caisson.callConsumerFlake :
  { path       : path | string   # directory containing flake.nix
  , pool       ? { } : attrs     # inputs resolvable by name
  , overrides  ? { } : attrs     # highest-precedence injections
  , sourceInfo ? { } : attrs     # extra self attrs (lastModified, rev, ...)
  } -> flakeOutputs              # self: inputs, outputs, outPath, _type
```

`callFlake` applies the outputs function of a flake to inputs given as
values and fetches nothing. The flake-parts integration instantiates
flake-parts with it.

`callConsumerFlake` evaluates a consumer-style flake from source with
inputs supplied by hand, which is how a flake checks the flakes under
its `tests/`. The declared inputs of that flake resolve by name:
`overrides` first, then `follows` chains through the other resolved
inputs, then `pool`. An input that does not resolve throws an error
naming it. `callFlake` handles the `self` fixpoint and its
decoration, and the eval-weight harness uses it too. Nothing is
fetched: locks are not read, and `sourceInfo` attributes appear only
if supplied. See [Testing](../testing.md).

### `realizeInputs`

```
lib.caisson.realizeInputs : inputs -> { "<name>/<name>/…" = storePath; }
```

`realizeInputs` takes flake inputs that Nix has already resolved. It
makes sure that each input is present in the Nix store, and it returns
the store path of each input. It does the same for the inputs of each
input, and for the inputs of those, to any depth. "Realize" is the
word Nix uses for making sure a store path is present, as in
`nix-store --realise`.

The name of each input in the result is the list of input names that
leads to it, joined with `/`. That is the form of name that the Nix
flag `--override-input` takes:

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

When two inputs both follow a third input, the third input appears in
the result twice, once under each name that leads to it. The function
leaves out `self`. An input that is a plain source tree has no inputs,
and neither has a store path that the caller writes directly as a
value.

**The problem the function solves.** Some tools evaluate a flake from
inside a Nix build. nix-unit does this when it runs as a flake check.
The check is a derivation. The builder of that derivation runs
nix-unit, and nix-unit evaluates the flake that holds the tests.

Nix runs every builder in a sandbox. Inside the sandbox, the builder
can see a path in the Nix store only when the derivation names that
path as a dependency. The rest of the store is hidden from the
builder. The builder also has no network access.

So when nix-unit evaluates the flake and the evaluation needs a flake
input, the evaluation fails. Nix looks for the input in the store and
does not see it, because the derivation did not name it. Nix then
tries to download the input and cannot, because the builder has no
network access. The check fails with the message `unable to download`.

The lock file of the flake does not change this. The lock file tells
Nix which revision of the input to use. It does not put a copy of that
revision where the builder can see it.

**How the problem is solved by hand.** nix-unit accepts the flag
`--override-input <name> <store path>` for each input. The flag
tells nix-unit to read the input from that store path
and not to fetch it. The store path is also written in the command
that the builder runs, so the derivation names the store path as a
dependency, and the builder can see it. The flake-parts module of
nix-unit writes these flags from the option `nix-unit.inputs`, which
is an attribute set of names and store paths.

The inputs of an input need the same flag. Suppose a test composes
caisson as a project. To do that, nix-unit has to evaluate the caisson
flake. The caisson flake has inputs too, and caisson-core is one of
them. Nix looks for caisson-core, does not see it, and the check fails
in the way described above. The flag for an input of an input names
both of them: `--override-input caisson/caisson-core <store path>`.

Writing these flags by hand means copying the list of inputs out of
the lock file of the caisson flake, and keeping that copy up to date.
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

The cost is large when one input exists to gather many others. The
unit test flake of caisson has an input of that kind, `deps`, which
pins everything any caisson test uses. Given all the inputs of that
test flake, the function fetches 24 sources where the unit tests read
6. In that case, give the function only the inputs that the tests
evaluate as flakes, and list the other inputs directly:

```nix
nix-unit.inputs = inputs // lib.caisson.realizeInputs { inherit (inputs) caisson; };
```

An input that the test flake declares with `flake = false` has no
inputs as far as the test flake is concerned. Give the function such
an input as a source tree, and not as an evaluated flake, or the
result will name inputs under it that nix-unit reports as matching
nothing. See also [Testing](../testing.md#unit-tests).

### `modules.<class>."caisson/core"`, `modules.flake."caisson/default"`

- **Source:** `modules/generic/core/` (the core module; `caisson.*`
  options under `caisson/`), `modules/structural/core`,
  `modules/nixos/core` and `modules/homeManager/core` (symlinks to
  it), `modules/flake/core/` (imports it and adds the flake
  mechanics), `modules/flake/default/`

caisson's core module, the `caisson.*` options every evaluation
carries (the manifest, the registry selectors, `caisson.exports`),
registered as `core` in the class-free `generic` class and in every
class whose integration forces it (`flake`, `structural`), and
exported so a consumer's composition carries `caisson/core` there.

The registry selectors, `caisson.libOverlays.exported`,
`caisson.modules.<class>.exported` and `caisson.pkgOverlays.exported`,
each choose what of a
registry leaves the project, and each defaults to the entries the
project registers itself. An entry a consumed project contributed
(`<project>/<name>`), or an entry caisson-core publishes into every
composition, leaves only when a selector names it: a project
republishes an upstream's entries only on purpose, and a consumer
takes them from that upstream through its `projects`. The exported
entries are in the manifest. The
outputs are `modules` (and `flakeModules`) and `overlays`.
`caisson.flakeOutputs.modules` selects which exported
modules the `modules` output holds. `overlays` holds the exported
package overlays as plain nixpkgs overlays. The exported lib overlays
have no output.
`caisson/default` for the `flake` class is caisson's contribution to
the default default: it imports `caisson/nixpkgs` below.

### `modules.nixos."caisson/default"`, `modules.homeManager."caisson/nixos-parent"`

- **Source:** `modules/nixos/default/`,
  `modules/homeManager/nixos-parent/`

These modules are what a NixOS configuration gives the home-manager
configurations declared inside it.

home-manager has a NixOS module that embeds home-manager
configurations in a NixOS configuration. For each home-manager
configuration, that module sets a few options of the home-manager
configuration from the NixOS configuration.
caisson does not use that NixOS module. A home-manager configuration
declared inside a NixOS configuration is a caisson configuration, and
it gets the same settings from the home-manager module
`caisson/nixos-parent`.

`caisson/default` is the `default` NixOS module caisson registers. A
NixOS configuration imports every registered module named `default`
unless it passes `moduleImports`. This module sets
`caisson.forChildren.extraDefaultModuleImports.homeManager`, which adds
`caisson/nixos-parent` to the modules that the home-manager
configurations declared inside the NixOS configuration import by
default. It also imports
[`caisson/home-manager-activation`](#modulesnixoscaissonhome-manager-activation),
which activates those home-manager configurations when the system of
the NixOS configuration is activated.

`caisson/default` also imports `caisson/activation-marker`, described
under
[drift detection](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift).
With it, a home-manager configuration prints a warning when it is
activated on a system other than the system it was built for.

`caisson/default` also imports
[`caisson/hjem-activation`](#modulesnixoscaissonhjem-activation), which
activates the hjem configurations declared inside the NixOS
configuration, and adds
the hjem module
[`caisson/nixos-parent`](#moduleshjemcaissonnixos-parent) to the modules
those configurations import by default.

`caisson/default` also defines `networking.hostName` as the name the
NixOS configuration is declared under, at `mkDefault` priority. So the
NixOS configuration declared as `nas-1` sets the host name `nas-1`,
and a host name that its modules set replaces it. A NixOS
configuration with no name keeps NixOS's default. So does a NixOS
configuration evaluated without NixOS's networking module, as the
minimal NixOS evaluator does.

`caisson/nixos-parent` sets these options of the home-manager
configuration:

| Option of the home-manager configuration | Value |
| --- | --- |
| `home.homeDirectory` | `users.users.<user>.home` of the NixOS configuration, when the NixOS configuration declares that account |
| `home.uid` | `users.users.<user>.uid` of the NixOS configuration, when the NixOS configuration declares that account and its `uid` is set |
| `nix.enable` | `nix.enable` of the NixOS configuration |
| `nix.package` | `nix.package` of the NixOS configuration, when the NixOS configuration has Nix enabled |
| `submoduleSupport.enable` | `true`, which home-manager reads to tell that a NixOS configuration activates the home-manager configuration |
| `submoduleSupport.externalPackageInstall` | [`caisson.useUserPackages`](./options.md#caissonuseuserpackages) of the home-manager configuration, `false` by default |
| `home.packages` | home-manager's command-line program, when the home-manager configuration sets `programs.home-manager.enable` |

`<user>` is `home.username` of the home-manager configuration.

A NixOS configuration whose user is managed by systemd-homed has no
entry for that user in `users.users`. For such a home-manager configuration,
`nixos-parent` leaves `home.homeDirectory` and `home.uid` alone, and
the home-manager configuration sets its home directory itself.

home-manager leaves its command-line program out of a home-manager
configuration that has `submoduleSupport.enable` set. `nixos-parent` puts it back, because
the program is how the user runs `home-manager switch`.

A NixOS configuration or a home-manager configuration can take
`nixos-parent` out:

- A NixOS configuration that passes `moduleImports` selects its
  modules itself. It does not import `caisson/default`, and then no
  home-manager configuration inside it gets `nixos-parent` from
  caisson.
- A home-manager configuration that passes `moduleImports` selects
  its modules itself, and then that home-manager configuration does
  not get `nixos-parent`.

Each can keep it while selecting its other modules. The NixOS
configuration lists `caisson/default`, which is a NixOS module, in its
selection. The home-manager configuration lists
`caisson/nixos-parent`, which is a home-manager module, in its
selection.

`nixos-parent` reads the NixOS configuration through the manifest of
the home-manager configuration, so only a home-manager configuration with
a NixOS configuration above it can import it.

In a NixOS evaluation whose library is not a caisson composition,
`caisson/default` defines nothing, as the core module declares
nothing there.

### `modules.nixos."caisson/home-manager-activation"`

- **Source:** `modules/nixos/home-manager-activation/`

The NixOS module with which a NixOS configuration activates the
home-manager configurations declared inside it. `caisson/default` for the `nixos`
class imports it, so a NixOS configuration has it unless it passes
`moduleImports`.

Activating a home-manager configuration means running the `activate`
script of its activation package as the user of the home-manager
configuration. The script links the files of the home-manager
configuration into the home directory and installs its packages. This
module writes a systemd unit for each home-manager configuration, so
that a switch to a new generation of the NixOS configuration also
applies its home-manager configurations. caisson does not use home-manager's NixOS
module for this.

**Which home-manager configurations.** The module activates the
home-manager configurations that the NixOS configuration passes up.
Those are the home-manager configurations declared inside it, also
through a structural configuration, that its
`caisson.home-manager.exported` selector selects. The module leaves
out:

- A home-manager configuration declared inside a NixOS configuration
  that is itself inside this NixOS configuration. The inner NixOS
  configuration activates that home-manager configuration.
- A home-manager configuration evaluated for a system other than the
  system this NixOS configuration is evaluated for.

**The account of the user.** The module expects the NixOS configuration to declare
the account of the user of each home-manager configuration in
`users.users`. A home-manager configuration whose user has no account
there is refused, with an assertion that names the home-manager
configuration and the user. Such a home-manager configuration is
usually a mistake: a misspelled user name, or a home-manager
configuration declared inside the wrong NixOS configuration.

Some accounts are provided by something other than `users.users`. An
account that systemd-homed manages is one. systemd-homed keeps the
record of it, the NixOS configuration must not declare it a second time, and its
home directory is mounted only at login. The option
[`caisson.home-manager.activation.usersDeclaredElsewhere`](./options.md#caissonhome-manageractivationusersdeclaredelsewhere)
lists the users that have such an account. The
home-manager configuration of a listed user is not refused.

**Which unit.** The unit depends on what provides the account of the
user.

| | Account in `users.users` | User listed as declared elsewhere |
| --- | --- | --- |
| Unit | system unit `home-manager-<user>` | user unit `home-manager-<user>` |
| Runs | during boot, as that user, before users can log in | when the service manager of that user starts, at login |
| Restricted by | `User=<user>` | `ConditionUser=<user>` |
| Waits for | the home directory, and the Nix daemon socket | the home directory |

`<user>` is `home.username` of the home-manager configuration.

The system unit is the unit home-manager's NixOS module writes.

**The profile of the home-manager configuration.** Both units run
`activate` with no driver version. home-manager calls that the legacy
behavior: the script also updates the home-manager profile of the
user. The user can then run `home-manager switch` and `home-manager
generations` on the same profile. home-manager's NixOS module passes `--driver-version 1`,
which leaves the profile alone.

**The packages of the home-manager configuration.** By default the
`activate` script also installs the packages of the home-manager
configuration, `home.path`, into `~/.nix-profile`. A home-manager
configuration that sets
[`caisson.useUserPackages`](./options.md#caissonuseuserpackages)
leaves its packages to the NixOS configuration. The module then installs
`home.path` in `/etc/profiles/per-user/<user>`, which NixOS builds as
part of the system:

| | Account in `users.users` | User listed as declared elsewhere |
| --- | --- | --- |
| How | `home.path` is added to `users.users.<user>.packages`, as home-manager's NixOS module does with `home-manager.useUserPackages` | the module builds `/etc/profiles/per-user/<user>` from `home.path`, as NixOS builds it from `users.users.<user>.packages` |

The module also adds `/etc/profile.d` to `environment.pathsToLink`, so
the profile holds the file with the session variables of the
home-manager configuration. A system-manager configuration refuses a
home-manager configuration that sets the option. The module reads where
the profile is and what it holds from the profile adapter of the
home-manager configuration, `activation.profileAdapter` on its
manifest, which `topside profiles` prints too.

**Two home-manager configurations for one user.** A NixOS configuration that would
activate two home-manager configurations with the same
`home.username` fails an assertion. The message names the user and
both home-manager configurations. Give one of the home-manager
configurations a different `home.username`, or leave one out with
`caisson.home-manager.exported`.

**Where the module defines nothing.** The module reads the
home-manager configurations from the full evaluation of the NixOS
configuration, so it defines nothing in the childless evaluation. It
also defines nothing in a NixOS evaluation result that declares no
systemd options. The nixos-minimal integration produces such an
evaluation result, and a system built from it cannot run units.

### `modules.nixos."caisson/hjem-activation"`

- **Source:** `modules/nixos/hjem-activation/`

The NixOS module with which a NixOS configuration activates the hjem
configurations declared inside it. `caisson/default` for the `nixos` class imports it,
so a NixOS configuration has it unless it passes `moduleImports`.

Activating a hjem configuration means applying its manifest with
hjem's CLI. The CLI links the files of the user and removes the files of
the previous generation, whose manifest the system keeps in
`/var/lib/hjem/manifest-<user>.json`. The module writes the units that
hjem's NixOS module writes, under the same names:

| Unit | Runs |
| --- | --- |
| `hjem-prepare` | creates `/var/lib/hjem` |
| `hjem-activate@<user>` | as the user, links the files of the new manifest |
| `hjem-reload@<user>` | as the user, reloads the systemd user units that the change touched, when the service manager of the user is running |
| `hjem-update-state@<user>` | stores the new manifest in `/var/lib/hjem` |
| `hjem-cleanup` | removes the stored manifests of users that the new generation does not activate |

The target `hjem` requires them all, and starts at boot and at a
switch to a new generation of the NixOS configuration. Each instance runs the CLI of the
hjem configuration of its user. The units link with hjem's CLI and
back up a file they replace under the prefix `.backup-`. hjem's NixOS
options for another linker, for `systemd-tmpfiles` and for
`clobberByDefault` have no counterpart here; a configuration sets
`clobberFiles` itself.

The module also adds the `packages` of each user to
`users.users.<user>.packages`, and keeps the `extraDependencies` of each
user in the closure of the system.

**Which configurations.** The hjem configurations that the NixOS
configuration passes up and that are enabled, leaving out those
declared inside a NixOS configuration that is itself inside this
NixOS configuration, and those evaluated for another system. A NixOS
configuration that would activate
two hjem configurations with the same `user` fails an assertion naming
the user. A hjem configuration whose user has no enabled account in
`users.users` of the NixOS configuration fails an assertion naming the
hjem configuration and the user, whichever modules the hjem
configuration selects.

The module defines nothing in the childless evaluation, and nothing in
a NixOS evaluation result that declares no systemd options, such as an
evaluation result of the nixos-minimal integration.

### `modules.hjem."caisson/nixos-parent"`

- **Source:** `modules/hjem/nixos-parent/`

The hjem module that a NixOS configuration adds to the modules that the
hjem configurations declared inside it import by default, through
`caisson/default`. It sets `directory` to `users.users.<user>.home` of
the NixOS configuration, at `mkDefault` priority. When the NixOS
configuration has no account for the user, reading `directory` fails
with a message naming the user, and
[`caisson/hjem-activation`](#modulesnixoscaissonhjem-activation)
refuses the hjem configuration.

A hjem configuration that passes `moduleImports` gets this module only
if its list names it. The module reads the NixOS configuration through the manifest
of the configuration, so only a hjem configuration with a NixOS
configuration above it can import it.

### Drift detection: `caisson/activation-marker`, `modules.homeManager."caisson/activation-drift"`

- **Source:** `modules/nixos/activation-marker/` (registered also for
  `darwin` and `systemManager`), `modules/homeManager/activation-marker/`,
  `modules/hjem/activation-marker/`,
  `modules/homeManager/activation-drift/`, and `activatingAncestorOf`,
  `markerOf`, `checksMarkerOf` and `driftCheckOf` in
  `lib-overlays/integrations/default.nix`

A configuration with an activation, declared inside another
configuration with an activation, warns when it is activated by hand
after being built for a different version of the configuration above
it. A home-manager configuration inside a NixOS configuration is the
common case.

The NixOS configuration activates the home-manager configurations
declared inside it. The user can also activate such a home-manager
configuration by hand, with `home-manager switch`, which builds the
home-manager configuration from the source the user has checked out.
In that source, the NixOS configuration can differ from the version
that is applied. This happens when the user changed the NixOS
configuration and has not switched to it yet, or when the checkout is
older than the applied version. A home-manager configuration reads
settings of its NixOS configuration, so it was then built for a
version of the NixOS configuration other than the version that is
applied.

**Which configurations.** An integration whose configurations are
activated passes `activation` to `mkModuleConfiguration`, and the
manifest records it. It names two things, each computed from a
manifest: the identity of a configuration and the path of its marker.

| Integration | Identity | Marker |
| --- | --- | --- |
| `nixos`, `darwin`, `system-manager` | the system, `toplevel` | `/etc/caisson/marker.json` |
| `home-manager` | the activation package | `$HOME/.local/state/caisson/markers/home-manager-<name>.json` |
| `hjem` | the manifest file | `.local/state/caisson/markers/hjem-<name>.json` in the directory of the user |
| `nvf`, `nixvim` | the Neovim | beside its profile; nothing is declared inside one to read it |

A marker of a user is named by `$HOME` and not by `$XDG_STATE_HOME`,
because a system unit and a shell of the user may see
`$XDG_STATE_HOME` differently, and both must find the same file.

The identity is computed from the result of the childless evaluation,
which leaves out the configurations declared inside. A change to a
home-manager configuration leaves the identity of its NixOS
configuration the same, and a change to anything else about the NixOS
configuration changes it.

Every configuration with an activation checks the nearest
configuration above it that has one. A NixOS, nix-darwin or
system-manager configuration is the exception. Its system is applied
on the computer that runs it, so such a configuration declared inside
another, such as an image, checks nothing above it.

**The marker.** The `default` module of each of these classes imports
its `caisson/activation-marker`. When a configuration declared inside
checks it, the activation writes the SHA-256 digest of the store path
of the identity into the marker, as `{ "identity": "<digest>" }`.
Computing the store path forces the result of the childless evaluation
and builds nothing, and the digest names no store path, so the marker
depends on nothing and cannot be read as a path. A NixOS, nix-darwin
or system-manager configuration writes it with
`environment.etc`, a home-manager configuration with an activation
step after its files are linked, and a hjem configuration adds it to
its files. The marker is
not written in the childless evaluation, or in a NixOS evaluation
result without `environment.etc`, which the nixos-minimal integration
can produce.

**The check.** `driftCheckOf` is the shell text of the check. It
compares the marker of the configuration above with the digest of the
identity of that configuration as this configuration was built for it, computed
from the same result of the childless evaluation through the manifest. It prints a
warning to standard error when they differ, or when the marker does
not exist, and does not stop the activation. A home-manager
configuration runs it from the home-manager module
`caisson/activation-drift`, which the home-manager `default` module
imports, as an activation step before `writeBoundary`. The option
[`caisson.drift.warn`](./options.md#caissondriftwarn) of the
home-manager configuration removes the step.

**Profiles a switch sets.** The identity of a NixOS configuration
leaves out the home-manager configurations inside it. A NixOS
configuration that installs the
packages of a home-manager configuration with
[`caisson.useUserPackages`](./options.md#caissonuseuserpackages) writes
one more field into its marker, `profiles`. For each such home-manager
configuration, under the name of its marker file, it holds the digest
of the `home.path` that the NixOS configuration installed:
`{ "identity": "<digest>", "profiles": { "home-manager-<name>.json": { "packages": "<digest>" } } }`.
`lib.caisson.integrations.profilesSetBySystemConfiguration` reads these digests from
the profile adapter of the home-manager configuration. The check of
that home-manager configuration also compares the digest with the
`home.path` of the home-manager configuration, and prints a warning
when they differ. A `home-manager switch` of a version other than the
version that the NixOS configuration installed then says that the
packages are those the NixOS configuration installed. A NixOS
configuration without such a home-manager configuration writes the
marker with `identity` alone.

**When the configuration above activates it.** The marker then already
belongs to the generation being activated, so the two are equal, and
the check prints nothing.

**Cost.** Computing the identity forces the childless evaluation of
the configuration above, a second evaluation without what is declared
inside it. A configuration with nothing declared inside it that checks
it writes no marker, and does not pay for the second evaluation.

### `modules.darwin."caisson/default"`

- **Source:** `modules/darwin/default/`, `modules/homeManager/darwin-parent/`,
  `modules/hjem/darwin-parent/`, `modules/darwin/home-manager-activation/`,
  `modules/darwin/hjem-activation/`

`caisson/default` is the `default` darwin module caisson registers. A
darwin configuration imports every registered module named `default`
unless it passes `moduleImports`. It holds the modules a nix-darwin
configuration needs for the home-manager configurations and the hjem
configurations declared inside it.

It adds the home-manager module `caisson/darwin-parent` to the modules
that the home-manager configurations inside the nix-darwin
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
reading `home.homeDirectory` of the home-manager configuration or
`directory` of the hjem configuration fails with a message that says
which of the two the nix-darwin configuration is missing. The hjem module also refuses such a user with an assertion,
which covers a hjem configuration that sets `directory` itself. An
account without `uid` is accepted, and `home.uid` of the home-manager
configuration stays unset, as with home-manager's nix-darwin module.

#### `modules.darwin."caisson/home-manager-activation"`

The darwin module with which a nix-darwin configuration activates the
home-manager configurations declared inside it. `caisson/default`
imports it. A step of its `postActivation` script runs the `activate`
script of each home-manager configuration as its user, through
`launchctl asuser` and `sudo`, as home-manager's nix-darwin module
does, so `darwin-rebuild switch` applies the home-manager
configurations. A home-manager configuration whose user has no account
in `users.users` is refused with an assertion, and so is a
home-manager configuration whose user's account sets no `home`, which
matters for a home-manager configuration that sets
`home.homeDirectory` itself. Two home-manager configurations for one
user are refused as well.

The step runs `activate` with no driver version, as caisson's NixOS
activation does. The script then also updates the home-manager profile
of the user, so the user can run `home-manager switch` on the same
profile. home-manager's nix-darwin module passes `--driver-version 1`,
which leaves the profile alone.

#### `modules.darwin."caisson/hjem-activation"`

The darwin module with which a nix-darwin configuration applies the
hjem configurations declared inside it. `caisson/default` imports it. It writes the two
launchd agents of hjem's nix-darwin module, with the same labels and
scripts:

| Agent | Runs |
| --- | --- |
| `org.hjem.activate` | at login and when the system is activated, as the user: applies the manifest of the user, with the state in `~/Library/Application Support/Hjem` |
| `org.nix.link-nix-apps` | the same: links the applications of the packages of the user into `~/Applications/Nix User Apps` |

Each agent exits for a user that no hjem configuration of the
nix-darwin configuration names, and runs the CLI of the hjem configuration of the user it runs
for. The module also adds each user's `packages` to
`users.users.<user>.packages`, and lists each user's
`extraDependencies` in `/etc/hjem/extra-dependencies`, which keeps them
in the system. A hjem configuration whose user has no account in
`users.users` of the nix-darwin configuration, or an account without a
home directory, fails an assertion naming the hjem configuration and
the user.

The module differs from hjem's nix-darwin module in where it declares
the agents and in how it applies the files at an activation:

- It declares the agents in `launchd.agents`. nix-darwin installs those
  in `/Library/LaunchAgents`, where launchd loads them for every user
  who logs in. hjem's nix-darwin module declares them in
  `launchd.user.agents`, which nix-darwin installs for
  `system.primaryUser` alone, and it requires the nix-darwin
  configuration to set `system.primaryUser`.
- It applies the files of each hjem user who is logged in from
  `postActivation`, which nix-darwin runs after it installs the agents
  of the new generation. nix-darwin loads the agents of
  `/Library/LaunchAgents` as root, which loads them into no session, so
  a user who is logged in when the system is activated has the agents
  of the generation that was current at the login, or none. For each
  such user, the step removes the agents from the session, runs the
  program of each agent of the new generation as the user, so the files
  are applied before the activation returns, and loads the agents of
  the new generation into the session. A user who is not logged in gets
  the agents at the next login. hjem's nix-darwin module restarts the
  activation agent from an activation step that nix-darwin does not
  run, and the applications agent from a step that runs before the
  agents are installed.

### Profiles: `caisson/profile-activation`

- **Source:** `modules/nixos/profile-activation/` (registered also for
  `systemManager`), `modules/darwin/profile-activation/`,
  `modules/homeManager/profile-activation/`,
  `modules/hjem/profile-activation/`, and `profileOf`,
  `profileShimsOf`, `profilesActivatedBy` and `profileChoicesOf` in
  `lib-overlays/integrations/default.nix`

An nvf or nixvim configuration is a program a person runs. It relates
to the configuration it is declared inside as a home-manager
configuration relates to the NixOS configuration it is declared
inside: it has a separate activation,
which the configuration above runs each time it is activated itself.

**The profile.** The configuration has the outputs `activationPackage`
and `profile`. `activate` checks for
[drift](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift)
against the nearest configuration above with an activation, and points
a Nix profile at the Neovim with `nix-env --profile`. That also makes
the profile a garbage-collector root. When the profile already points
at the Neovim, `activate` changes nothing, so activating the same
generation again adds no generation. The profile keeps its generations,
so it can be rolled back with `nix-env --profile <path> --rollback`.

| Declared inside | Profile | Activated by |
| --- | --- | --- |
| a NixOS or system-manager configuration | `/nix/var/nix/profiles/caisson/<kind>/<name>` | the unit `caisson-profile-<kind>-<name>`, as root, wanted by `multi-user.target` |
| a nix-darwin configuration | the same | a step of `postActivation`, as root |
| a home-manager configuration | `$HOME/.local/state/caisson/profiles/<kind>/<name>` | a step of the activation of the home-manager configuration, after its files are linked |
| a hjem configuration inside a NixOS configuration | the same | the unit `caisson-profile-<user>-<kind>-<name>` of the NixOS configuration, as the user, after `hjem-activate@<user>`, wanted by `hjem.target` and part of it |
| a hjem configuration inside a system-manager configuration | the same | the unit `hjem-activate@<user>` of the system-manager configuration, as the user, after it applies the files of the user |
| a hjem configuration inside a nix-darwin configuration | the same | a step of `postActivation`, as the user, after the hjem agents are restarted |
| a hjem configuration with no NixOS, nix-darwin or system-manager configuration above it, on Linux | the same | the systemd user service `caisson-profiles` in the files of the hjem configuration, when the systemd of the user starts and at each `hjem standalone switch` |
| a hjem configuration with no NixOS, nix-darwin or system-manager configuration above it, on macOS | the same | the launchd agent `org.caisson.profiles` in the files of the hjem configuration, when launchd loads it at login and at each `hjem standalone switch` |
| nothing (a caisson top) | the same | running `activate` by hand |

`<kind>` is `nvf` or `nixvim`. A hjem configuration has no activation
step that a configuration can add to. A NixOS, nix-darwin or
system-manager configuration activates the profiles of a hjem
configuration declared inside it. In a NixOS configuration,
`hjem.target` starts the units that apply the files of each user, at
boot and again at every switch, and the unit of each profile starts
with it.

system-manager reloads a changed unit by its name, which fails for a
template, restarts each changed unit in a separate request, so the order
between units does not hold, and does not stop `hjem.target` at an
activation. In a system-manager configuration, caisson therefore writes a
single unit for each hjem user, `hjem-activate@<user>`, wanted by
`multi-user.target`, which links the files, reloads the units of the
user, stores the state and activates the profiles inside the hjem
configuration, in that order. The unit names the manifests and the
profiles of its generation, so it changes, and system-manager restarts
it, when the files or the profiles of the user change. Activating the
same generation again starts no unit, so a profile changed by hand is
put back at the next activation that changes it, or at a boot.

A hjem configuration with no NixOS, nix-darwin or system-manager
configuration above it is applied with
`hjem standalone switch`. On Linux, its files hold the systemd user
units that activate its profiles. The service `caisson-profiles` runs
`~/.local/state/caisson/activate-profiles`, which the files link to the
script that runs the `activate` of each profile, and is wanted by
`default.target`. The unit files are the same in every generation, and
only the link changes, since the systemd of the user keeps the units it
has read until it reloads, which a switch does not make it do. The
path unit `caisson-profiles` starts the service when
`$XDG_STATE_HOME/hjem/standalone/current/manifest.json` changes, which
`hjem standalone switch` writes at every switch. The systemd of the
user reads the units when it starts, so the switch that first adds them
activates the profiles at the next login. To activate them before then,
run `systemctl --user daemon-reload` and
`systemctl --user start caisson-profiles.path caisson-profiles.service`.

On macOS, the files of such a hjem configuration hold the launchd agent
`org.caisson.profiles`, as
`~/Library/LaunchAgents/org.caisson.profiles.plist`. The agent runs the
same script from the same link when launchd loads it, which it does at
login, and when the manifest of the current generation changes. Like
the units, the agent is the same in every generation. launchd
expands no variables in the paths an agent watches, so the agent
watches `~/.local/state/hjem/standalone/current/manifest.json`, where
hjem keeps the manifest when `XDG_STATE_HOME` is unset. To activate the
profiles before the next login, run
`launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/org.caisson.profiles.plist`.

**Reset.** The configuration above runs `activate` each time it is
activated. A profile changed by hand is put back to what the
configuration above declares at the next activation: `home-manager
switch` for a home-manager configuration, a switch to the NixOS
configuration, a boot, since the NixOS configuration activates its
home-manager configurations and its profiles at boot, and `hjem
standalone switch` or `hjem standalone rollback` for a hjem
configuration with no NixOS, nix-darwin or system-manager
configuration above it.

**Choosing a profile.** Each class installs, with
`profileShimsOf`, a program for each program the Neovims have in
`bin`: `nvim`, and `vi` and `vim` where they have them. The program
runs the program of the profile that `$CAISSON_NVIM_PROFILE` names,
read each time it runs, and of the default of the configuration that
installed it when the variable is unset. A home-manager configuration
and a hjem configuration set the variable to their profile, with
`home.sessionVariables` and `environment.sessionVariables`, so the
programs the NixOS configuration installs choose the same profile. A shell can
`export` another value.

The default is the only profile of the configuration for that variable.
Where several share it,
[`caisson.profiles.selected`](./options.md#caissonprofilesselected)
names the default, and evaluating the configuration without it fails with a message
listing them.

### `modules.systemManager."caisson/default"`

- **Source:** `modules/systemManager/default/`; the modules
  `modules/systemManager/home-manager-activation`,
  `modules/systemManager/hjem-activation`,
  `modules/systemManager/profile-activation` and
  `modules/systemManager/activation-marker` are the NixOS modules of the
  same names, and `modules/homeManager/system-manager-parent` and
  `modules/hjem/system-manager-parent` are the `nixos-parent` modules

`caisson/default` is the `default` system-manager module caisson
registers. A system-manager configuration imports every registered
module named `default` unless it passes `moduleImports`. It holds the
modules a system-manager configuration, for a computer running another
Linux distribution, needs for the configurations declared inside it,
as `caisson/default` of the `nixos` class holds them for a NixOS
configuration:

| Part | What it does |
| --- | --- |
| `caisson/home-manager-activation` | writes the system unit `home-manager-<user>` that activates each home-manager configuration declared inside the system-manager configuration |
| `caisson/hjem-activation` | writes the units of hjem that apply each hjem configuration declared inside the system-manager configuration, and adds the packages of each user to `users.users.<user>.packages` |
| `caisson/profile-activation` | activates the profile of each nvf or nixvim configuration declared inside the system-manager configuration, and installs the programs that choose among them; see [profiles](#profiles-caissonprofile-activation) |
| `caisson/activation-marker` | records what the system-manager configuration applied; see [drift detection](#drift-detection-caissonactivation-marker-moduleshomemanagercaissonactivation-drift) |
| `caisson.forChildren` | gives each home-manager configuration the home-manager module `caisson/system-manager-parent` and each hjem configuration the hjem module `caisson/system-manager-parent` |

The two activation modules are those of a NixOS configuration. system-manager
declares `users.users` and the systemd options, and starts the units
that ask for `multi-user.target` with `system-manager.target`,
so `system-manager switch` applies the home-manager configurations and
the hjem configurations. The units and their checks are described at
[`caisson/home-manager-activation`](#modulesnixoscaissonhome-manager-activation)
and [`caisson/hjem-activation`](#modulesnixoscaissonhjem-activation).
system-manager has no `system.extraDependencies`, so the hjem module
keeps no extra dependencies in the system there.

The two `system-manager-parent` modules are the `nixos-parent` modules,
which read the nearest NixOS or system-manager configuration above the
child. They set `home.homeDirectory` and `directory` from the account
that configuration declares in `users.users`. A home-manager
configuration or a hjem configuration inside a system-manager
configuration is refused when the system-manager configuration
declares no account for its user, unless, for a home-manager
configuration, the user is listed in
`caisson.home-manager.activation.usersDeclaredElsewhere`.

A home-manager configuration declared inside a system-manager
configuration is published as `homeConfigurations."<user>@<name>"`,
where `<name>` is the name of the system-manager configuration, as a
home-manager configuration inside a NixOS configuration is.

### `modules.flake."caisson/nixpkgs"`

- **Source:** `modules/flake/nixpkgs/`

The nixpkgs integration's flake module. It hands `perSystem` the
package sets of the package configs declared in `mkLib`'s `pkgSets`
(see `caisson.nixpkgs` below), and exports from them:

- The `perSystem` `pkgSets` argument is every package config's set for
  that system, keyed by config name, and `pkgs` is the set that the
  package set selection of the flake picks, the set of the config
  named `default` where nothing selects. A flake with no package set
  for a system keeps the `pkgs` flake-parts provides for that system.
- The flake's `overlays` output carries the entries of
  `caisson.pkgOverlays.exported` as plain overlays, each with the
  entries it imports composed in, so a consumer that is not caisson
  gets a working overlay.
- `pkgs.export.enabled`, `packages.export.enabled`: whether to export
  `legacyPackages`, and the package scope of the flake
  (`pkgs.<name>`, after the `name` declared on `mkLib`) as `packages`.

### `integrations`

- **Source:** `lib-overlays/integrations/default.nix`

This namespace holds the functions that every integration is written
from. Each integration overlay imports this overlay by key, so
composing any integration composes this overlay as well, and the
integration reads these functions through `final`.

#### `mkEvaluation`

```
mkEvaluation : { compose, evaluate } -> args -> result
```

`mkEvaluation` is the body of both entry points of an integration. It
passes the arguments the entry point's pattern admitted to `compose`,
which returns an attribute set holding `ecosystemArgs`, the arguments
of the evaluator's call as the integration composed them, beside
anything `evaluate` needs, such as the resolved source. It then calls
`evaluate` with that set and the call to make. When the arguments
carry `ecosystemArgs`, which only the pattern of the
`WithEcosystemArgs` variant admits, they are merged over the composed
call verbatim, last.

The pattern is the whole check. Every entry point is a function of an
attribute set pattern with no `...`,
so Nix matches the call against the pattern before the body runs: a
missing or unexpected argument is Nix's error, named after the entry
point and raised at the call site, with no frame of caisson above it.
Required arguments are bare in the pattern and optional arguments
default to `null`; the composition supplies the value of an omitted
argument. `builtins.functionArgs` reads a signature back as data.

#### `selectedEcosystemSrc`

```
lib.caisson.integrations.selectedEcosystemSrc : context -> manifest -> explicit -> src | null
```

`selectedEcosystemSrc` applies a configuration's `ecosystemSrc`
argument, a function of `dependencies` or null, to the `dependencies` of
`manifest`. It returns null for a null `explicit`, and refuses an
`explicit` that is not a function. `context` names the caller in that
refusal's message.

#### `resolveEcosystemSrc`

```
resolveEcosystemSrc : { name, context } -> { explicit ? null, manifest ? libManifest } -> src
```

`resolveEcosystemSrc` finds the source of an ecosystem in the layered
order that [Ecosystem sources](../concepts/ecosystem-sources.md)
describes: `selectedEcosystemSrc` applied to the explicit argument
first, then the source `defaultEcosystemSrc dependencies` returns for the
name, then the pinned source named exactly `<name>`. The first call
names the ecosystem and the caller; the second supplies the explicit
argument and the manifest to read the dependencies and the declarations
from.
When nothing provides a source, it throws a message that names the
caller and those places.

#### `coreModules`, `defaultModuleImports`

```
coreModules          : attrsOf module -> listOf module
defaultModuleImports : attrsOf module -> listOf module
```

Both take a class registry (`lib.caisson.modules.<class>`) and
select entries by name. `coreModules` returns every entry named `core`,
which includes the `<project>/core` entries of consumed projects;
these form the framework module of the class, and every integration
applies them to every evaluation. `defaultModuleImports` returns every
entry named `default`, in the same way; this list is the default
default, the selection an evaluation gets when it passes no
`moduleImports`.

#### `integrationsIn`, `childrenOf`, `configurationsModuleFor`, `nearestOf`

```
integrationsIn          : options -> listOf str
childrenOf              : { options; config } -> attrsOf (attrsOf manifest)
configurationsModuleFor : listOf str -> module
nearestOf               : listOf str -> manifest -> manifest or null
integrationsDeclaringIn : options -> listOf str
```

`integrationsDeclaringIn` is the part of `integrationsIn` whose
`caisson.<integration>.configurations` a module of the configuration
defines. `childrenOf` and re-export read only those integrations, so
caisson does not merge the options of an integration that a
configuration holds no configurations of.

`nearestOf` takes a list of integration names and a manifest, and
returns the nearest configuration above the manifest whose integration
is one of them, null when there is none. The home-manager and hjem
integrations find the NixOS or nix-darwin configuration above a
configuration with
`nearestOf [ "nixos" "darwin" ]`.

`integrationsIn` takes the options of an evaluation result and lists
the integrations whose configurations it can hold: those whose
`configurationsModule` the configuration imports, which declares
`caisson.<integration>.configurations` and
`caisson.<integration>.exported`. `configurationsModuleFor` takes a
list of integration names and returns a module that declares those
options for all of them. The `core` module of caisson imports it for
the integrations of caisson, which costs less to evaluate than a
module per integration. `childrenOf` takes the
options and the `config` of an evaluated configuration and returns
the configurations declared inside it, by integration and then name,
leaving out an integration with none: the `children`
`mkModuleConfiguration` hands to `lib.caisson-core.mkConfiguration`.
It reads only the options that a module of the configuration defines.

#### `frameworkModules`, `mkModuleConfiguration`, `ecosystemUnit`, `inEcosystem`

```
frameworkModules      : str -> attrsOf module -> listOf module
mkModuleConfiguration : { type : str; perSystem ? false; defaultPkgs ? null; exportsTo ? null; selection ? null; evaluate : { lib, manifest } -> evaluated; } -> configuration
evaluated = { value; outputs ? { }; config ? value.config; modules ? listOf (module | unit);
              children ? attrsOf (attrsOf manifest); argsNeeded ? attrs;
              discoverArgs ? { system } -> nullOr derivation; }
ecosystemUnit : { key : str; project : str; file : nullOr str; } -> unit
inEcosystem   : { name : str; src : path; } -> listOf module -> listOf (module | unit)
exportsTo = export | listOf export
export    = { attrset : str; value : manifest -> value; single ? false : bool;
              bySystem ? false : bool; only ? : manifest -> bool;
              name ? : { name, manifest } -> { value : str; description ? : str; }; }
```

`mkModuleConfiguration` builds a configuration that caisson evaluates
with the module system. `type` and `perSystem` are what
`lib.caisson-core.mkConfiguration` takes. `evaluate` is the evaluator
step of the integration. It takes `{ lib, manifest }` of the
evaluation in progress, the childless or the full evaluation. It
returns `value`, the evaluation result as the evaluator returned it, and `outputs`, the references into it that the
integration declares (`config` says where the evaluated options are
when that is not `value.config`). `defaultPkgs` is the package set
selection the configuration was constructed with, which the builder
records on the manifest (`pkgSetOf` below). `selection` is
`{ class; args; }`, the class of the configuration and the arguments
the configuration was constructed with, from which the builder records
how the configuration selected its modules as `moduleImports`
(`selectionAccountOf` below). Every integration of caisson passes it.

`evaluate` also returns `modules`, the list of modules the evaluator
received, in that order, and the builder records a `declaration`
event in the history of the manifest for each element (`manifest`
above). Where the evaluator receives the module list of the ecosystem,
the list holds an `ecosystemUnit` instead of those modules, so the
module list is a single event: `key` names the ecosystem, `project`
the source, and `file` the file of the list inside the source, null
when the list has no single file. NixOS records
`ecosystemUnit { key = "nixos"; project = "nixpkgs"; file = "nixos/modules/module-list.nix"; }`
before the modules of the composition, since eval-config adds its
module list first. `inEcosystem` makes those units for an integration
whose list names modules of the ecosystem by their files: each module
of the list inside the source `src` becomes an `ecosystemUnit` of the
source `name`, with its file inside the source.

`exportsTo` says how the configuration is published, and the builder
records it on the manifest too. It is one export, or a list of them for
an integration whose configurations are published in more than one
output. `attrset` is the output attribute set; a NixOS configuration
records `nixosConfigurations`. `value` takes the manifest of the
configuration to what is published.

`only` takes the manifest and says whether the configuration is
published in that output at all. A configuration it leaves out is still
passed up. The treefmt integration
uses it to publish only the configuration named `formatter`.

`single` says the output holds a single value rather than values by
name, as `colmenaHive` does. A configuration of such an integration is
named for the output it fills. The configuration declared under the
name of the output, `attrset`, is the output's value. A configuration
declared under another name is refused there, with a message naming
the name it takes. The attribute path of the configuration and its
published name therefore agree.

`bySystem` says the output is keyed by system first, as flakes key
`packages` and `formatter`. Each configuration is published under the
system it is evaluated for, `<attrset>.<system>.<name>`, named by the
usual rules over its path without the systems on it. With `single`
too, the output holds the configuration named for it for each system,
as `formatter.<system>` holds the configuration named `formatter`. A configuration with no system,
one not evaluated per system, is refused in such an output.

`name` is for an integration whose configurations are known by a name
other than the name they are declared under. It takes the name the
configuration is passed up under and its manifest. It returns `value`,
the name to publish the configuration under, and optionally
`description`, a sentence describing how the name was formed. The
home-manager integration uses it to name a home-manager configuration
declared inside a NixOS configuration: the name of the home-manager
configuration, `@`, and the name of the NixOS configuration.

A structural or flake-parts configuration is built with no `exportsTo`
and is not published under a name. The configurations declared inside
it are published, with its segment on their paths.

The entry of a deferred configuration is published in the same way,
from the `exportsTo` its `record` holds
([Deferred configurations](#deferred-configurations)). `value` and
`only` then receive the entry, which holds the name, the type, the
class and the parent. Nothing declared inside the entry is evaluated
at flake time, so the entry passes nothing else up.

The configuration can hold configurations of any integration declared
inside it: those its modules declare under
`caisson.<integration>.configurations` are its children, and
`caisson.exports`, which carries what they pass up, is its `exports`
output. What its modules define under `caisson.forChildren` is what
it registers for the configurations declared inside it
(`lib.caisson-core.mkConfiguration`).

An integration whose evaluation finalizes its children itself returns
them from `evaluate` as `children`, by integration and then name. They
are then the children of the configuration in place of the values of
`caisson.<integration>.configurations`. A deferred configuration
finalizes the deferred configurations declared inside it this way,
each with its part of the args of the deferred configuration.
`evaluate` may also return `argsNeeded` and `discoverArgs`, which the
manifest carries as caisson-core describes them. A configuration whose
`evaluate` returns neither takes no args.

`frameworkModules` takes a class and its registry and returns the
framework module of the class, which every evaluation of the class
imports: caisson's core module for the class, read from the closure of
caisson, followed by `coreModules` of the registry. The core module
declares `caisson.manifest`, `caisson.<integration>.configurations`,
`caisson.<integration>.exported` and `caisson.exports`.

Structural, flake-parts, nixos and nixos-minimal configurations are
built with both.

#### `moduleImportsOf`

```
moduleImportsOf : str -> { lib, manifest } -> args -> registry -> listOf module
```

The selection of modules for a configuration from the registry of its
class. It takes the class, `{ lib, manifest }` of the evaluation in
progress and the arguments of the configuration, and reads two of
them:

- `moduleImports` replaces the default of the class. With none given,
  the selection is that default: every entry named `default`,
  followed by what the levels above the configuration added with
  `caisson.forChildren.extraDefaultModuleImports`, those from the
  caisson top first, each applied to the lib of the evaluation.
- `extraModuleImports` is appended to the selection, whichever it is.
  A configuration that adds a module with it keeps the default of its
  class.

Both are functions of the registry returning modules, and every
constructor of every integration takes both.

#### `selectionAccountOf`

```
selectionAccountOf : { class : str; args } -> { lib, manifest } -> account
account = { act : "default" | "appended" | "reset";
            position : nullOr { file; line; };
            default : listOf { key : nullOr str; level : nullOr namePath; file : nullOr str; };
            selected : listOf (nullOr str); }
```

How a configuration of `class`, constructed with `args`, selected its
modules. The manifest of every configuration records it as
`moduleImports`, through the `selection` argument of
`mkModuleConfiguration`. `act` is `default` when the configuration
took the default of its class, `appended` when it gave
`extraModuleImports` alone, and `reset` when it gave `moduleImports`.
`position` is the file and line number where the configuration gave
the argument, and null for `default`. `default` is the default in
force, whatever the act: the entries of the registry named `default`,
with a null `level` and `file`, then each entry a level above added,
with the name path of the level and the file that defines it.
`selected` holds the registry keys of the modules selected, null for
a module that is not from the registry. For a NixOS configuration
with a home-manager configuration inside it, the home-manager
configuration records:

```nix
{
  act = "default";
  position = null;
  default = [
    { key = "modules.homeManager.caisson/default"; level = null; file = null; }
    { key = "modules.homeManager.nixos-parent";
      level = [ { type = "system"; name = "x86_64-linux"; } { type = "nixos"; name = "laptop"; } ];
      file = "modules/nixos/default/caisson"; }
  ];
  selected = [ "modules.homeManager.caisson/default" "modules.homeManager.nixos-parent" ];
}
```

#### `ecosystemAccountOf`

```
ecosystemAccountOf : { name : str; context : str; } -> { explicit ? null; manifest ? libManifest; } -> account
account = { from : "ecosystemSrc" | "defaultEcosystemSrc" | "dependencies";
            source : nullOr str; }
```

How a configuration came by the source of the ecosystem `name`. It
takes the arguments `resolveEcosystemSrc` takes and follows the same
order. `from` names the declaration that supplied the source:
`ecosystemSrc` for the selection of the configuration,
`defaultEcosystemSrc` for the selection of the flake, and `dependencies` for
the source the flake pins under exactly that name. `source` is the name
of that source among the pinned dependencies of the flake, where
`dependencies.<name>.pin` records its revision. It is null where a selection
builds the value in another way, such as a directory inside a source.
The name is read from the selection applied to the sources tagged with
their names (`caisson-core.selectedSourceName`), so reading the
account forces no source the selection does not read.

The manifest of every configuration records `ecosystems`, an account
for each part of the stack the configuration used, keyed as the parts are
resolved. `nixpkgs-lib` is always there, since every evaluation runs on
the lib. An integration adds the ecosystems it resolves, and its
`evaluate` returns them as `ecosystems`. For a NixOS configuration
that selects its module collection, in a flake whose
`defaultEcosystemSrc` names its `nixpkgs` input for the library:

```nix
{
  nixpkgs-lib = { from = "defaultEcosystemSrc"; source = "nixpkgs"; };
  nixos = { from = "ecosystemSrc"; source = "nixpkgs"; };
}
```

A package config records `nixpkgs-lib` and `nixpkgs`. Its `nixpkgs`
entry also holds `libraries`, the top-level names the lib of its sets
takes from the source of the package set: the package-set libraries,
their tables, and the functions nixpkgs publishes from them at the top
level of its library.

#### `pkgSetsForSystem`, `pkgSetOf`

```
pkgSetsForSystem : { context, what } -> manifest -> system -> attrsOf pkgs
pkgSetOf         : { context, what } -> manifest -> attrsOf pkgs -> pkgs
selection        = attrsOf pkgs -> pkgs
```

How a configuration gets the package set it runs on. It is the same
for every integration whose configurations run on a package set.

A configuration selects its set when it is constructed, with the
`defaultPkgs` argument: a function of the package sets available where
the configuration is declared, by package config name, each for the
system of the evaluation.

```nix
lib.caisson.nixos.mkConfiguration {
  defaultPkgs = pkgSets: pkgSets.stable;
}
```

The function receives the available sets as an attribute set and
returns the set to run on, here the set of the package config named
`stable`.

A selection applies to the configuration that makes it and to each
configuration declared inside it that selects no set, through
configurations of any integration. A configuration that selects no set
runs on what the nearest configuration above it selected. A module of a
configuration selects for the configurations declared inside it, and not for
the configuration itself, with the `caisson.forChildren.defaultPkgs`
option. Where no configuration from the caisson top down selects, a configuration runs on the set named
`default`, and a composition that declares no `default` and selects
nothing is told so, with the sets it declares.

The modules of a configuration can also use any available set by
name, through the `pkgSets` argument.

`pkgSetsForSystem` gives the sets available to an evaluation: the package
configs its manifest holds, each as its set for the system.
`pkgSetOf` applies the package set selection that applies to the
manifest (`defaultPkgs`, which `mkModuleConfiguration` records from the
argument and `lib.caisson-core` passes to the configurations declared
inside, unless they select another) to those sets.

`context` and `what` are used only in the errors the two functions
raise. `context` names the entry point that was called, and `what`
names the configuration being evaluated. A package config that builds
no set for the system the configuration is evaluated for fails only
when the configuration selects it or reads it by name. With `context = "lib.caisson.nixos.mkConfiguration"`
and ``what = "the NixOS configuration `builder-arm` for aarch64-linux"``,
the message reads:

```
lib.caisson.nixos.mkConfiguration: the package config `cuda` builds no set for aarch64-linux,
which the NixOS configuration `builder-arm` for aarch64-linux needs. Add the system to
`caisson.nixpkgs.systems` in the config's module.
```

The argument is on the nixos, nixos-minimal, home-manager,
home-manager-minimal, flake-parts, structural and colmena
constructors. In a
flake it selects the `pkgs` of `perSystem`. A structural configuration
runs on no package set and selects for the configurations declared
inside it.

#### `pkgSetAccountOf`

```
pkgSetAccountOf : { own : bool; perSystem : bool; } -> manifest -> attrsOf pkgs -> account
account = { name : nullOr str; level : nullOr namePath; }
```

Which package config a configuration runs on, and which configuration
selected it. The manifest of every configuration records it as
`pkgSet`. `name` is the name of the package config whose set the
package set selection that applies to it returns. It is read from the selection applied to
the available sets tagged with their names, so it is null where the
selection returns a set it builds in another way. `level` is the name
path of the configuration that made the selection: the configuration
itself when it was constructed with `defaultPkgs`, else the nearest
configuration above that selected for the configurations declared
inside it, with the `defaultPkgs` it was constructed with or with
`caisson.forChildren.defaultPkgs`.
The caisson top has the empty name path, `[ ]`. Where no configuration
selects, `name` is `default` and `level` is null.

A configuration evaluated once for every system, such as a structural
configuration or a flake, runs on no single set. Its `name` is null,
and its `level` still says who selected for the configurations declared
inside it. For a NixOS configuration declared inside a structural configuration
`group` that selects `pkgSets: pkgSets.other`, the NixOS configuration
records:

```nix
{
  name = "other";
  level = [ { type = "structural"; name = "group"; } ];
}
```

#### `namespacesOf`

```
namespacesOf : lib -> { caisson : attrsOf (nullOr (listOf str)); caisson-core : listOf str; }
```

The names of the namespaces of a lib. The manifest of every
configuration records them for the lib its evaluation runs on as
`namespaces`. `caisson` holds, for each entry of `lib.caisson`, the
names of its attributes where it is an attribute set, and null where it
is not. `caisson-core` holds the names of `lib.caisson-core`. They are
names only, so recording them forces nothing past the keys of the
namespaces. `namespaces.caisson.nixos` lists `mkConfiguration`,
`mkConfigurationWithEcosystemArgs`, `mkModule` and the rest of the
nixos integration.

#### `entriesOf`, `publish`, `recordOf`, `displayName`, `topValue`

```
entriesOf   : attrsOf level -> attrsOf (attrsOf finalized) -> listOf entry
publish     : listOf entry -> attrsOf (attrsOf value)
recordOf    : listOf entry -> attrsOf (attrsOf recordEntry)
entry       = { path; namePath; notes; code; manifest; attrset; value; description ?; }
level       = { notes : listOf str; code : listOf position; }
recordEntry = { from.namePath; notes; code; }
position    = { file; line : int | null; }
displayName : listOf str -> str
topValue    : attrsOf manifest -> value | attrsOf value
```

How the configurations in a flake are named and published.

`entriesOf` gives the entries a configuration passes up: an entry for
each configuration declared inside it, directly or deeper, whose
manifest records `exportsTo`. Its second argument is what each
integration's `exported` selected, by integration and then name. Its
first argument is what the configuration adds, for each integration,
to the entries of that integration's configurations it passes up:
`notes`, its `caisson.<integration>.exportNote` as a list, and `code`,
the files that define its `caisson.<integration>.exported`. A
selector left at its default adds no file.

The configuration that passes a child up makes the entry, because it
knows the name the child is declared under. The entry holds the
output attribute set and the value the manifest records, and the path
from that configuration to the child. The last segment of the path is
the name `exportsTo.name` returns, when the integration defines
`name`. A name that contains `/` is refused. The structural,
flake-parts and system levels on the way are segments of the path.
caisson's core module defines `caisson.exports.configurations` with
`entriesOf`.

`publish` is what a caisson top does with the entries. It groups them by the
output attribute set named in each entry, computes the names in each
group from `lib.caisson-core.elide` over the paths, and returns the
values by attribute set and name. Entries that still share a name are
refused, with their paths. The flake-parts caisson top writes the
result into the flake outputs, and the structural caisson top into what it
returns.

`recordOf` is the export record of the same entries, keyed as
`publish` keys the values. For each name published, `from.namePath`
is the path from the caisson top to the configuration by the names the
configurations are declared under, before any `exported` renamed
them, so it is the address of the configuration's manifest under the
`children` of the manifest of the caisson top. `notes` holds the sentence the
integration's `exportsTo.name` wrote, when it wrote a sentence, and
then the `exportNote` of each level the configuration passed through.
`code` holds the files that define each level's `exported`, and the
file and line number where the integration gives its `exportsTo`, in
the same order, from the configuration up to the caisson top. A position is
`{ file; line; }`, with the line number in `line`. The module system
records the file of each definition of an option but not its
line number, so the position of an `exported` has a `line` of null. Both
caisson tops publish their manifest as `caisson.manifest`,
carrying the record as `exportRecord`.

`displayName` writes the kept segments out as a name: in path order,
separated by `/`. Every name caisson publishes is written by it.

`topValue` is what a tool reads from a caisson top that is a configuration
evaluated per system, given its evaluation results by system. They are
named as anything published is, and the name of the caisson top, which the
file that returns it stands for, is left out of each: a single
evaluation is its value, and several are the values by system.

#### `mkIntegration`

```
mkIntegration :
  { name       : string            # the namespace, lib.caisson.<name>
  , class      : string            # the module class this integration owns
  , mkConfiguration                  : pattern -> result  # the entry point, a pattern function
  , mkConfigurationWithEcosystemArgs : pattern -> result  # the same pattern plus ecosystemArgs
  , top        ? null : manifest -> value  # what a configuration with no parent returns
  , extra      ? { } : attrs       # further members of the namespace
  } -> { namespace : attrs }
```

`mkIntegration` builds an integration that owns a module class from a
declaration. The result has the part `namespace`.

`namespace` is the value to publish as `lib.caisson.<name>`. It holds
`mkConfiguration`, `mkConfigurationWithEcosystemArgs`, `mkModule`,
`types`, `configurationsModule`, `mkTopConfiguration` when the
declaration gives `top`, and everything in `extra`. `types` holds
`module`, the option type of a module of `class`, and
`configuration`, the option type of a configuration of `name`
(`lib.caisson.integrations.typesOf`, described under
[Integration namespaces](#integration-namespaces)). The entry points come from the declaration,
written as pattern functions whose body is
`mkEvaluation { compose, evaluate }` applied to the admitted
arguments. The pattern of `mkConfiguration` names the arguments
every entry point takes (`ecosystemSrc`, `pkgSets`, `configModule`,
`moduleImports`, `specialArgs`) and the few of its ecosystem, with the
required arguments bare and the rest defaulting to `null`; a comment
beside each argument says what it is, and the `at` line of Nix's
argument error points at that block. The pattern of the
`WithEcosystemArgs` variant repeats the pattern of the entry point plus
`ecosystemArgs`, merged over the composed call
before evaluating, so the caller can set or replace anything the
evaluator takes. `mkModule` is `lib.caisson.mkModule` bound to
`class`. `extra` is for the members a declaration cannot generate,
such as a variant entry point, an adapter, or the composition an alt
over this class builds on.

`configurationsModule` is the module that lets a configuration hold
configurations of this integration declared inside it. It declares
`caisson.<name>.configurations` and `caisson.<name>.exported`. An
integration written outside caisson registers a module that imports
it where its configurations may be declared. The integrations of
caisson have their options declared by the `core` module of caisson,
through `configurationsModuleFor`, so importing the
`configurationsModule` of one of them into a caisson evaluation
declares its options a second time.

`top` is what a configuration of the integration returns when it has
no parent, as a function of its finalized manifest. When the
declaration gives it, the namespace has `mkTopConfiguration`, which
takes the arguments of `mkConfiguration`, finalizes the configuration
with no parent, and applies `top` to the manifest. Its argument
pattern is the pattern of `mkConfiguration`.

The integration's `compose` receives the admitted arguments and
returns an attribute set. That set must hold `ecosystemArgs`, the
arguments of the evaluator's call as the integration composed them; it
may hold anything else `evaluate` needs, such as the resolved source.
`evaluate` receives that set and the call arguments to use, and
returns the evaluation result.

The constructor returns values rather than an overlay output, because
the attribute names an overlay produces must not depend on `final`.
The overlay file writes the key itself:

```nix
overlay = final: prev:
  let
    integration = final.caisson.integrations.mkIntegration { ... };
  in
  {
    caisson = (prev.caisson or { }) // {
      nixos = integration.namespace;
    };
  };
```

#### `mkAltIntegration`

```
mkAltIntegration :
  { over     : attrs               # the integration that owns the class, e.g. final.caisson.nixos
  , mkConfiguration                  : pattern -> result
  , mkConfigurationWithEcosystemArgs : pattern -> result
  , top      ? null : manifest -> value  # as for mkIntegration
  , extra    ? { } : attrs
  } -> attrs                       # the value of lib.caisson.<name>
```

`mkAltIntegration` builds an integration that evaluates a class
another integration owns. `over` is that owning integration, reached
through the lib. The result is the value to publish as
`lib.caisson.<name>`: the entry points of the declaration, pattern
functions as for an owner, the `types` of the owner,
`mkTopConfiguration` when the declaration gives `top`, and `extra`. It has no `mkModule`, because modules of the
class are registered through the owner, and no
`configurationsModule`, because its configurations are configurations
of the owner. The composition its entry points evaluate over is expected
to build on the composition the owner publishes, so that the evaluators
cannot produce different configurations from the same arguments;
`caisson.nixos-minimal` composes through `caisson.nixos.compose` and
`caisson.home-manager-minimal` through
`caisson.home-manager.configuration`, which builds on
`caisson.home-manager.compose`.

Every integration caisson ships is declared with these
constructors: `mkIntegration` for the owners of a class (nixos,
nixos-test, nix-unit, flake-parts, structural, home-manager, colmena,
caisson-colmena, disko, caisson-disko, terranix, system-manager,
darwin, hjem, caisson-facter, facter, caisson-microvm, microvm,
caisson-nixops4-composite, caisson-nixops4-resource, nixops4, treefmt,
nvf, nixvim, nemacs, topology, kubenix, nixidy and nixpkgs) and
`mkAltIntegration` for `caisson.nixos-minimal` and
`caisson.home-manager-minimal`. Each overlay file holds the
composition, the evaluator step, the patterns and the extras of
its integration, and nothing else.

### `eval-weight`

- **Source:** `lib-overlays/tooling/eval-weight/`

The evaluation-cost measurement harness: `eval-weight.mkCheck` builds a
check derivation that measures eval scenarios in a sandbox and gates
deterministic metrics against a committed baseline. Documented in
[Evaluation weight](../eval-weight.md).

### `mkMemoizedDerivationRead`

- **Source:** `lib-overlays/tooling/mk-memoized-derivation-read.nix`

Builds memoized derivation-content readers; see the source header.

### `mkVolatileCheck`

- **Source:** `lib-overlays/tooling/mk-volatile-check.nix`

Builds the derivation of a check whose category is volatile: a check
whose result depends on something outside the build, such as a service
reached over the network. A configuration declares such a check with the
derivation it returns:

```nix
caisson.checks.mirror-answers = {
  category = "online";
  derivation = lib.caisson.mkVolatileCheck {
    inherit pkgs;
    name = "mirror-answers";
    program = pkgs.writeShellApplication { ... };
  };
};
```

The derivation is a fixed-output derivation. Nix lets the builder of a
fixed-output derivation reach the network, and in exchange the
derivation declares the hash of its output in advance. The builder runs
the program. When the program exits with status 0, the builder writes the
pass marker, a file holding the line `pass`, as its output.

## Integration namespaces

Each integration is a library overlay exported by this flake
(`libOverlays.<ecosystem>`). Composing an integration contributes its
`lib.caisson.<ecosystem>` namespace, documented below (the flake-parts
integration also contributes the `lib.flake-parts` copy of
the flake-parts library, instantiated over the composed lib). Each
entry point takes its ecosystem as an `ecosystemSrc` argument, and
every ecosystem, flake-parts included, is resolved from the
composition of the consumer.

An adapter's ecosystem source resolves in layers: the explicit
`ecosystemSrc` argument first, applied to `dependencies` through
`selectedEcosystemSrc`; then the source `defaultEcosystemSrc dependencies`
returns for `<name>` (`defaultEcosystemSrc` is an mkLib argument,
carried by the manifest); then the source named exactly `<name>` in
the `dependencies` passed to mkLib. The name is the integration's
ecosystem, and an ecosystem may be used by several integrations:
`nixos` for the nixos, nixos-minimal and nixos-test integrations,
`nixpkgs` for the nixpkgs integration, `colmena` for the
caisson-colmena and colmena integrations, `disko` for the
caisson-disko and disko integrations, `microvm` for the caisson-microvm
and microvm integrations, `nix-darwin` for the darwin integration, then
`home-manager`, `hjem`, `terranix`, `system-manager` and `flake-parts`
for the integration of the same name
(the table in
[Ecosystem sources](../concepts/ecosystem-sources.md)). The
integrations `structural`, `nemacs`, `caisson-facter`, `facter` and
`nix-unit` resolve no ecosystem source. A full
miss throws at the adapter, naming those places; a composition
built without mkLib (no manifest) accepts only the explicit argument.
Common conventions:

- Every integration exports `mkConfiguration` (evaluate the module
  system of the ecosystem with the selected class modules) and, where
  it has a module class, `mkModule`, the form a flake registers the
  modules of that class with (`lib.caisson.mkModule` bound to the
  class). Variants and helpers specific to the ecosystem sit beside
  them under the same namespace. An integration whose configurations
  can stand as a caisson top also exports `mkTopConfiguration`; `caisson.nixos-test` and
  `caisson.nix-unit` declare their configurations inside other
  configurations and have none.
- Every integration exports `types`, the option types that
  `mkIntegration` builds from its name and its class. `types.module`
  is the option type of a module of the class. It is the
  `deferredModule` type of nixpkgs, and it refuses a definition whose
  module states another class. A module states its class with
  `_class`. A module read from the registry states its class in its
  key, `modules.<class>.<name>@<project>`. A function or a path states
  no class, and the type takes it as it is. `types.configuration` is
  the option type of a configuration of the integration, and it takes
  what the `mkConfiguration` of the integration returns. A
  configuration of another integration is refused when it is
  finalized, and the message names the option and the file that
  define it. The type reads the integration of a configuration from
  the `type` of its manifest, and it forces nothing more of the
  manifest. An integration that evaluates a class another integration
  owns, such as `caisson.nixos-minimal`, exports the `types` of the
  owner.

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
- `configModule`: the top-level module of the configuration, always a
  single module (compose several with `imports`); the framework's
  selected class modules are applied beside it.
- `specialArgs`: extra module arguments; the same name on every entry
  point, translated to the evaluator's spelling where it differs
  (home-manager's `extraSpecialArgs`, terranix's `extraArgs`).
- `defaultPkgs` is accepted by the nixos, nixos-minimal, nixos-test,
  nix-unit, darwin, hjem, home-manager, home-manager-minimal, terranix,
  flake-parts, structural, caisson-colmena, colmena, caisson-disko,
  disko, caisson-microvm, microvm, nemacs, caisson-facter, facter,
  caisson-nixops4-composite, caisson-nixops4-resource, nixops4, nvf,
  nixvim, treefmt, topology, kubenix, nixidy and system-manager entry
  points. It selects the package set the configuration runs on from the
  package configs the composition declares (see
  `caisson.integrations.pkgSetOf`). In a configuration evaluated per
  system, the modules get the package sets by config name as the
  `pkgSets` special argument.
- `checks`: an integration whose evaluation result has a system
  declares default checks in its declaration (a NixOS configuration
  declares `toplevel`, a nixos-test configuration `test`, a nix-unit
  configuration `unit`). A configuration declares or annotates its
  checks under `caisson.checks`; the caisson top gathers them under
  `checks.<system>` and `caisson.exportedChecks` selects which it
  publishes. See the [options reference](./options.md).
- `pkgSets`: on the colmena and disko entry points, an attrset of
  package sets passed through as the `pkgSets` special argument, where
  `pkgSets.pkgs` is the package set of `colmena eval`. flake-parts and
  structural forward it to their modules.
- The signature is the whole surface. An entry point takes exactly
  the arguments listed for it and composes the evaluator's call from
  them; nothing else is forwarded, and an unknown or missing argument
  is Nix's function-argument error, raised at the call site and
  pointing at the entry point's pattern, whose comments name the
  caisson argument to use where such an argument exists. That
  keeps an evaluator argument from being silently overwritten
  (`modules`), silently dropped (anything the minimal evaluator does
  not take), or surfacing as a conflict inside the evaluator
  (`pkgs` beside the framework's `nixpkgs.pkgs`).
- The full surface of the evaluator is reachable, deliberately, through
  the `mkConfigurationWithEcosystemArgs` variant of each entry point. It takes the same
  arguments plus `ecosystemArgs`, an attrset merged over the composed
  evaluator call verbatim, last: anything the evaluator accepts can
  be set or replaced there, including what caisson composed
  (`modules`, `specialArgs`, the package set). The name is the
  contract: from there on the evaluator's semantics are the caller's
  to know.
- `moduleImports`: a selection function over the corresponding class
  registry (`lib.caisson.modules.<class>`), returning the list
  of modules to apply; the default is the default default, every
  entry named `default` (`default`, `<project>/default`). The
  framework module, every entry named `core`, applies before the
  selection whatever it is. The list shape matches
  `libOverlayImports`; for order-sensitive list-typed options, prefer
  `mkOrder` over selection position.
- Framework-provided special arguments compose first; the caller's
  win on conflict.

### `caisson.structural` (module class `structural`)

- **Source:** `lib-overlays/structural/default.nix`

The empty integration: it wraps no ecosystem, and its class holds
nothing but the `core` module of caisson: the manifest, the
configurations declared inside it, the registry selectors and
`caisson.exports`. A structural configuration is the caisson top of a
repository whose point is what it exports (the `default.nix` of
caisson is such a caisson top), and a layer declared inside another
configuration under `caisson.structural.configurations`.

- `mkModule : freeformModule -> module`: the registration form for
  structural modules.
- `mkConfiguration`:

```
mkConfiguration :
  { configModule  ? (the configuration registered under the name)
                  : module                                  # structural class
  , moduleImports ? (every entry named default)
                  : attrsOf module -> listOf module          # selection from the structural class registry
  , specialArgs   ? { }
  , pkgSets       ? null : attrs                            # the pkgSets special argument
  } -> configuration
```

Returns a configuration, a function of `{ name, parent }`, built with
`lib.caisson-core.mkConfiguration`. The parent that declares it under
`caisson.structural.configurations.<name>` finalizes it, and
`mkTopConfiguration` finalizes it at a caisson top. Nothing is evaluated
until the manifest is read.

caisson evaluates the framework module (every `core` of the class,
the `core` of caisson, read through the integration's closure), the
selected structural modules and the config module, with `evalModules`
over the lib of the evaluation in progress. When `configModule` is
absent, the config module is the configuration registered under the
configuration's name, `lib.caisson.configs.structural.<name>`,
and there is none when nothing is registered under it. The manifest's
`value` is the evaluation result as `evalModules` returned it (`config`,
`options`); `outputs.exports` is `caisson.exports`, the `lib`,
`libOverlays`, `modules` and `pkgOverlays` the selectors chose; and
`children` holds the configurations declared inside it. The
integration wraps no ecosystem, so the signature has no `ecosystemSrc`.

- `mkConfigurations`: a configuration for every configuration
  registered in the class, each as `mkConfiguration` builds it without
  `configModule`.
- `mkConfigurationWithEcosystemArgs`: the `WithEcosystemArgs` variant;
  `ecosystemArgs` is merged over the `evalModules` call (`class`, `modules`,
  `specialArgs`).
- `mkTopConfiguration`: the same arguments. It finalizes the
  configuration with `lib.caisson-core.finalizeTop` and returns
  `outputs.exports` with the configuration's manifest beside it as
  `caisson.manifest` and the composed library the configuration is
  evaluated with as `lib`, which is what `default.nix` returns for a
  reader that indexes attributes of the file's value.

### `caisson.flake-parts` (module class `flake`)

- **Source:** `lib-overlays/flake-parts/default.nix`
- `mkModule : freeformModule -> module`: the registration form for
  flake-parts modules (`lib.caisson.mkModule` bound to the `flake`
  class).
- `mkConfiguration`:

```
mkConfiguration :
  { configModule  ? (the configuration registered under the name)
                  : module                                  # flake class
  , pkgSets       ? null                                    # the `pkgSets` special argument
  , ecosystemSrc  ? null : dependencies -> source           # the flake-parts source
  , moduleImports ? (every entry named default)
                  : attrsOf module -> listOf module          # selection from the flake class registry
  , specialArgs   ? { }                                     # beside `lib`, the composed library
  } -> configuration
```

  Returns a configuration, a function of `{ name, parent }`, built
  with `lib.caisson-core.mkConfiguration`. A parent that declares it
  under `caisson.flake-parts.configurations.<name>` finalizes it, and
  `mkTopConfiguration` finalizes it at a caisson top. The evaluator's call is
  flake-parts' `evalFlakeModule` over the lib of the evaluation in
  progress. The manifest's `value` is the evaluation result (`config`,
  `options`), `outputs.flake` is what flake-parts' `mkFlake` returns
  from it, `outputs.exports` is `caisson.exports`, and `children`
  holds the configurations declared inside it. When `configModule` is
  absent, the config module is the configuration registered under the
  configuration's name, `lib.caisson.configs.flake-parts.<name>`.
  flake-parts' `inputs` are the manifest's pinned `dependencies`, and the
  integration ties `self` the way Nix does for a flake: the
  evaluation's outputs with the root's source info (out path,
  revision, last-modified) beside them and `self.inputs` the dependencies,
  so flake-parts modules receive `self`, `self'` and `inputs` as they
  would under Nix's flake evaluation. `moduleImports` selects over
  the `flake` class of `lib.caisson.modules`, the same registry
  every adapter selects from, so modules that come from local
  registration, overlay contribution, or consumed project are all
  selectable. flake-parts itself resolves like every ecosystem, from
  `ecosystemSrc`, the source `defaultEcosystemSrc dependencies` returns for
  `flake-parts`, or the pinned source named `flake-parts`, and is
  instantiated over the composed library. The name of the configuration sets flake-parts'
  `moduleLocation`, so exported modules deduplicate across revisions.
- `mkTopConfiguration`: the same arguments. It finalizes the
  configuration with `lib.caisson-core.finalizeTop`, under the name
  the composition declares on `mkLib`, and returns its flake outputs
  (`outputs.flake`). It is what a `flake.nix` returns from `outputs`,
  and what a flakeless caisson top that keeps flake-parts returns from
  `default.nix`.
- `mkConfigurations`: a configuration for every configuration
  registered in the class, each as `mkConfiguration` builds it without
  `configModule`.

### `caisson.nixos` (module class `nixos`)

- **Source:** `lib-overlays/nixos/default.nix`
- `mkModule : freeformModule -> module`: class-bound `mkModule`.
- `mkConfiguration`:

```
mkConfiguration :
  { configModule  ? (the configuration registered under the name)
                  : module                                  # nixos class
  , ecosystemSrc  ? null : dependencies -> source           # the source under the `nixos` key
  , moduleImports ? (every entry named default)
                  : attrsOf module -> listOf module          # selection from the nixos class registry
  , specialArgs   ? { }
  } -> configuration
```

  Returns a configuration, a function of `{ name, parent }`, built
  with `lib.caisson-core.mkConfiguration`. A parent that declares it
  under `caisson.nixos.configurations.<name>` finalizes it, and
  `mkTopConfiguration` finalizes it at a caisson top. `ecosystemSrc` resolves
  under the `nixos` key (see
  [Ecosystem sources](../concepts/ecosystem-sources.md)); the
  evaluation is `<ecosystemSrc>/nixos/lib/eval-config.nix`, a nixpkgs
  source tree, over the selected class modules and the config module.
  When
  `configModule` is absent, the config module is the configuration
  registered under the configuration's name,
  `lib.caisson.configs.nixos.<name>`.

  A NixOS configuration is evaluated per system, so the integration
  passes `perSystem`. A declared configuration has an evaluation result
  for each system its parent evaluates its children for (at the caisson top,
  `systems` on `mkLib`), each under its name below its system in the
  tree of manifests. There are as many as there are systems, also for
  a single system, and none where the parent evaluates its children
  for no system. The `value` of an evaluation result is what NixOS's
  `eval-config.nix` returns, and its `outputs` are `toplevel`, `vm`,
  `vmWithBootLoader` and `images`, each a reference into
  `config.system.build`, and `exports`, what the configuration passes
  up to its parent.

  A module of the configuration declares configurations inside it
  under `caisson.<integration>.configurations`. They see the
  evaluation result as `nearest.nixos`.

  The package set comes from the composition, through the manifest.
  Each evaluation result runs on the set the `defaultPkgs` argument
  selects from the package sets available for its system
  (see `caisson.integrations.pkgSetOf`), defined as `nixpkgs.pkgs`. A
  configuration that passes none runs on what the nearest
  configuration above it selected, and on the set named `default`
  where none above selects. The modules can also use any set for that
  system by config name, through the `pkgSets` special argument. A
  module reads its name as
  `lib.caisson-core.evalManifest.name` and its system as
  `lib.caisson-core.evalManifest.system`.

  A NixOS configuration records `exportsTo` as `nixosConfigurations`,
  the value being the evaluated configuration: a flake-parts or
  structural caisson top
  publishes the NixOS configurations declared inside it there, under
  names from their paths.
- `mkTopConfiguration`: the same arguments. It finalizes the
  configuration with `lib.caisson-core.finalizeTop` and returns what a
  tool reads (`caisson.integrations.topValue`): the evaluated NixOS
  configuration where there is a single evaluation, which is what
  `nixos-rebuild --file` reads and what a test evaluates, and the
  evaluated configurations by system where there are several.
- `mkConfigurationFull`: as `mkConfiguration`, additionally passing nixpkgs'
  `module-list.nix` as `baseModules`.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`
  (see the conventions above); eval-config's `baseModules` is among
  the arguments reachable that way.
- `mkConfigurations`: a configuration for every configuration
  registered in the class, each as `mkConfiguration` builds it without
  `configModule`.
- `compose : { context?, nixpkgsModule? } -> { lib, manifest } -> args
  -> { modules, specialArgs, system, pkgSets, src }`: the composition
  of the class on the evaluation in progress, from the caisson arguments
  (the framework and selected modules, the config module, the
  package-set module, the system, the resolved nixpkgs
  source), which every entry point here builds on and which an
  integration evaluating the `nixos` class with another evaluator
  reads, so two evaluators cannot build different NixOS systems from
  the same arguments. `nixpkgsModule = false` passes the package set as
  the `pkgs` module argument for an evaluation without NixOS'
  nixpkgs module.

### `caisson.nixos-minimal` (module class `nixos`, owned by `caisson.nixos`)

- **Source:** `lib-overlays/nixos-minimal/default.nix`

A second integration over the `nixos` class: the minimal evaluator,
`evalModules` from `<ecosystemSrc>/nixos/lib`, with no NixOS base
modules, so the config module declares any options it uses and the
package set is passed as the `pkgs` module argument rather than through
`nixpkgs.pkgs`. It holds constructors only. The class, its
registration form (`caisson.nixos.mkModule`), its framework module and
its default default belong to the nixos integration, and the module
list comes from `caisson.nixos.compose`; composing it needs the nixos
integration composed beside it. In the tree of manifests its
configurations are nixos configurations: the manifest's `type` is
`nixos`, a configuration is declared under
`caisson.nixos.configurations` and published under
`nixosConfigurations`, and it is `nearest.nixos` for what is declared
inside it.

- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?, moduleImports?, extraModuleImports?,
  specialArgs?, prefix? } -> configuration`: the arguments of
  `caisson.nixos.mkConfiguration` plus `prefix`, and the same result,
  a configuration whose manifest's `value` is the evaluation result.
  The system and the package set come from the composition as they do
  there.
- `mkTopConfiguration`: the same arguments; finalizes the
  configuration at a caisson top and returns the evaluation result.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`
  (`prefix`, `modules`, `specialArgs`).

### `caisson.darwin` (module class `darwin`)

- **Source:** `lib-overlays/darwin/default.nix`

A nix-darwin configuration describes the system of a macOS computer.
caisson evaluates it with nix-darwin's
`eval-config.nix` over the composed library, the way nix-darwin's
`darwinSystem` calls it. caisson adds to the modules what
`darwinSystem` adds: `nixpkgs.source` from the nixpkgs the
composition declares, no check of `NIX_PATH`, and the revision of the
nix-darwin source in the version of the system.

Like a NixOS configuration, a darwin configuration is evaluated per
system, for each system its parent evaluates its children for, and runs on the package
set selected for it (`defaultPkgs`, else the set named `default`),
which caisson hands to `nixpkgs.pkgs`. caisson defines
`nixpkgs.hostPlatform` as the system of the evaluation result, so a
module that sets another platform is a conflict of definitions. nix-darwin records no
nixpkgs revision for a package set it did not build itself, so the
system carries none, as with `darwinSystem` given `pkgs`.

A flake registers the nix-darwin configuration as `configs/darwin/macbook-1/default.nix`
and declares it with
`caisson.darwin.configurations.macbook-1 = lib.caisson.darwin.mkConfiguration { };`,
which finds the configuration by its name. It is published as
`darwinConfigurations.macbook-1`, the evaluated configuration with
`system` beside `config`, which is what `darwin-rebuild` reads.
`darwin-rebuild` without `--flake '.#<name>'` looks the nix-darwin
configuration up by the local host name of the computer, so we
recommend declaring a nix-darwin configuration under that name.

Every configuration evaluated per system has an evaluation result for
each system its parent evaluates its children for. A flake whose
`systems` hold both Linux and darwin systems therefore declares its
nix-darwin configurations under a configuration that narrows the
systems its children are evaluated for, such as a structural
configuration with `caisson.forChildren.systems = [ "aarch64-darwin" ];`,
and its NixOS configurations under a configuration narrowed to its
Linux systems.

A nix-darwin configuration activates the home-manager configurations
and the hjem configurations declared inside it, with the modules of
[`modules.darwin."caisson/default"`](#modulesdarwincaissondefault).
A home-manager configuration inside a nix-darwin configuration is
published as `<user>@<name>`, where `<name>` is the name of the
nix-darwin configuration, as a home-manager configuration inside a
NixOS configuration is. It gets `osClass = "darwin"` and the
nix-darwin configuration as `darwinConfig`, as home-manager's
nix-darwin module gives them.

caisson's tests evaluate a nix-darwin configuration on Linux and
compare its system with what `darwinSystem` builds from the same
module and package set. They also evaluate a nix-darwin configuration
with a home-manager configuration and a hjem configuration inside it,
and compare the manifest of the hjem configuration with the manifest
hjem's nix-darwin module makes. caisson's CI builds the systems of
both nix-darwin configurations on a macOS runner. Activation on a
running machine is not tested.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  darwin modules.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`:
  the arguments of `caisson.nixos.mkConfiguration`. `configModule`
  defaults to the configuration registered under its name in
  `configs/darwin`. `ecosystemSrc` is the nix-darwin flake or source
  tree, resolved from the composition under the name `nix-darwin` when
  absent.
- `mkTopConfiguration`: the same arguments; finalizes the
  configuration at a caisson top and returns the evaluation result, or the
  evaluation results by system where it is evaluated for several
  systems.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the call of `eval-config.nix` (`modules`, `specialArgs`).

### `caisson.home-manager` (module class `homeManager`)

- **Source:** `lib-overlays/home-manager/default.nix`
- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs?, osConfig?, check? }
  -> configuration`

  `mkConfiguration` builds a home-manager configuration: a
  configuration evaluated with home-manager's evaluator, the modules
  under `<ecosystemSrc>/modules`. A home-manager configuration is
  declared under `caisson.home-manager.configurations.<name>` in a
  module of any configuration, or finalized as a caisson top.
  `mkConfigurationWithEcosystemArgs` takes `ecosystemArgs` as well,
  which is how to pass home-manager's `lib` argument.

  A home-manager configuration is evaluated per system. A home-manager
  configuration declared inside a NixOS configuration is evaluated for
  the system of that configuration by default, and the NixOS
  configuration can list other systems with
  `caisson.forChildren.systems`. A home-manager configuration declared
  anywhere else is evaluated for each system the composition declares
  on `mkLib`, unless a configuration it is declared inside lists others
  the same way.

  `configModule` defaults to the configuration registered as
  `configs/home-manager/<name>`, where `<name>` is the name of the
  home-manager configuration. `home.username` defaults to the name the
  home-manager configuration is declared under, and a module of the
  home-manager configuration may set a different username.

  The home-manager configuration runs on the package set `defaultPkgs`
  selects (see `caisson.integrations.pkgSetOf`). A home-manager
  configuration constructed with no `defaultPkgs` and declared inside a
  NixOS configuration runs on the set of that NixOS configuration,
  unless the NixOS configuration sets `caisson.forChildren.defaultPkgs`.
  `pkgs` in the home-manager configuration is that set.
  The evaluation leaves out home-manager's nixpkgs module, as
  home-manager's NixOS module does under `useGlobalPkgs`, so
  `nixpkgs.config` and `nixpkgs.overlays` belong in the package
  config. The modules can also use any package set for that system by
  config name, through the `pkgSets` special argument.

  A home-manager configuration declared inside a NixOS configuration
  reads the result of the childless evaluation of that NixOS
  configuration. The integration hands the home-manager configuration
  the `config` of that evaluation result as the module argument
  `osConfig`, and the class of the NixOS configuration as `osClass`.
  These are the arguments home-manager's NixOS module passes to a
  home-manager configuration it embeds. The childless evaluation leaves
  out the configurations declared inside the NixOS configuration,
  because the home-manager configuration is one of them. A
  home-manager configuration with no NixOS configuration above it gets
  `osConfig = null`, as a home-manager configuration evaluated by
  home-manager alone does. An `osConfig` passed to `mkConfiguration`
  takes the place of the `config` of the NixOS configuration.

  Such a home-manager configuration also imports the home-manager
  module `nixos-parent` by default, which the NixOS configuration adds,
  and which sets the options of the home-manager configuration that
  come from the NixOS configuration. The home-manager `default` module
  gives every home-manager configuration `activation-drift`, which
  makes a home-manager configuration print a warning when it is
  activated on a system other than the system it was built for. The
  NixOS configuration activates the home-manager configuration with the
  NixOS module `home-manager-activation`. See
  [`modules.nixos."caisson/default"`](#modulesnixoscaissondefault-moduleshomemanagercaissonnixos-parent).

  A home-manager configuration that passes `moduleImports` selects all
  of its modules itself. Such a home-manager configuration gets
  `modules."caisson/nixos-parent"` and
  `modules."caisson/activation-drift"` only if its list names them.
  `extraModuleImports` adds to the default selection and keeps both.

  home-manager's legacy argument `nixosConfig` stays null. Its
  fontconfig module reads `nixosConfig.home-manager.useUserPackages`,
  an option that only home-manager's NixOS module declares, and
  caisson does not use that module.
- `mkTopConfiguration` takes the same arguments. It finalizes the
  home-manager configuration at a caisson top and returns the evaluated
  home-manager configuration with its `activationPackage`, which is
  what the home-manager CLI reads.
- A caisson top publishes home-manager configurations as
  `homeConfigurations.<name>`. A home-manager configuration declared
  inside a NixOS configuration is published under the name the
  home-manager configuration is declared under, `@`, and the name the
  NixOS configuration is declared under. The home-manager CLI looks up
  `$USER@$(hostname)`, so that is the name it finds when the two
  names are the user and the hostname. A home-manager configuration
  with no NixOS configuration above it is published under its name.

### `caisson.hjem` (module class `hjem`)

- **Source:** `lib-overlays/hjem/default.nix`

A hjem configuration is the files and packages of one user, written
with the options of hjem's user module (`files`, `xdg.config.files`,
`packages`, `directory`). hjem evaluates a user only inside its NixOS
and nix-darwin modules, as an entry of `hjem.users`. caisson evaluates
the user module itself, with the arguments those modules pass: hjem's
library as `hjem-lib`, the name the configuration is declared under as
`name`, the package set as `pkgs`, and, when a NixOS, nix-darwin or
system-manager configuration is above the hjem configuration, its
`config` as `osConfig` and its `options` as `osOptions`. A hjem
configuration with no such configuration above it gets neither, since
hjem evaluates a user nowhere else.

A hjem configuration is evaluated per system, once for each system its
parent evaluates its children for, and runs on the package set selected for it (`defaultPkgs`,
else the selection of the nearest configuration above, else the set
named `default`). `user` defaults to the name the configuration is
declared under, and `clobberFiles` defaults to false, as in hjem's NixOS
module.

A flake registers the user as `configs/hjem/alice/default.nix` and
declares it with
`caisson.hjem.configurations.alice = lib.caisson.hjem.mkConfiguration { };`,
which finds the configuration by its name. Its outputs are what hjem's
tools read:

| Output | Value |
| --- | --- |
| `manifest` | the version 3 manifest of the files of the user, as hjem's OS modules write it |
| `manifestFile` | that manifest as a JSON file, checked against hjem's schema with `cue vet` when it is built |
| `packages` | the `packages` of the user |
| `cli` | hjem's CLI, built from the hjem source the configuration is evaluated with |

A failed assertion of the user fails `manifest`, `manifestFile` and
`packages` with its message.

A caisson top publishes the configuration as `hjemConfigurations.alice`, with
`manifest` and `packages`. `hjem standalone switch --flake .` reads
`hjemConfigurations."$USER"` from the flake in the current directory, so
it finds the configuration of the user running it when the two names
are the same; `--flake-attr` names another attribute. The value of a hjem
configuration that is a caisson top has `manifest` and `packages` too, which is
what `hjem standalone switch --config` reads from a file.

**Inside a NixOS configuration.** A NixOS configuration activates the
hjem configurations declared inside it with
[`caisson/hjem-activation`](#modulesnixoscaissonhjem-activation), and
gives each of them the hjem module
[`caisson/nixos-parent`](#moduleshjemcaissonnixos-parent), which sets
`directory` from the account of the user in the NixOS configuration.
Such a hjem configuration also imports hjem's
`modules/nixos/systemd.nix` with the `utils` and options of the NixOS
configuration, as a user that hjem's NixOS module
embeds does, so it can declare systemd user units under
`systemd.services` and the other unit types. hjem's NixOS module is not
used.

**Inside a nix-darwin configuration.** A nix-darwin configuration
applies the hjem configurations declared inside it with the launchd
agent of
[`caisson/hjem-activation`](#modulesdarwincaissonhjem-activation), and
gives each of them the hjem module `caisson/darwin-parent`, which sets
`directory` from the account of the user in the nix-darwin
configuration. The agent module refuses a hjem configuration whose user
has no account there, or whose account sets no home directory.

**Inside a system-manager configuration.** A system-manager
configuration activates the hjem configurations declared inside it
with the same `caisson/hjem-activation` module and units as a NixOS
configuration, and
gives each of them the hjem module `caisson/nixos-parent`, which reads
the nearest NixOS or system-manager configuration above it. See
[`modules.systemManager."caisson/default"`](#modulessystemmanagercaissondefault).

caisson's tests compare the manifest of a hjem configuration inside a
NixOS configuration with the manifest hjem's NixOS module makes from the same
user module, and build its manifest file and the units that activate
it. Activation on a running machine is not tested.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  hjem modules.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`.
  `configModule` defaults to the configuration registered under its
  name in `configs/hjem`. `ecosystemSrc` is the hjem flake or source
  tree, resolved from the composition under the name `hjem` when
  absent.
- `mkTopConfiguration`: the same arguments; finalizes the configuration
  at a caisson top and returns its value, or the values by system where it is
  evaluated for several systems.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the call of `evalModules` (`modules`, `specialArgs`).
- `manifestOf : hjemLib -> config -> manifest`: the manifest of an
  evaluated user, from hjem's library and the `config` of the user.

### `caisson.home-manager-minimal` (module class `homeManager`, owned by `caisson.home-manager`)

- **Source:** `lib-overlays/home-manager-minimal/default.nix`

A second integration over the `homeManager` class: home-manager's
minimal evaluation, the module list that omits what a standalone
activation needs, which home-manager selects with its `minimal` flag.
It holds constructors only. The class, its registration form
(`caisson.home-manager.mkModule`), its framework module and its
default default belong to the home-manager integration, and the
configuration it builds comes from `caisson.home-manager.configuration`;
composing it needs the home-manager integration composed beside it.

- `mkConfiguration` takes the arguments of
  `caisson.home-manager.mkConfiguration` and returns the same result.
  The configuration is a home-manager configuration: it is declared
  under `caisson.home-manager.configurations` and published under
  `homeConfigurations`.
- `mkTopConfiguration` takes the same arguments and returns the
  evaluated home-manager configuration.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`.

### `caisson.nixpkgs` (module class `nixpkgsConfig`)

- **Source:** `lib-overlays/nixpkgs/default.nix`

The nixpkgs integration builds package sets from package configs. A
package config is a module evaluation of the class nixpkgs evaluates
`pkgs/top-level/config.nix` under: nixpkgs' options (`allowUnfree`
and the rest) sit at the top level, as upstream declares them, and
caisson's sit under `caisson.nixpkgs`. Its module lives at
`configs/nixpkgs/<name>/default.nix`, and further modules of
the class are registered under `modules/nixpkgsConfig/<name>`.

#### `mkConfiguration`

```
lib.caisson.nixpkgs.mkConfiguration :
  { configModule  ? null : module      # the config's module
  , moduleImports ? null : registry -> listOf module
  , ecosystemSrc  ? null : dependencies -> path  # the nixpkgs source tree for this config
  } -> configuration
```

Declares a package config, in `mkLib`'s `pkgSets`. `configModule`
defaults to the configuration registered under the name the config is
declared under (`lib.caisson.configs.nixpkgs.<name>`), and
a config with neither evaluates with no module of the flake.
`moduleImports` selects from the `nixpkgsConfig` module registry and
defaults to every entry named `default`. `ecosystemSrc` is a function
of `dependencies` returning the nixpkgs source tree for this config, replacing
the `nixpkgs` key for this evaluation and nothing else; a value given
in place of the function is refused. A config on another nixpkgs
revision writes
`ecosystemSrc = dependencies: dependencies.nixpkgs-stable;`. When
`ecosystemSrc` is absent, the source tree resolves from the composition's
declarations (see
[Ecosystem sources](../concepts/ecosystem-sources.md)).

It returns a configuration: a function `{ name, parent }: manifest`
that `mkLib` calls. The manifest has `type = "nixpkgs"`, the config's
`name`, its `systems`, the evaluation result as `value`, the config handed
to nixpkgs as `config`, and one package set per system under
`children.nixpkgs.<system>`, whose `value` is the set.

These options under `caisson.nixpkgs` declare the sets:

- `caisson.nixpkgs.systems`: the systems to build a set for. It
  defaults to the `systems` declared on `mkLib`; a config that ends up
  with no systems is an error saying to declare them.
- `caisson.nixpkgs.overlays`: the package overlay registry entries the
  sets apply, each after the entries it imports and each key once. It
  defaults to every entry named `default` or `<project>/default`, and
  a definition replaces that default.
- `caisson.nixpkgs.extraOverlays`: entries applied in addition to
  `overlays`, whichever selection that is. A config that adds an entry
  with it keeps the default:
  `caisson.nixpkgs.extraOverlays = [ lib.caisson.pkgOverlays.<name> ];`.

caisson instantiates the sets itself, without going through
`pkgs/top-level/default.nix`: it boots the stdenv stages and
`stage.nix` on the composed library with `pkgsManifest` filled in, so
`pkgs.lib` is the library the config is declared under and
`pkgs.lib.caisson-core.pkgsManifest` is the set's manifest. The
derivations are those `import nixpkgs { system; config; overlays; }`
produces. `mkConfigurationWithEcosystemArgs` takes `ecosystemArgs` as
well, merged into every instantiation (`crossSystem`,
`crossOverlays`, `stdenvStages`).

#### `mkConfigurations`

```
lib.caisson.nixpkgs.mkConfigurations :
  { moduleImports ? null; ecosystemSrc ? null; } -> attrsOf configuration
```

Declares a package config for every configuration registered in
`configs/nixpkgs`, by its name, each as `mkConfiguration`
builds it without `configModule`. The arguments apply to all of them.
`pkgSets = lib: lib.caisson.nixpkgs.mkConfigurations { };` is the
usual declaration, and it is the `pkgSets` that
[`conventions`](#conventions) gives; a flake that wants only some
configs, or a config that differs, declares them with `mkConfiguration`. `mkIntegration`
generates this function for every integration whose
`mkConfiguration` finds its module by name.

#### `mkTopPkgSet`

```
lib.caisson.nixpkgs.mkTopPkgSet : manifest -> pkgs
```

Turns a package config into what the legacy readers take, for a
repository that is a package set. Its `default.nix` ends with
`lib.caisson.nixpkgs.mkTopPkgSet lib.caisson.nixpkgs.pkgSets.default`.

The result is the set for the current system, with a `__functor`
that takes the legacy arguments and returns the set for the system
asked for. Nix auto-calls a lambda and not a functor, so
`nix-build -A hello` indexes the set, and
`import ./. { system = "aarch64-linux"; }` calls it.

- `system` defaults to `builtins.currentSystem`. Pure evaluation has
  none: the result is then the functor alone, and a call has to pass
  `system`. A system the config builds no set for is refused, with
  the systems it does build.
- `overlays` are applied over the config's selection, through the
  set's `appendOverlays`.
- `config` must be empty. The nixpkgs config is the package config,
  declared in `configs/nixpkgs/<name>`.

The set carries its manifest in `pkgs.lib.caisson-core.pkgsManifest`,
whose parent is the config, so nothing else is added to it.

#### `traced`, `traceChainOf`

```
<package config manifest>.traced.children.nixpkgs.<system>.value : pkgs
lib.caisson.nixpkgs.traceChainOf : drv -> nullOr (listOf step)
step = { step : "callPackage" | "override" | "overrideAttrs" | "overrideDerivation";
         drvPath : str; from : nullOr str;
         touched : nullOr (listOf str); position : nullOr { file; line; };
         # on the callPackage step:
         file : nullOr str; resolved : listOf str; set : { config : str; system : str; }; }
```

How each package of a package set was made. nixpkgs keeps no link
from the result of an override to what it overrode, so the trace is
recorded while a set is built. The manifest of a package config holds
`traced`: the same sets, built on the same lib with `callPackageWith`
replaced by a version that records each call. Only an inspection reads
it, so an ordinary evaluation builds no traced set.

In a traced set, every derivation a `callPackage` returns carries
`caissonTrace`, and so does every derivation its `override`,
`overrideAttrs` and `overrideDerivation` return. Each record names the
step, the derivation it was applied to, the names the step was given,
and the position of the argument set the caller wrote. The
`callPackage` at the bottom also names the file of the package
function, the arguments it took from the scope, and the set. The trace
is attributes beside the derivation, so a traced package has the
`drvPath` of the same package untraced.

`traceChainOf` reads a trace as plain data, from the last step down to
the `callPackage`, with each derivation given by its `drvPath`. It
gives null for a value that carries no trace. For a `hello` made by
`(hello.override { }).overrideAttrs (_: { pname = "hello-traced"; })`
in the traced set of the `default` config, the steps are
`overrideAttrs`, `override` and `callPackage`, and the last names
`pkgs/by-name/he/hello/package.nix` and `{ config = "default"; system
= "x86_64-linux"; }`.

#### `pkgSets`

```
lib.caisson.nixpkgs.pkgSets : attrsOf manifest     # the package configs, by name
```

`pkgSets` is read from the manifest. It holds the package configs
`mkLib` recorded, by name.

#### Overlay constructors and types

- `mkScope : pkgs -> (callPackage -> attrs) -> scope`: a
  `makeScope` wrapper handing the scope function its `callPackage`.
- `mkPackagesOverlay : pkgsFn -> name -> overlayFn`: turns a scope
  function (or path; optionally taking the named arguments
  `{ callPackage, lib }`) into an overlay that merges the
  scope under attribute `name`. The function reads the pinned trees of
  the composition as `lib.caisson.dependencies.<name>`.
- `mkPolyfillOverlay : overlayFn -> name -> overlayFn`: wraps an
  overlay (or path; optionally taking the named argument `{ lib }`)
  for registration alongside package overlays, and the overlay
  function reads the pinned trees as `lib.caisson.dependencies.<name>`.
  The name is ignored.
- `types.nixpkgsOverlay`, `types.nixpkgs`: option types.

### `caisson.caisson-colmena` (module class `caisson-colmena`)

- **Source:** `lib-overlays/caisson-colmena/default.nix`

`caisson-colmena` is the native colmena integration, and the integration we
recommend for writing new configurations. Its nodes are NixOS
configurations declared like any other, so they share modules through
the registry and through structural groups, and they take their
package sets from caisson's package configs. The integration named
`colmena`, below, exists for porting a hive written for colmena as it
is.

A colmena configuration is a module of the `caisson-colmena` class, a
class caisson defines itself, since colmena's hive format is not a
module class; the class carries the `caisson-` prefix because the bare
name is not caisson's to claim. The integration is not compatible with
the hive format colmena evaluates (`makeHive`, `defaults`, `meta.nixpkgs`). The
word hive names only the output colmena's CLI reads.

A colmena configuration declares `meta` (`name`, `description`,
`machinesFile`, `allowApplyAll`), and the nodes colmena deploys, as
NixOS configurations under `caisson.nixos.configurations.<name>`, the
way any configuration declares them:

```nix
caisson.caisson-colmena.configurations.colmenaHive = lib.caisson.caisson-colmena.mkConfiguration {
  configModule = { lib, ... }: {
    meta.allowApplyAll = false;
    caisson.nixos.configurations.nas-1 = lib.caisson.nixos.mkConfiguration {
      configModule = { deployment.targetHost = "nas-1.lan"; /* ... */ };
    };
  };
};
```

The nodes are the NixOS configurations the colmena configuration passes
up, each under the name it is published under. The default module of
the class adds caisson's NixOS module `colmena-deployment` to the
default selection of the NixOS configurations declared inside it. That
module declares colmena's `deployment` options and imports colmena's
modules for assertions and keys, from the colmena source the
composition declares or pins under the name `colmena`. A NixOS
configuration that passes `moduleImports` lists the module itself, as
`caisson/colmena-deployment` in a flake that lists caisson in
`projects`.

The integration reads `deployment` back from each node and builds the
hive: `__schema`, `nodes`, `toplevel`, `deploymentConfig`,
`evalSelected` and the other attributes colmena's CLI reads. A
`deployment.targetHost` the node leaves at `null` is the node's name in
the hive. The hive refuses a node that declares no `deployment`
options, and a node whose name colmena's `--on` filter could never
select: a name containing a comma, starting with `@`, or empty. A node
is a single evaluation result, so the hive also refuses a NixOS configuration
evaluated per system for more than one system, such as a NixOS
configuration inside a colmena configuration that sets `caisson.forChildren.systems` to two systems.
The message names the configuration and its systems. Names
colmena's hive format reserves (`meta`, `defaults`, `network`) are
ordinary names. The schema version is asserted against the `makeHive`
of the colmena source, so a colmena revision that moves it fails at
evaluation.

A colmena configuration is published as `colmenaHive`, an output that
holds a single value, so the colmena configuration declared under the
name of that output, `colmenaHive`, fills it, and another name is
refused there. Its nodes
are published as `nixosConfigurations.<name>` as well, from the same
evaluation result, so `nixos-rebuild` and `colmena apply` build the
same system.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  colmena modules.
- `mkConfiguration : { configModule?, pkgSets?, defaultPkgs?,
  ecosystemSrc?, moduleImports?, extraModuleImports?, specialArgs? }`:
  a colmena configuration, a function of `{ name, parent }`, finalized
  by the configuration that declares it under
  `caisson.caisson-colmena.configurations.<name>`. `configModule` defaults to
  the configuration registered under its name in `configs/caisson-colmena`.
  `ecosystemSrc` selects the colmena flake from the dependencies passed
  to mkLib (`dependencies: dependencies.colmena`), and is resolved from
  the composition when absent; the NixOS configurations declared inside
  read the colmena source of the caisson top for their `deployment`
  options. `pkgSets.pkgs` is used by `colmena eval` (`introspect`)
  and nothing else.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call (`class`, `modules`,
  `specialArgs`).
- `metaOptions`, `hiveOf`, `exportsTo`, `ecosystemSrcOf`: the `meta`
  options, the hive built from an evaluated colmena configuration, how
  a colmena configuration is published, and the resolution of the
  colmena source. The upstream-compatible `colmena` integration builds
  on them.

### `caisson.colmena` (module class `colmena`)

- **Source:** `lib-overlays/colmena/default.nix`

`colmena` is the upstream-compatible colmena integration. It is there
so that a hive written for colmena can move to caisson as it is, and so
that modules written for colmena's evaluator can be used with caisson:
a project with many of them can port without rewriting them. For a new
configuration, we recommend `caisson-colmena`, which works like the
other caisson integrations. It gives up compatibility with Nix code
written for colmena to do that: a hive file or a module written for
colmena's evaluator does not work with it. It keeps compatibility with
colmena's CLI, which deploys from `colmenaHive` either way.

It takes a hive in the format colmena reads: `meta` (or `network`, its
older name), `defaults`, and a module or list of modules per node. Each node
becomes a caisson NixOS configuration declared inside the colmena
configuration, and is published as `nixosConfigurations.<node>`:

```nix
caisson.colmena.configurations.colmenaHive = lib.caisson.colmena.mkConfiguration {
  hive = {
    meta.nixpkgs = pkgSets.default;
    defaults = { name, ... }: { networking.hostName = name; };
    nas-1 = ./hosts/nas-1.nix;
  };
};
```

A node is built as colmena builds it: from colmena's deployment,
assertion and key modules, the `defaults` of the hive and the modules
of the node, with the special arguments `name`, `nodes`,
`meta.specialArgs` and `meta.nodeSpecialArgs.<node>`. With `name`
given, `deployment.targetHost` defaults to the name of the node, as in
colmena. `nodes` holds every node by name, the node that reads it
included. Each node in it is a NixOS configuration declared inside
the colmena configuration, as caisson evaluates it. A node reads them
through the full evaluation of the colmena configuration, since the
colmena configuration sets
`caisson.forNearestChildren.unsafeCrossChildReferences.nixos`. A node
inside a structural group or a disk layout declared inside the colmena
configuration therefore gets them too. Two nodes that read each other in a loop are a Nix infinite
recursion, as they are in colmena.

A node runs on `meta.nodeNixpkgs.<node>`, else `meta.nixpkgs`, else the
package set caisson selects for it. Those values are package sets
already built, such as caisson's package sets; a path to nixpkgs, a
nixpkgs function or an uninitialized flake input is refused. The set is
handed to NixOS whole, so its overlays and its config are those it was
built with. As a caisson NixOS configuration, a node also gets the
framework modules and the default selection of caisson's NixOS
integration.

For a hive with nothing caisson adds to it, each node builds the same
system as colmena builds from the same hive. The colmena configuration
builds its hive from the NixOS configurations it passes up, as
caisson-colmena does, and is published as `colmenaHive`.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  modules of the colmena class.
- `mkConfiguration : { hive, pkgSets?, defaultPkgs?, ecosystemSrc?,
  moduleImports?, extraModuleImports?, specialArgs? }`: a colmena
  configuration, a function of `{ name, parent }`, finalized by the
  configuration that declares it under
  `caisson.colmena.configurations.<name>`. `hive` is an attribute set,
  or a function returning one, as colmena accepts. `defaultPkgs`
  selects the package set of a node the hive names none for.
  `pkgSets.pkgs` serves `colmena eval`, else `meta.nixpkgs`.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call of the colmena configuration.

### `caisson.caisson-nixops4-composite` (module class `caisson-nixops4-composite`)

- **Source:** `lib-overlays/caisson-nixops4-composite/default.nix`

`caisson-nixops4-composite` and `caisson-nixops4-resource` are the
native NixOps4 integrations. We recommend them for writing new
deployments. The integration named `nixops4`, below, exists for
porting a deployment written for NixOps4 as it is.

NixOps4 deploys from a root component. A component is a resource or a
composite. A resource is one real thing a provider creates, updates
and deletes. It has `inputs`, which the provider receives, and
`outputs`, which the provider reports back after an apply. A composite
holds further components as its members. NixOps4 evaluates the root
when it deploys, and again each time it learns the outputs of a
resource. A component can therefore read the outputs of another, and
a composite can compute its members from them.

A composite and a resource are deferred configurations (see
[Deferred configurations](#deferred-configurations)). Their args are
`outputValues` and `resourceProviderSystem`. `resourceProviderSystem`
is the system NixOps4 runs providers on. For a composite,
`outputValues` holds the outputs of its members, by member name. For a
resource, `outputValues` holds the outputs of the resource. Nothing in a
deployment is evaluated at flake time, so a NixOS configuration
deployed through NixOps4 is not published as `nixosConfigurations`.

The root of a deployment is the composite declared under the name
`nixops4` where no composite holds it. Its members are the composites
and resources declared inside it. A resource may hold the caisson
configurations it deploys, such as a NixOS configuration. A caisson top
declares the root with

```nix
caisson.caisson-nixops4-composite.configurations.nixops4 =
  lib.caisson.caisson-nixops4-composite.mkConfiguration { };
```

and the flake registers its module as
`configs/caisson-nixops4-composite/nixops4/default.nix`:

```nix
{ lib, ... }:
{
  caisson.caisson-nixops4-resource.configurations.nas-1 =
    lib.caisson.caisson-nixops4-resource.mkConfiguration { };
}
```

The resource `nas-1` takes its module from
`configs/caisson-nixops4-resource/nas-1/default.nix`, and the NixOS
configuration declared inside it takes its module from
`configs/nixos/nas-1/default.nix`:

```nix
{ lib, ... }:
{
  ssh.hostPublicKey = "ssh-ed25519 AAAA...";
  caisson.nixos.configurations.nas-1 = lib.caisson.nixos.mkConfiguration { };
}
```

The root is published as the flake output `nixops4`, which the NixOps4
command reads. The output holds a single value, so a composite
declared under another name where no composite holds it is refused
there. A composite declared inside another composite is a member and
is not published. The output holds `_type = "nixops4Component"`,
`rootFunction` and `getProviders`, as NixOps4's `mkRoot` returns them.
Only NixOps4 calls `rootFunction`. It takes the `outputValues` and the
`resourceProviderSystem` NixOps4 passes, finalizes the root with them,
and returns the export of the root. `getProviders { system }`
finalizes the root with the system alone. It builds the providers the
root declares, as NixOps4's `getProviders` does. Reading an output
there fails, as it does in NixOps4. Providers declared inside the
root are not built there, and NixOps4 builds none of them there
either.

A composite finalizes each member once, with that member's part of its
args. A member `x` receives `outputValues.x` of the composite as its
`outputValues`, and the `resourceProviderSystem` of the composite. The
manifest of a finalized composite holds the manifests of its members
under `children`, by integration and then name. A tool that walks the
tree of manifests ahead of time, such as topside, therefore finalizes only the
entry of the root. What NixOps4 reads of a composite is its export,
which holds the exports of its members by name.

A composite declares providers with the `providers` option of NixOps4.
Its module reads its members through the `members` module argument.
`members.<name>.outputs` holds the outputs of the member, from the
args of the composite. `members.<name>.absoluteMemberPath` holds the
member path, which NixOps4's `state` option takes. Both come from the
args and the names the members are declared under. The config of a
member is not reachable through `members`. A member reads the result
of the childless evaluation of its composite, as every configuration
reads the result of the childless evaluation of its parent. Data the members share is therefore
declared on the composite. A composite connects one member to another
by setting an option of a member from `members` in the module it gives
that member.

The modules of a composite receive the deploying system as the special
argument `resourceProviderSystem`. A composite has no `type` and no
resource options. A composite that sets them is refused where it sets
them, as an undeclared option. A name declared both as a composite and
as a resource is refused, since NixOps4 holds one member under a name.

The `argsNeeded` of a composite names `resourceProviderSystem`, which
is cacheable. By member name, it names the outputs each member names
in turn. An output is cacheable when its resource lists it in
`cacheableOutputs`. The name and the kind of a member must not depend
on args. A composite whose members, or their kinds, read `members` or
outputs fails with an error that names the composite. The
`outputsSkeleton` of a resource must not read the outputs of that
resource, and a resource that does fails with an error that names it.
It may read the outputs of another member.

The root gives `discoverArgs`, which reads the outputs NixOps4
recorded. It reads the `state` option of each resource of the
deployment, which names the resource that holds the state of that
resource. When no resource sets `state`, `discoverArgs { system }`
returns null. Otherwise it returns a program built for `system`, the
system of the tool that asks. The program runs `nixops4 state dump`
for each resource that holds state, in the working directory, which
NixOps4 finds the flake from. It passes the arguments it was given on to
NixOps4, such as `--override-input`. It prints the outputs NixOps4
recorded as `outputValues`, with the system as
`resourceProviderSystem`. Only resources with a state have recorded
outputs. A composite declared inside the root gives no discovery program.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  modules of the caisson-nixops4-composite class.
- `mkConfiguration : { configModule?, defaultPkgs?, ecosystemSrc?,
  moduleImports?, extraModuleImports?, specialArgs? }`: a deferred
  configuration. Declared under the name `nixops4` where no composite
  holds it, it is the root, finalized when NixOps4 calls
  `rootFunction`. Declared under
  `caisson.caisson-nixops4-composite.configurations.<name>` of a
  composite, it is a member, finalized by that composite.
  `configModule` defaults to the configuration registered under its
  name in `configs/caisson-nixops4-composite`. `defaultPkgs` selects
  the package set the composite and its members run on. `ecosystemSrc`
  is the NixOps4 flake, resolved from the composition under the name
  `nixops4` when absent.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call of the composite last.
- `mkCompositeConfiguration`: the builder the `nixops4` integration
  builds its composites with, over another class, other base modules
  and another `members` argument.

### `caisson.caisson-nixops4-resource` (module class `caisson-nixops4-resource`)

- **Source:** `lib-overlays/caisson-nixops4-resource/default.nix`

A resource of a NixOps4 deployment. A resource is a member of the
composite it is declared inside, and a deferred configuration like
the composite. The composite finalizes it with its part of the args of
the composite. A resource is evaluated with NixOps4's resource options
(`inputs`, `outputs`, `state` and the rest), its `type` option and its
`providers` option. `type` is a resource type of a provider, such as
`providers.local.exec`.

A resource reads its outputs as `config.outputs`, which holds the
`outputValues` its composite gives it. An output NixOps4 has not
passed fails when it is read, and the error names the output.
`absoluteMemberPath` holds the member path of the resource, built from
the names the components are declared under. A resource receives no
`members` module argument. What a resource reads of the other members
of its composite, the composite sets in the module it gives the
resource. A resource holds no NixOps4 members. A resource that sets
`members` is refused where it sets it.

`cacheableOutputs` lists the outputs of the resource that a tool which
evaluates the deployment ahead of time may keep in a cache only its
user can read. NixOps4 marks no output as secret, so an output is not
cacheable unless it is listed. The `argsNeeded` of a resource names
`resourceProviderSystem` and one arg for each output in the
`outputsSkeleton` of the resource.

A resource may hold caisson configurations declared inside it. NixOps4 does
not see them. A module of the class turns them into the inputs of the
resource. The NixOS adapter is registered as `nixos` in the class, and
the default module of the class selects it. It deploys the NixOS
configuration that belongs to a resource as the NixOS resource of
nixops4-nixos does. That NixOS configuration is declared inside the
resource, directly or inside a structural group or a disk layout
declared inside it; a NixOS configuration declared inside that NixOS
configuration does not belong to the resource. The adapter reads it
from the configurations the resource passes up, so the
`caisson.<integration>.exported` selectors of the resource decide
which it sees. It makes the resource an `exec` resource of
NixOps4's `local` provider, unless the resource sets `type` itself.
The inputs of that resource copy the toplevel to the computer the
configuration describes with `nix copy` and run its
`bin/apply switch` over SSH. The SSH settings
take the names nixops4-nixos gives them. `ssh.host` is the host, and
it defaults to the name of the resource. `ssh.user` is the user, and
it defaults to `root`. `ssh.hostPublicKey` is the only key the SSH
client accepts for the host. The other settings are `ssh.opts`,
`copy.substituteOnDestination` and `sudo.enable`.
`nixos.configuration` is the NixOS configuration as caisson evaluated
it. The shell that runs the script is `bash` from the package set
caisson selects for the resource, for the deploying system. A resource
deploys a single evaluation result of a single NixOS configuration,
and the adapter refuses more, naming the path of each.

The default module of the class also adds caisson's NixOS module
`nixops4-apply` to the default selection of the nearest NixOS
configurations declared inside a resource. That module imports the `apply`
NixOS module of nixops4-nixos, which adds `bin/apply` to the toplevel,
from the source the composition declares or pins under the name
`nixops4-nixos`. A NixOS configuration that passes `moduleImports`
lists the module itself, as `caisson/nixops4-apply` in a flake that
lists caisson in `projects`. Inside a resource, a NixOS configuration
and the home-manager configurations in it keep their markers and drift
checks as anywhere else. Composites and resources have none.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  modules of the caisson-nixops4-resource class.
- `mkConfiguration : { configModule?, defaultPkgs?, ecosystemSrc?,
  moduleImports?, extraModuleImports?, specialArgs? }`: a deferred
  configuration, finalized by the composite that declares it under
  `caisson.caisson-nixops4-resource.configurations.<name>`.
  `configModule` defaults to the configuration registered under its
  name in `configs/caisson-nixops4-resource`. `defaultPkgs` selects
  the package set the configurations declared inside the resource run on.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call of the resource last.
- `mkResourceConfiguration`: the builder the `nixops4` integration
  builds its resources with.
- `ecosystemSrcOf`, `pkgsFor`, `nixosConfigurationOf`, `absoluteMemberPathOf`,
  `discoverArgsOf`, `systemArg` and the other helpers the composite
  integration, the `nixops4` integration and the NixOS adapters build
  on.

### `caisson.nixops4` (module class `nixops4Component`)

- **Source:** `lib-overlays/nixops4/default.nix`

`nixops4` is the upstream-compatible NixOps4 integration. Its
configuration's module is a root module of a deployment as NixOps4
users write root modules for NixOps4's `mkRoot`, of NixOps4's class
`nixops4Component`. caisson evaluates every component. A nixops4
configuration is the root composite of the deployment, a deferred
configuration as a native composite is. Declared under the name
`nixops4`, it is published as the `nixops4` output, as the native root
is:

```nix
caisson.nixops4.configurations.nixops4 = lib.caisson.nixops4.mkConfiguration { };
```

Here the flake registers the root module as
`configs/nixops4/nixops4/default.nix`, which the configuration takes
because it is declared under that name. A deployment written as a list
of root modules passes `configModule.imports = [ … ];`.

Each component is evaluated with NixOps4's class name, so a module
that sets `_class = "nixops4Component"` loads. Each component has
NixOps4's resource, `type` and `providers` options. A composite
declares `members` again, as `lazyAttrsOf deferredModule`, and decides
what each member becomes with the test NixOps4 applies. A member whose
`resourceType` is defined, which setting `type` does, becomes a
caisson-nixops4-resource configuration declared inside the composite. Any
other member becomes a caisson-nixops4-composite configuration. Both
are evaluated with the class `nixops4Component`. A member that sets
`type` and also declares members is refused, where NixOps4 drops the
members.

The `members` module argument and `config.members` of a composite hold
the configs of its members, as NixOps4 gives them. Upstream code that
reads `members.db.outputs.address` or `config.members.db.outputs.address`
works, and so does `state = members.state`. A composite reads the
configs of its members through its full evaluation, so every composite
sets `caisson.forDirectChildren.unsafeCrossChildReferences.nixops4Component`.
In a resource, `members` is empty, as it is in NixOps4.

A member that imports the NixOS resource module of nixops4-nixos gets
its `nixos.module` evaluated as a caisson NixOS configuration declared
inside it, under the name of the member. Its special arguments are
`nixos.specialArgs`. The `nixosSystem` call of nixops4-nixos does not
evaluate it. The module `nixos` of the `nixops4Component` class makes
`nixpkgs.lib.nixosSystem` return that configuration instead. The
shell of its deploy script comes from the package set caisson selects.
For a module with nothing caisson adds to it, the NixOS configuration
builds the system NixOS builds from the same module and the `apply`
module of nixops4-nixos.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  modules of the `nixops4Component` class.
- `mkConfiguration : { configModule?, specialArgs?, cacheableOutputs?,
  defaultPkgs?, ecosystemSrc?, moduleImports?, extraModuleImports? }`:
  the root composite of a deployment, a deferred configuration of
  class `nixops4Component`, declared as
  `caisson.nixops4.configurations.nixops4`. `configModule` is the
  module of the root component, a root module as `mkRoot` takes root
  modules, and defaults to the configuration registered under its name
  in `configs/nixops4`. `specialArgs` reaches
  every component. `cacheableOutputs` is the allow-list of outputs a
  tool may cache, by member path, the names from the root joined with
  `.`. The allow-list `{ "web.address" = [ "stdout" ]; }` lets a tool
  cache the output `stdout` of the member `address` of the composite
  `web`. `moduleImports` selects over the `nixops4Component` class of
  the registry for the root. The root gives its discovery program as a
  native root does.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`.

### `caisson.caisson-disko` (module class `caisson-disko`)

- **Source:** `lib-overlays/caisson-disko/default.nix`

`caisson-disko` is the native disko integration, and the integration we
recommend for new configurations. A disko configuration is a disk
layout, and the NixOS configurations installed onto it are declared
inside it. Those NixOS configurations get the file systems, boot
settings and swap the layout produces. The scripts that format and
destroy the disks are outputs of the layout. The layout and each
NixOS configuration installed onto it are separate configurations, and
a layout can hold several NixOS configurations. The integration named
`disko`, below, is disko's two forms, where a NixOS configuration and
its layout are a single configuration or the layout stands alone.

A disko configuration is a module of the `caisson-disko` class. It sets
`disko.devices`, disko's grammar for the disks, typed with disko's type
library from the disko source the composition declares or pins under
the name `disko`. It declares the NixOS configurations installed onto
the layout under `caisson.nixos.configurations.<name>`, the way any
configuration declares them, and it may declare none, as for a data
array:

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
  caisson.nixos.configurations.nas-1 = lib.caisson.nixos.mkConfiguration { };
}
```

and declares it where it belongs, here at the top of its flake.
`mkConfiguration` without `configModule` takes the configuration
registered under the name it is declared under:

```nix
caisson.caisson-disko.configurations.nas-1 = lib.caisson.caisson-disko.mkConfiguration { };
```

The layout is evaluated with an `evalModules` call in caisson over
`disko.devices`, the framework modules, the selection and the
configuration's module. The class also declares `assertions`, a list of
`{ assertion, message }` as in NixOS. A module of the class refuses a
layout with an assertion that is false, and every output of the layout
then fails with the messages of those assertions.

The outputs are the layout product:

- `serializableLayout`: the device tree as data, with disko's internal
  attributes and functions left out.
- `layoutHash`: the sha256 of `serializableLayout` as JSON, the
  identity of the disks the layout describes.
- `nixosConfig`: the NixOS settings the devices produce, `fileSystems`,
  `boot` and `swapDevices`, each a definition for a NixOS option.
- `meta`: disko's record of which device depends on which.
- `scripts`: by system, the scripts disko makes from the layout:
  `format`, `mount`, `unmount`, `destroy`, `formatMount`,
  `destroyFormatMount`, and each of them without its dependencies
  (`formatNoDeps` and so on).
- `packages`: by system, the packages the scripts run.
- `rootMountPoint`: the directory the mount script mounts the layout
  under.

The systems of `scripts` and `packages` are the systems the NixOS
configurations declared beside the layout are evaluated for, and a
layout declared inside a NixOS configuration has the system of that
NixOS configuration. On each system the scripts are built with the
package set the layout selects, as a NixOS configuration selects its
set: the set `defaultPkgs` picks where the layout is constructed, else
the selection of the nearest configuration above, else the set named
`default`.

The integration's default check is `format`, category `build`: the
format script of the layout builds, for each system. A layout turns it
off with `caisson.checks.format.enable = false`.

The default module of the class adds caisson's NixOS module
`caisson-disko-layout` to the default selection of the NixOS
configurations declared inside the layout. That module defines
`fileSystems`, `boot` and `swapDevices` from the layout's
`nixosConfig`, at default priority, and refuses a layout that produces
settings under any other key. A NixOS configuration that passes
`moduleImports` lists the module itself, as
`caisson/caisson-disko-layout` in a flake that lists caisson in
`projects`. A module of a NixOS configuration that needs more of its
layout reads it as `lib.caisson-core.evalManifest.nearest.caisson-disko`.

A layout passes up its NixOS configurations under the names they are
declared with. So the NixOS configuration declared as `nas-1` inside
the layout `nas-1` is published as `nixosConfigurations.nas-1`, and is
the node `nas-1` of a colmena configuration that declares the layout.

Where a layout holds a single NixOS configuration, we recommend naming
the NixOS configuration after the layout. The layout's module declares
it under the layout's name, read from the manifest, and caisson's
default NixOS module sets the host name to the name the NixOS
configuration is declared under:

```nix
{ lib, ... }: {
  caisson.nixos.configurations.${lib.caisson-core.evalManifest.name} =
    lib.caisson.nixos.mkConfiguration { };
}
```

`mkConfiguration` without `configModule` takes the NixOS configuration
registered under the name it is declared under. So the layout `nas-1`
holds the NixOS configuration registered as `configs/nixos/nas-1`, and
publishes it as `nixosConfigurations.nas-1`, whose host name is `nas-1`
unless its modules set another.

A disko configuration is published as `diskoConfigurations.<name>`, in
the form disko's CLI reads: `{ disko.devices = <serializableLayout>; }`.
disko's CLI evaluates it again with disko's evaluator, so
`disko --mode format --flake '.#nas-1'` formats the disks the layout
describes.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  modules of the caisson-disko class.
- `mkConfiguration : { configModule?, pkgSets?, defaultPkgs?,
  ecosystemSrc?, moduleImports?, extraModuleImports?, specialArgs?,
  rootMountPoint?, checked? }`: a disko configuration, a function of
  `{ name, parent }`, finalized by the configuration that declares it
  under `caisson.caisson-disko.configurations.<name>`. `configModule`
  defaults to the configuration registered under its name in
  `configs/caisson-disko`. `ecosystemSrc` selects the disko source, a
  disko flake or source tree, from the dependencies passed to mkLib
  (`dependencies: dependencies.disko`), and is resolved from the
  composition when absent. `defaultPkgs` selects the package set the
  scripts are built with and the NixOS configurations declared inside
  run on. `rootMountPoint` defaults to `/mnt`. `checked` says whether
  the scripts are checked with shellcheck when they are built, and
  defaults to false.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call.
- The namespace also carries what the upstream-compatible `disko`
  integration builds on. `ecosystemSrcOf` resolves the disko source,
  `diskoLibOf` builds disko's type library from a source, and
  `devicesOptions` is the module that declares `disko.devices`.
  `layoutOf` makes the layout product of an evaluated layout,
  `pkgsBySystemOf` picks the package set of its scripts for each
  system, `checkDeclarationsOf` reads the checks it declares for each
  system, and `checks` is its default check, `format`. `exportsTo`
  says how a layout is published.

### `caisson.disko` (module class `disko`)

- **Source:** `lib-overlays/disko/default.nix`

`disko` is the upstream-compatible disko integration. disko has two
forms, and caisson supports each as disko has it, so a layout or a
NixOS configuration written for disko is used with caisson as it is.

- **A standalone layout.** A disko configuration is a module of the
  `disko` class: what a file written for disko's `diskoConfigurations`
  sets, `disko.devices`, is its module as it is. It is published as
  `diskoConfigurations.<name>`, which disko's CLI formats and mounts
  with `disko --flake .#<name>`.
- **A NixOS configuration that includes its layout.** A NixOS
  configuration that selects caisson's NixOS module `disko` and writes
  its layout as `disko.devices` is disko's NixOS form, with the NixOS
  configuration and its layout in a single configuration. `disko-install`, the image builder and
  the install test read this form.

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
`caisson.disko.configurations.data-array = lib.caisson.disko.mkConfiguration { };`.

The layout is evaluated as disko evaluates a standalone layout:
`evalModules` over `disko.devices`, typed with disko's type library,
with the framework modules, the selection and the configuration's
module beside it. The outputs are the layout product of
`caisson-disko`, without assertions, with the scripts and their
packages by system, and the default check is `format`, as there.

The NixOS module `disko` imports disko's NixOS module, from the disko
source the composition declares or pins under the name `disko`. A
NixOS configuration selects it with
`extraModuleImports = modules: [ modules.disko ];`, or
`modules."caisson/disko"` in a flake that lists caisson in `projects`,
and sets `disko.devices` and the other options of disko's module, such
as `disko.imageBuilder`, in its modules. For a layout and a NixOS
module with nothing caisson adds to them, it builds the same system,
with the same format script, as NixOS builds from disko's module and
the same modules.

- `mkModule : freeformModule -> module`: class-bound `mkModule` for
  modules of the disko class.
- `mkConfiguration : { configModule?, pkgSets?, defaultPkgs?,
  ecosystemSrc?, moduleImports?, extraModuleImports?, specialArgs?,
  rootMountPoint?, checked? }`: a disko configuration, a function of
  `{ name, parent }`, finalized by the configuration that declares it
  under `caisson.disko.configurations.<name>`. `configModule` defaults
  to the configuration registered under its name in `configs/disko`.
  The other arguments are those of `caisson-disko`.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call.

### `caisson.caisson-facter` (module class `caisson-facter`)

- **Source:** `lib-overlays/caisson-facter/default.nix`

A caisson-facter configuration is the hardware of a computer: a module
of the class with `facter.report`, the hardware report nixos-facter
writes, as data. Each value in `facter.reportPath`, the `facter.json`
nixos-facter writes, is a default of `facter.report` at the same
attribute path. A module that defines one value of the report, such as
`facter.report.uefi.supported = true;`, replaces that value or adds it,
and the other values in the file stay. A definition of a list replaces
the list in the file whole. The configuration declares the NixOS
configurations that run on the hardware under
`caisson.nixos.configurations`, and the disk layouts on it under
`caisson.caisson-disko.configurations`. A project can extend the class
with further options about the hardware.

caisson evaluates the configuration with `evalModules`, on the
composed library, over the report options, `assertions`, the framework
modules, the selection and the configuration's module. Its outputs are:

| Output | Value |
| --- | --- |
| `report` | the report, refused unless its `version` is one of `supportedReportVersions` (today `[ 1 ]`) or the report is empty |
| `reportFile` | the report as a JSON file |
| `serializableConfig` | the configuration as data, without caisson's options and without functions or attributes whose names begin with `_` |
| `hash` | the hash of `serializableConfig` |

Every output fails with the messages of the assertions that do not
hold.

The nearest NixOS configurations declared inside it get caisson's NixOS
module `caisson-facter-hardware` by default. That module defines each
value of `hardware.facter.report` from the report, at `mkDefault`
priority, and nixpkgs' `hardware.facter` module turns the report into
the settings of the hardware. A module of such a NixOS configuration
replaces one value of the report by defining it. A module that needs
more of the hardware reads it through
`lib.caisson-core.evalManifest.nearest.caisson-facter`.

The nearest disk layouts declared inside it get caisson's
caisson-disko module `caisson-facter-hardware` by default. That module
declares `facter.report` in the layout and defines each value of it
from the report, at `mkDefault` priority. A module of the layout can
compute what it lays out from `config.facter.report`, and replaces one
value of the report by defining it. The module defines no other option
of the layout.

A flake registers the hardware as
`configs/caisson-facter/box-1/default.nix`, with `facter.reportPath =
./facter.json;` and the NixOS configuration
`caisson.nixos.configurations.${lib.caisson-core.evalManifest.name} =
lib.caisson.nixos.mkConfiguration { };`. It is not published under an
output attribute set; its outputs are on its manifest.

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, defaultPkgs?, moduleImports?,
  extraModuleImports?, specialArgs? } -> configuration`.
  `configModule` defaults to the configuration registered under its
  name in `configs/caisson-facter`.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call.
- `supportedReportVersions`: the report versions the integration
  accepts.

caisson's tests declare a NixOS configuration inside a caisson-facter
configuration, from the report of nixpkgs' facter test. It gets the
report and the kernel modules of its initrd that a NixOS configuration
setting `hardware.facter.reportPath` itself gets.

A NixOS configuration with no caisson-facter configuration above it
reads a `facter.json` by setting nixpkgs' `hardware.facter.reportPath`.

### `caisson.caisson-microvm` (module class `caisson-microvm`)

- **Source:** `lib-overlays/caisson-microvm/default.nix`

The native microvm.nix integration. A caisson-microvm configuration
holds the guests a NixOS host runs as microvm.nix virtual machines. It
is declared inside the host as
`caisson.caisson-microvm.configurations.<name>`, and it declares its
guests as NixOS configurations, under `caisson.nixos.configurations`.
Each guest sets its `microvm.*` options in the modules of the guest.
The configuration is not published itself; its guests are published as
`nixosConfigurations.<guest>`.

caisson evaluates the configuration with `evalModules`, on the composed
library, over the start options `autostart` and `restartIfChanged`,
the framework modules, the selection and the configuration's module.
The start options say how the host starts the guests. caisson's
`microvm-host` NixOS module defines them as microvm.nix's
`microvm.vms.<guest>.autostart` and `microvm.vms.<guest>.restartIfChanged`,
and it is what a host selects to run the guests: it imports microvm.nix's
host module and defines `microvm.vms.<guest>` from them. The default
module of the class adds caisson's `microvm-guest` NixOS module to the
nearest NixOS configurations declared inside it, the guests; that
module imports microvm.nix's guest module from the microvm.nix source
this configuration resolved.

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`.
  `ecosystemSrc` resolves under the `microvm` key. `configModule`
  defaults to the configuration registered under its name in
  `configs/caisson-microvm`.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call.

### `caisson.microvm` (module class `nixos`, owned by `caisson.nixos`)

- **Source:** `lib-overlays/microvm/default.nix`

A microvm.nix guest written as microvm.nix's users write one: a NixOS
configuration whose modules set the `microvm.*` options of
microvm.nix's guest module. A second integration over the `nixos`
class, as `caisson.nixos-minimal` is: it holds constructors only, its
modules are registered with `caisson.nixos.mkModule`, and the module
list comes from `caisson.nixos.compose`, with microvm.nix's guest
module after it. In the tree of manifests a guest is a NixOS
configuration: the manifest's `type` is `nixos`, it is declared under
`caisson.nixos.configurations` inside the configuration that runs it,
and it is published as `nixosConfigurations.<name>`.

```nix
{ lib, ... }:
{
  caisson.nixos.configurations.builder = lib.caisson.microvm.mkConfiguration { };
}
```

Here a NixOS configuration declares the guest `builder`, whose module
is the configuration registered as `configs/microvm/builder`. The
guest's outputs are `toplevel` and `runner`, the program microvm.nix
builds to start the guest, and its default check `runner` builds that
program. When the NixOS configuration selects caisson's NixOS module
`microvm-host`, it runs the guest: that module tells the guest from
other NixOS configurations by its `runner` and defines microvm.nix's
`microvm.vms.builder` from it. The
microvm.nix source is resolved under the name `microvm`, or given as
`microvmSrc`, since `ecosystemSrc` names the nixpkgs source of the
guest as it does for any NixOS configuration.

- `mkConfiguration : { configModule?, ecosystemSrc?, microvmSrc?,
  defaultPkgs?, moduleImports?, extraModuleImports?, specialArgs? } ->
  configuration`. `configModule` defaults to the configuration
  registered under its name in `configs/microvm`.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the call of NixOS' `eval-config.nix`.

### `caisson.nixos-test` (module class `nixosTest`)

- **Source:** `lib-overlays/nixos-test/default.nix`

The class of the test modules of the NixOS test framework, evaluated
with `evalTest` from `nixos/lib` of a nixpkgs source tree. A test such
as `nixos/tests/login.nix` of nixpkgs is a module of this class: it
names the test, declares its nodes under `nodes.<name>` and gives the
Python test script as `testScript`.

A test is evaluated per system, once for each system its parent
evaluates its children for. The package set the selection of the test
picks for that system is the `hostPkgs` of the test framework, the set
the test driver and the VMs run with, and its `pkgsLinux` is
`node.pkgs`, the set the nodes run on. `pkgs.testers.runNixOSTest` of
nixpkgs sets the two options the same way, so a test declared through
this integration builds the same derivation as that call with the same
test module.

The test framework evaluates the nodes of a test itself, so the nodes
are not NixOS configurations of caisson; the manifest of the test
records the modules each node is given as `declaration` events of the
test that carry the name of the node. A test leaves the flake only as a
check: its default check `test` is the run of the test driver, of the
category `vm`, and no output attribute set publishes the test. A test
declared inside a NixOS configuration reads the result of the childless
evaluation of that NixOS configuration as `nearest.nixos` of its
manifest, `lib.caisson-core.evalManifest.nearest.nixos.value.config`,
as a home-manager configuration declared there does.

A test is declared inside another configuration, so the integration has
no `mkTopConfiguration`.

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`.
  `ecosystemSrc` resolves under the `nixos` key. `configModule` defaults
  to the configuration registered under the name of the test in
  `configs/nixos-test`.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`.

### `caisson.nix-unit` (module class `nixUnit`)

- **Source:** `lib-overlays/nix-unit/default.nix`

The class of the modules of a nix-unit configuration. A nix-unit
configuration names a file of unit tests, `tests`, and the nix-unit
program that runs them, `package` (`modules/nixUnit/core`). The file is
a function that returns nix-unit's suite: an attribute set of test
cases whose names begin with `test`, each an `expr` and its `expected`
value.

A nix-unit configuration is evaluated per system, once for each system
its parent evaluates its children for. Its default check `unit`, of the
category `unit`, runs nix-unit over the file in a derivation. A nix-unit
configuration is published in no output attribute set: it leaves the
flake as its check alone.

nix-unit runs inside the build sandbox, where Nix can fetch nothing,
and it evaluates the file there. The file receives `lib`, the library a
module of the configuration that declares the nix-unit configuration
receives, `manifest`, the manifest of that library, and
`dependencies`, the pinned dependencies of the nix-unit configuration. A
library cannot be handed from this evaluation to the evaluation in the
sandbox, so the check composes the library again there, from its
record: every source the library and the configuration reach is named
by its store path and evaluated again with caisson's `callFlake` over
its inputs, every registry entry of the library is named by the file it
was registered from and registered again from that file, and the lib
overlays applied are named by registry name in the order the library
applied them. The record does not hold the declarations of the package
configs of the library, which are functions, so the library composed in
the sandbox has the names of its package configs, and a test that reads
a package config fails. A registry entry that was given as a value, with
no file, cannot be registered again, and a file outside the Nix store
is not in the sandbox: either makes the check fail at evaluation,
naming the entry.

A nix-unit configuration is declared inside another configuration, whose
library its tests receive, so the integration has no
`mkTopConfiguration`.

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, defaultPkgs?, moduleImports?,
  extraModuleImports?, specialArgs? } -> configuration`.
  `configModule` defaults to the configuration registered under the
  configuration's name in `configs/nix-unit`.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`.

### `caisson.terranix` (module class `terranix`)

- **Source:** `lib-overlays/terranix/default.nix`

A terranix configuration is a Terraform configuration written as
terranix modules, evaluated with terranix's core, the
`core/default.nix` of the terranix flake or source tree, for
each system its parent evaluates its children for, on the package set
selected for it (`defaultPkgs`, else the set named `default`). A flake
registers it as `configs/terranix/infra/default.nix` and declares it
with
`caisson.terranix.configurations.infra = lib.caisson.terranix.mkConfiguration { };`,
which finds the configuration by its name.

Its value and its output `json` are the `config.tf.json` file that
Terraform reads, written as the terranix flake's
`terranixConfiguration` writes it, with the evaluated configuration
under `passthru.config`. caisson does not evaluate the terranix flake,
so the nixpkgs and the other inputs that flake pins are not part of
the configuration's closure. A caisson top publishes it as `terranixConfigurations.infra`,
the name terranix's flake-parts module gives its configurations, and a
terranix configuration that is a caisson top is that file.

terranix evaluates its modules itself, on the
library of the package set, and caisson cannot hand it the composed
library as the library of the evaluation. The modules get the composed
library as the `lib` argument, and the package sets of the composition
as `pkgSets`; terranix merges and checks the options with that
library. terranix returns only the configuration Terraform reads and
its `_meta`, so caisson reads the `caisson` options back through
`_meta.caisson`, and a terranix configuration holds no configurations.

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`.
  `configModule` defaults to the configuration registered under its
  name in `configs/terranix`. `specialArgs` becomes terranix's
  `extraArgs`.
- `mkTopConfiguration`: the same arguments; finalizes the configuration
  at a caisson top and returns its `config.tf.json`, or the files by system
  where it is evaluated for several systems.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the call of terranix's core (`pkgs`, `modules`,
  `extraArgs`, `strip_nulls`).

### `caisson.treefmt` (module class `treefmt`)

- **Source:** `lib-overlays/treefmt/default.nix`

A treefmt configuration is the formatters of a source tree, written as
treefmt-nix modules (`projectRootFile`, `programs.<name>.enable`,
`settings`). It is evaluated per system, once for each system its
parent evaluates its children for, on the package set selected for it (`defaultPkgs`, else the
set named `default`).

treefmt-nix evaluates its modules on the library of a nixpkgs. caisson
evaluates them with `evalModules`, on the composed library, over
`submodule-modules`, the modules treefmt-nix publishes for a
configuration embedded in another, with `pkgs` set to the selected
package set. The special arguments those modules need are read from the
type treefmt-nix's `submoduleWith` returns.

| Output | Value |
| --- | --- |
| `wrapper` | treefmt with its configuration, the program `nix fmt` runs |
| `configFile` | the `treefmt.toml` |
| `programs` | the formatters by name |
| `check` | a function from a source tree to a derivation that fails when the tree is not formatted |
| `rootCheck` | for the configuration named `formatter`, in a composition whose `mkLib` is given a `root`, its `check` over that root; null otherwise |

A flake registers the configuration as `configs/treefmt/formatter/default.nix`
and declares it with
`caisson.treefmt.configurations.formatter = lib.caisson.treefmt.mkConfiguration { };`.
A caisson top publishes only the configuration named for the output it fills,
`formatter`, as `formatter.<system>`, its wrapper, which `nix fmt` runs.

Its `rootCheck` is the check `treefmt` of the configuration, of the
category `format`. The caisson top gathers it into its `checks`, as
`checks.<system>.treefmt` where no other check shares the name, and
lists it in its check record, so `nix flake check` builds it and fails
when the source tree is not formatted. caisson's tests check that the
wrapper is the derivation treefmt-nix's `mkWrapper` builds from the
same module on the same package set, and that the gathered check is
the configuration's `check` over the root.

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`.
  `ecosystemSrc` is the treefmt-nix flake or source tree, resolved from
  the composition under the name `treefmt-nix` when absent.
- `mkTopConfiguration`: the same arguments; finalizes the configuration
  at a caisson top and returns its evaluation result, or the evaluation results by system
  where it is evaluated for several systems.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call.

### `caisson.nvf` (module class `nvf`)

- **Source:** `lib-overlays/nvf/default.nix`

An nvf configuration is a Neovim, written as nvf modules (`vim.*`). It
is evaluated per system, once for each system its parent evaluates
its children for, on the package set selected for it (`defaultPkgs`,
else the set named `default`).

nvf evaluates its modules with `neovimConfiguration`, on the library of
nixpkgs extended with nvf's `lib.nvim`. caisson evaluates the same
module list, `modules/modules.nix`, with the special arguments
`neovimConfiguration` passes, on the composed library extended with
`lib.nvim` from the same nvf source. nvf's modules read the inputs of
the nvf flake, so `ecosystemSrc` is the nvf flake, resolved from the
composition under the name `nvf` when absent.

The output is `neovim`, the wrapped Neovim that `neovimConfiguration`
returns. A caisson top publishes the configuration as
`nvfConfigurations.<system>.<name>`, in the shape `neovimConfiguration`
returns: `neovim`, `config` and `options`. caisson's tests check that
the Neovim is the derivation `neovimConfiguration` builds from the same
module on the same package set.

An nvf configuration is kept in a separate Nix profile, and the
configuration it is declared inside activates it. See
[profiles](#profiles-caissonprofile-activation). Its outputs
`activationPackage` and `profile` are that profile.

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`.
  `configModule` defaults to the configuration registered under its
  name in `configs/nvf`.
- `mkTopConfiguration`: the same arguments; finalizes the configuration
  at a caisson top and returns its evaluation result, or the evaluation results by system
  where it is evaluated for several systems.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call.

### `caisson.nixvim` (module class `nixvim`)

- **Source:** `lib-overlays/nixvim/default.nix`

A nixvim configuration is a Neovim, written as nixvim modules
(`plugins.*`, `opts`, `keymaps`). It is evaluated per system, once for
each system its parent evaluates its children for, on the package set
selected for it (`defaultPkgs`, else the set named `default`).

nixvim evaluates its modules with `evalNixvim`, `evalModules` over
`modules/top-level` on a library extended with nixvim's library
overlay. caisson makes the same evaluation on the composed library
extended with that overlay, imported from `lib/overlay.nix`, with
`nixpkgs.pkgs` set to the selected package set, as `evalNixvim` makes
it outside a flake. `ecosystemSrc` is the nixvim flake or source
tree, resolved from the composition under the name `nixvim` when
absent. caisson does not evaluate the nixvim flake and leaves nixvim's
`flake` option unset, so the nixpkgs and the other inputs that flake
pins are not part of the configuration's closure. nixvim takes its man
pages from the packages of its flake, so the Neovim of a nixvim
configuration has none.

The output is `package`, the Neovim (`config.build.package`). A caisson top
publishes the evaluated configuration as
`nixvimConfigurations.<system>.<name>`, the name the nixvim flake
publishes configurations under. caisson's tests check that the
package is the derivation `evalNixvim` builds outside a flake from the
same module on the same package set.

A nixvim configuration is kept in a separate Nix profile, as an nvf
configuration is, and the configuration it is declared inside
activates it. See [profiles](#profiles-caissonprofile-activation).

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`.
  `configModule` defaults to the configuration registered under its
  name in `configs/nixvim`.
- `mkTopConfiguration`: the same arguments; finalizes the configuration
  at a caisson top and returns its evaluation result, or the evaluation results by system
  where it is evaluated for several systems.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call.

### `caisson.nemacs` (module class `nemacs`)

- **Source:** `lib-overlays/nemacs/default.nix`

A nemacs configuration is an Emacs, written as nemacs modules
(`bundles`, `init`, `packages`, `overrides`), evaluated per system, once
for each system its parent evaluates its children for, on the package
set selected for it (`defaultPkgs`, else the set named `default`). The
integration needs no ecosystem source: the core module of nemacs is the
module named `core` that the flake of nemacs registers for the class,
and the evaluator is the module system on the composed library, with
`pkgs` supplied as a module argument, as the `evalNemacs` function
of nemacs supplies it.

The output is `package`, the editor, the `config.build.package` of the
evaluation. A caisson top publishes the configuration as
`nemacsConfigurations.<system>.<name>`: `package`, `activationPackage`,
`profile`, `config` and `options`, where `activationPackage` holds the
`activate` of the profile described next, and `profile` says where that
profile is.

A nemacs configuration is kept in a separate Nix profile, the way a
home-manager configuration keeps its generations
(`lib.caisson.integrations.profileOf`): its output `activationPackage`
holds `activate`, which points the profile at the editor, and `profile`
says where the profile is. A NixOS, nix-darwin or system-manager
configuration, a home-manager configuration or a hjem configuration
activates the nemacs configurations declared inside it each time it is
activated itself, with the module `profile-activation` of its class, and
`activate` switches the editor alone.

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, defaultPkgs?, moduleImports?,
  extraModuleImports?, specialArgs? } -> configuration`.
  `configModule` defaults to the configuration registered under its
  name in `configs/nemacs`.
- `mkTopConfiguration`: the same arguments; finalizes the configuration
  at a caisson top and returns its evaluation result, or the evaluation
  results by system where it is evaluated for several systems.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the `evalModules` call.

### `caisson.topology` (module class `topology`)

- **Source:** `lib-overlays/topology/default.nix`

A topology configuration is the diagram of a network: the NixOS
configurations declared inside it, whose `topology` options
nix-topology reads, and modules of the class that add nodes and
networks. It is evaluated per system, once for each system its parent
evaluates its children for, on the package set selected for it,
extended with the packages of nix-topology.

caisson evaluates nix-topology's `topology` modules with
`evalModules` on the composed library, and sets `nixosConfigurations`
to the NixOS configurations that belong to the topology configuration,
evaluated for its system, under the names they are published under. A
NixOS configuration belongs to it when no other NixOS configuration
sits between the two: a NixOS configuration declared inside it,
directly or inside a structural group, is drawn, and a NixOS
configuration declared inside one of those is not. They are read from
the configurations the topology configuration passes up, so its
`caisson.nixos.exported` selector decides which are drawn.

The default module of the class adds caisson's NixOS module
`topology` to the nearest NixOS configurations declared inside a
topology configuration, through `caisson.forNearestChildren`. That
module imports nix-topology's NixOS module, which declares the
`topology` options, from the nix-topology source the topology
configuration resolved. A NixOS configuration that passes
`moduleImports` lists it as `caisson/topology` in a flake that lists
caisson in `projects`. `ecosystemSrc` is the nix-topology flake or
source tree, resolved under the name `nix-topology`.

The outputs are `output`, the rendered diagram, and `ecosystemSrc`, the
nix-topology source. A caisson top publishes the
configuration named for that output, `topology`, as
`topology.<system>`, the evaluation result,
where nix-topology's flake module publishes it, so
`nix build '.#topology.x86_64-linux.config.output'` builds the diagram.
The NixOS configurations declared inside it are published as
`nixosConfigurations` like any NixOS configuration. caisson's tests
check that the NixOS configurations drawn by a topology configuration,
two declared inside it and one declared inside a structural group
inside it, give the nodes and the diagram that nix-topology gives for
the same NixOS configurations evaluated with its NixOS module, and
that a NixOS configuration declared inside one of them is not drawn.

### `caisson.kubenix` (module class `kubenix`)

- **Source:** `lib-overlays/kubenix/default.nix`

A kubenix configuration is Kubernetes resources written as kubenix
modules, which import the kubenix modules they use from the `kubenix`
argument (`imports = [ kubenix.modules.k8s ];`). caisson makes the
evaluation kubenix's `evalModules` makes, on the composed library
extended with kubenix's `upstreamables.nix`, with the same `kubenix`
argument, for each system its parent evaluates its children for, on
the selected package set.
`ecosystemSrc` is the kubenix flake or source tree, resolved under the
name `kubenix`.

The output is `result`, the resources as the JSON file
`kubectl apply -f` reads, the `kubernetes.result` of kubenix's `k8s`
module. A caisson top publishes the configuration as
`kubenixConfigurations.<system>.<name>`, the evaluation result kubenix's
`evalModules` returns, whose `config.kubernetes.result` is the result.
caisson's tests check that the result is the result kubenix's
`evalModules` gives the same module.

### `caisson.nixidy` (module class `nixidy`)

- **Source:** `lib-overlays/nixidy/default.nix`

A nixidy configuration is an Argo CD environment written as nixidy
modules (`nixidy.target`, `applications.*`). caisson evaluates it with
nixidy's `mkEnv`, giving it the composed library as the library of
the evaluation and, through `mkEnv`'s `libOverlay`, the namespaces of
the composed library that nixidy's library lacks, such as `caisson`.
`mkEnv` returns no options, so a nixidy configuration holds no
configurations. `ecosystemSrc` is the nixidy flake,
resolved under the name `nixidy`.

The outputs are `environmentPackage`, the rendered manifests,
`activationPackage` and `bootstrapPackage`. A caisson top publishes the
configuration as `nixidyEnvs.<system>.<name>`, which the nixidy CLI
reads. caisson's tests check that the environment is the environment
`mkEnv` renders from the same module.

Each of the three takes the arguments of `caisson.treefmt`:

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`,
  `configModule` defaulting to the configuration registered under its
  name in `configs/<integration>`.
- `mkTopConfiguration`, with the same arguments.
- `mkConfigurationWithEcosystemArgs`, the variant with `ecosystemArgs`,
  merged over the evaluator's call (`mkEnv`'s arguments for nixidy).

### `caisson.system-manager` (module class `systemManager`)

- **Source:** `lib-overlays/system-manager/default.nix`

A system-manager configuration is the system of a computer running
another Linux distribution, evaluated with system-manager's
`makeSystemConfig` for each system its parent evaluates its children
for. A flake registers it as `configs/system-manager/default/default.nix` and
declares it with
`caisson.system-manager.configurations.default = lib.caisson.system-manager.mkConfiguration { };`.
Its value and its output `toplevel` are the system, with the evaluated
configuration under `passthru.config`. A caisson top publishes it as
`systemConfigs.default`, which `system-manager switch --flake .` reads
when it is given no name. A system-manager configuration activates the
home-manager configurations and the hjem configurations declared
inside it, and the profiles
of the nvf and nixvim configurations declared inside it, with
[`modules.systemManager."caisson/default"`](#modulessystemmanagercaissondefault).

A system-manager configuration runs on the package set selected for it
(`defaultPkgs`, else the set named `default`), as every other
integration does, and on the source resolved under the `nixos` key,
as a NixOS configuration does (see
[Ecosystem sources](../concepts/ecosystem-sources.md)).
system-manager's flake publishes `makeSystemConfig` from its
`nix/lib.nix` called with the nixpkgs the flake pins. caisson calls
the same file with the source resolved under the `nixos` key and the
composed library, as the NixOS integration calls
`nixos/lib/eval-config.nix`. The library and the evaluation come from
the composed library; the NixOS modules system-manager imports come
from the source resolved under the `nixos` key.

`makeSystemConfig` makes `pkgs` itself and declares `nixpkgs.pkgs`
read-only. caisson passes the selected set as the `pkgs` special
argument, which the module system takes before `_module.args`, so the
selected set is the `pkgs` of every module and `nixpkgs.pkgs`.
`userborn`, the user manager system-manager pins, is built from the same
source on the selected set. caisson defaults `nixpkgs.hostPlatform` to
the platform of the selected set.

The selected set makes `nixpkgs.overlays`, `nixpkgs.config` and the
`overlays` argument of `makeSystemConfig` ineffective, so a
configuration that sets one is refused, as a configuration whose
`nixpkgs.hostPlatform` differs from the platform of the selected set
is. Package configs and package overlays are declared on `mkLib`. The
modules get the composed library as `lib` and the package sets of the
composition as `pkgSets`. caisson adds a compatibility bridge for the
current nixos-unstable restructuring of the NixOS nix module (each half
self-retires; see the source comments).

- `mkModule : freeformModule -> module`.
- `mkConfiguration : { configModule?, ecosystemSrc?, defaultPkgs?,
  moduleImports?, extraModuleImports?, specialArgs? } -> configuration`.
  `configModule` defaults to the configuration registered under its
  name in `configs/system-manager`.
- `mkTopConfiguration`: the same arguments; finalizes the configuration
  at a caisson top and returns its system, or the systems by system where it
  is evaluated for several systems.
- `mkConfigurationWithEcosystemArgs`: the variant with `ecosystemArgs`,
  merged over the call of `makeSystemConfig` (`modules`, `specialArgs`,
  `allowUnsupportedNixpkgs`; `overlays` is refused).
