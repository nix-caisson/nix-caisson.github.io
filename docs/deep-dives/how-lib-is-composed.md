# Composing `lib`

In a caisson flake, `lib` is the result of a call to
`lib.caisson.mkLib`, which composes the library with the functions
from caisson-core. This page follows that call from its arguments to
the finished library.
[Library overlays](../concepts/library-overlays.md) describes the
overlays it applies, and
[Closed-over Dependencies](../concepts/closed-over-dependencies.md)
describes the closure each registered file receives.

## Arguments

`mkLib` starts from the empty attribute set. The nixpkgs library is
composed as an entry, like the other overlays. `mkLib` takes these
arguments:

- `defaultEcosystemSrc` is a function that takes the `dependencies`
  and returns the default source for each ecosystem key (see
  [Ecosystem sources](../concepts/ecosystem-sources.md)). An attribute
  set given in place of the function is refused. A flake can supply the
  nixpkgs library through an input named `nixpkgs-lib`, which resolves
  under the `nixpkgs-lib` key by its name with no entry here. That
  input is the nixpkgs.lib mirror (`nix-community/nixpkgs.lib`), or an
  input that follows the `nixpkgs` input
  (`inputs.nixpkgs-lib.follows = "nixpkgs";`).
  caisson's `nixpkgs-lib` integration, in `lib-overlays/nixpkgs-lib` in
  the caisson source tree, is the entry that imports the `lib`
  directory from the source resolved under the `nixpkgs-lib` key, with
  the fixed point that nixpkgs computes. It loads the source that the
  flake calling `mkLib` declares, also when that flake lists caisson as
  a project. The caisson integrations import the entry. An overlay
  outside caisson that calls nixpkgs library functions imports the
  entry by its registry name, `imports = [ "caisson/nixpkgs-lib" ];`,
  when `projects` lists caisson. When a flake declares no source, or a
  source that holds no library, the evaluation fails where the entry is
  composed. The message names the two declarations that supply the
  source: the `nixpkgs-lib` that the `defaultEcosystemSrc` function of
  the `mkLib` call returns, and the dependency named `nixpkgs-lib`.
- `libOverlays` holds the overlay registrations. The function
  receives the core lib, the first of the stages that
  [The stages](#the-stages) describes. Each registration is built with
  `lib.caisson.mkLibOverlay` from that lib, or registered directly
  when it is already built, such as an export from another flake.
- `modules` holds the module registrations, keyed by class.
- `projects` is a function of the `dependencies` that returns the
  upstream projects by name. The overlays and modules that a
  project exports are registered as `<project>/<name>`.

The registry also holds the caisson-core entries, keyed
`caisson-core/<name>`, such as `caisson-core/strings`, and the caisson
entry that composes the nixpkgs library, keyed `caisson/nixpkgs-lib`
in a composition that lists caisson in `projects`. These sit beside
the registered integrations and tooling.
A registration under one of those keys replaces that entry for each
overlay that imports it. So a polyfill over the nixpkgs library, or a
replacement of a part of caisson-core, is an ordinary registration.

Registering an overlay and applying it are separate steps.
`libOverlayImports` selects which of the registered overlays apply to
this flake's `lib`. By default it selects the entries named
`default`, and the entries named `core` apply whatever it selects. A
registered overlay can also be exported, so a flake can register
overlays for downstream consumers without applying them to its `lib`.

## The stages

`mkLib` builds the library in stages. Each stage is a new fixed point
over the empty attribute set. Some arguments to `mkLib` are functions
of a library, and such a function can see only what was built before
it:

- The core lib is the `caisson-core` entries with the lib overlay
  registry recorded on its manifest. `libOverlays` receives it and
  returns that registry. `libOverlayImports` and
  `extraLibOverlayImports` receive it and pick entries from that
  registry.
- The bootstrap lib is the `caisson-core` entries plus the selected
  overlays: the sequence below without the module registrations.
  `modules`, `configs`, `pkgOverlays`, `evalDataDirs`, and
  `sourceDirs` receive it, so they can use the integration
  constructors. Its manifest lacks what they register.
- The registered lib is the whole sequence below, with the module,
  configuration, package overlay, `evalDataDirs`, and `sourceDirs`
  registries on its manifest.
  `pkgSets` receives it, because a package config selects from those
  registries. Its manifest lacks `pkgSets`.
- The full lib adds the package configs to the manifest, and `mkLib`
  returns it.

Each stage records a manifest in `lib.caisson-core.libManifest`. The
history in each manifest begins with the history of the stage before
it. For an entry registered in an earlier stage, `closure-lib`
is still the full lib. So a module reads the other modules in its
flake from `closure-lib.caisson.modules`, which reads the registry
from the manifest in the full lib.

## The sequence

The selected overlays are applied in one pass, wrapped by entries
caisson adds itself:

```
{ }
  -> caisson-core namespace injection (the `caisson-core/<name>` entries)
  -> selected overlays (flattened, imports first; the `nixpkgs-lib`
     entry wherever an overlay imports it)
  -> consumed projects' modules
  -> the flake's module registrations
  -> the manifest
```

The first overlay that caisson adds puts the caisson-core functions
and the empty module registry under `caisson-core`. The last records
the manifest in `lib.caisson-core.libManifest`. The manifest is an
attribute set that describes the composition. Beside it are
`pkgsManifest` and `evalManifest`, which are null until a package set
or a module evaluation fills them in. Module registrations apply after
the selected overlays, so a local name beats an entry of the same name
from an overlay or a listed project.

Before the overlays apply, the selected overlays are put in order. A
built overlay is an `{ imports, overlay }` value. An `imports` entry
is the name of a registered overlay or a built overlay. The walk is
depth-first, with the imports before the overlay. So the overlays that
an overlay depends on have applied when its `overlay` function runs,
whatever the registration order.

Each registered overlay has a key, its name in the registry, and a
key is applied once. It takes the position where the key first
occurs, and the value of its last occurrence, so a registration under
the same key replaces the entry. An overlay that more than one
registration imports is therefore applied once. An overlay built in
place in `imports` gets a key made from its importer and its
position, so it is applied once for each overlay that imports it. An
overlay with no key
that is selected directly is applied each time it is listed.
Entries built from different files under the same key are refused.

## Applying the overlays

Application is the standard Nix overlay contract, folded over the
sequence above. Each `overlay = final: prev: { ... }` receives
`prev`, everything accumulated so far, and `final`, the finished
fixpoint. For an attribute defined by two overlays, the later
definition wins, and `prev` gives it the earlier definition to build on,
which is what the `my-flake = (prev.my-flake or { }) // { ... }`
merge convention relies on.

The fixed point has these consequences:

- The attribute *names* that an overlay returns must not depend on
  `final`. A fixed point whose shape depends on itself diverges.
- The base library is added as an opaque value. An overlay that
  overrides a base library attribute changes what readers of the
  composed library see. The functions inside the base library keep
  calling the original attribute. To change a function for the base
  library too, patch the base source that you pass in.

## Composing without mkLib

`mkLib` is a convenience over `caisson-core.compose`, which works on
*entries*, overlay-shaped pieces with identity:

```nix
{
  key = "example.base";   # stable identity: a string, or null
  imports = [ ];          # entries this entry depends on
  overlay = final: prev: { greet = name: "hello, ${name}"; };
}
```

Keys change the rules:

- An entry with a key applies once, however many entries import it.
- The first occurrence of a key fixes where the entry goes. The last
  occurrence supplies its value. So an entry that repeats a key
  replaces the earlier entry with that key. Replacement is the only
  way to override an entry.
- An entry with `key = null` cannot be imported. It applies after all
  entries with a key, in list order. No other entry can replace it,
  because replacement works by key. Entries without a key are a
  place for a consumer to patch the composition.
- An import cycle ends: a key that is already on the path being
  walked is skipped. The members of a cycle are placed in the same
  post-order as other entries. A member follows the members that the
  walk visits through its imports, so the member the walk visits first
  comes last.

Keys make patching a dependency reliable. A polyfill imports the entry
it patches, so the patched entry is present and has applied when the
polyfill reads `prev`:

```nix
polyfill = {
  key = "example.backport";
  imports = [ base ];
  overlay = final: prev: {
    concatLines =
      prev.concatLines or (lines: prev.concatStringsSep "\n" lines + "\n");
  };
};
```

The `prev.concatLines or ...` shape adds the function only where the
base does not already provide it, so the same entry composes
correctly over old and new bases.

The exact contract (walk order, the position a replacement takes,
metadata) is
specified in
[caisson-core](https://github.com/nix-caisson/caisson-core), where
the code lives.

caisson exports its library overlays as entries in the `libOverlays`
registry. Each entry is keyed by its name in that registry, such as
`flake-parts`, `tooling`, `nixpkgs`, `nixos`, `nixos-minimal`,
`home-manager`, `colmena`, `terranix`, or `system-manager`. Each is an
`{ key, imports, overlay }` entry. The integrations and tooling import
the `nixpkgs-lib` entry by key, and that entry composes the nixpkgs
library into the composition. The caisson-core entries are registered
under the `caisson-core/<name>` keys. An overlay outside caisson that
calls nixpkgs library functions imports the `nixpkgs-lib` entry by its
registry name,
`imports = [ "caisson/nixpkgs-lib" ];`, when `projects` lists caisson.

## Using the composed `lib`

`lib.caisson.flake-parts.mkTopConfiguration` passes the composed
library to flake-parts as `specialArgs.lib`, so modules receive it as
their ordinary `lib` argument.

The `lib` output is the composed library. By convention, the
lib overlays from a flake named `my-flake` define their values under
`my-flake`, and lib overlays from other flakes do not define values
there (see [Library overlays](../concepts/library-overlays.md)).
The `my-flake` values are in the output at `lib.my-flake`.

The manifest is in the output too, at
`lib.caisson-core.evalManifest`. The manifest is published in `lib`
because the other flake outputs each have a fixed shape. The manifest
holds what the flake exports, as `outputs.exports`: the lib overlays,
package overlays, and modules that the `exported` selectors chose.

`producer` is a flake that exports a lib overlay. `consumer` is a
flake that lists `producer` in `projects`.

`consumer` reads what `producer` exports from the `producer` manifest,
and ignores the `producer` flake outputs. `consumer` adds the lib
overlay to the library that `consumer` composes.

The lib overlay was built with `mkLibOverlay`, in the flake whose
source holds the overlay. `mkLibOverlay` gave the overlay
`closure-lib`: the composed library of the flake that called
`mkLibOverlay`. Its `caisson.dependencies` are the sources that flake
pins. The overlay keeps it in the library that `consumer` composes.

By default, `producer` exports the lib overlays that `producer`
registers itself. For those, the flake that called `mkLibOverlay` is
`producer`.

`producer` can also list a flake `upstream` in `projects`, and name an
`upstream` lib overlay in its `exported` selector. For that lib
overlay, the flake that called `mkLibOverlay` is `upstream`. In the
library that `consumer` composes, the overlay keeps the library that
`upstream` composed, and with it the sources that `upstream` pins.

## Inspecting the result

```bash
nix repl .
# :p lib.my-flake                     -- your namespaced additions
# :p lib.my-flake.helper 41           -- call a function

nix eval .#lib --apply builtins.attrNames
```
