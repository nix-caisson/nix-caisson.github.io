# How nested configurations are evaluated

The laptop's NixOS configuration in
[Nested configurations](../concepts/nested-configurations.md) declares
alice's home-manager configuration. alice's configuration reads the
laptop's users through `osConfig`. The laptop's configuration reads
alice's git name back into a file in `/etc`. Each configuration uses
the other's settings, and Nix evaluates both without an infinite
recursion. This page follows that example through caisson's code,
from the line that declares alice's configuration to the
`homeConfigurations."alice@laptop"` output. The code is in two
repositories. The lifecycle of a configuration is in
[caisson-core](https://github.com/nix-caisson/caisson-core), in
`lib-overlays/lifecycle/default.nix`. The functions that integrations
share are in [caisson](https://github.com/nix-caisson/caisson), in
`lib-overlays/integrations/default.nix`, and the options under
`caisson` are in `modules/generic/caisson/`.

## A configuration before it has a place

The laptop's file declares alice's configuration with a constructor:

```nix
{{#include ../../examples/nested/configs/nixos/laptop/default.nix:16:20}}
```

`lib.caisson.home-manager.mkConfiguration { }` evaluates no module.
Each integration builds its constructor on `mkModuleConfiguration`,
which calls `lib.caisson-core.mkConfiguration`. In caisson-core,
`mkConfigurationFor` returns an attribute set with two attributes.
`type` is the name of the integration, here `home-manager`. Reading
it checks the constructor's arguments against its pattern and
evaluates nothing else. `__functor` makes the set callable as a
function of `{ name, parent }`:

```nix
builtins.seq configuration {
  inherit (args) type;
  __functor = _self: configuration;
};
```

A configuration learns its name and its parent from where it is
declared, so nothing can be evaluated before the declaration is read.
The constructor keeps the library it was read from. In caisson-core
that library is `final`, the library that `mkConfigurationFor`
closes over. A module that calls
`lib.caisson.home-manager.mkConfiguration` on its `lib` argument
therefore gives the child the project's composed library.

## The option that declares a child

`caisson.home-manager.configurations` exists in the laptop's
evaluation because caisson's options module imports it. That module,
`modules/generic/caisson/default.nix`, imports
`lib.caisson.integrations.configurationsModuleOfLib`. That value is
`configurationsModuleFor` applied to `integrationsOfLib`, the names
under `lib.caisson` that hold a `configurationsModule`. Each
integration that `mkIntegration` builds holds one, so a project that
adds an integration in a library overlay gets the option too.

`configurationsOptionsOf` declares three options for each
integration: `configurations`, `exported`, and `exportNote`. The
`configurations` option has this type and `apply`:

```nix
type = lib.types.lazyAttrsOf (configurationTypeOf lib name);
default = { };
apply = builtins.mapAttrs finalize;
```

`configurationTypeOf` accepts a function of exactly `{ name, parent }`
or a deferred configuration. It reads `type` from a constructor's
result and refuses a configuration of another integration. The
refusal names the option, the file of the definition, and the option
that takes such a configuration.

`apply` finalizes each entry when it is read. `finalize` reads
`lib.caisson-core.evalManifest`, the manifest of the evaluation that
reads the option. With no manifest, it refuses. In a childless
evaluation, which the next section describes, it refuses with a
message that says to guard the definition with
`!lib.caisson-core.evalManifest.childless`. Otherwise it calls
`lib.caisson-core.finalizeChild` with the attribute name and with
`manifest.childlessManifest` as the parent. `finalizeChild` checks the
function's arguments and calls it. So reading
`config.caisson.home-manager.configurations.alice` in the laptop's
configuration gives alice's manifest, or, for an integration that
evaluates per system, manifests by system.

The integration reads its children with
`lib.caisson.integrations.childrenOf`, which reads the
`configurations` option of each integration that
`integrationsDeclaringIn` returns. Those are the integrations whose
option a module defines, with a priority higher than the option's
default. An evaluation that declares no NixOS configuration reads no
NixOS `configurations` option.

## Two evaluations of the laptop's configuration

`configurationFor` in caisson-core builds a configuration's manifest
with `evaluation`. That function calls `view` twice:

```nix
childlessManifest = view true;
fullManifest = view false;
```

Each view calls the integration's `evaluate` with a library rebuilt
for that view:

```nix
lib = final.caisson-core.withManifests { evalManifest = manifest; };
```

`withManifests` builds a new fixed point from the same overlays, with
`manifest` as `lib.caisson-core.evalManifest`. Both views therefore
run the same modules on the same library. The manifest tells them
apart. In the childless view, `childless` is true and `children` is
the empty set. In the full view, `children` holds what
`childrenOf` returned, and the manifest also holds
`childlessManifest`. The full manifest is the one that `evaluation`
returns.

A child is finalized with the childless manifest as its parent, so
alice's configuration sees the laptop's childless evaluation. That
evaluation leaves out alice's configuration. Nothing alice reads from
the laptop through her manifest can depend on alice. The laptop's
file reads alice's git name only in the full evaluation:

```nix
{{#include ../../examples/nested/configs/nixos/laptop/default.nix:32:39}}
```

In the childless evaluation the option is `""`. In the full
evaluation it reads alice's settings, which were evaluated against the
childless one. The dependency runs one way at each step, so there is
no loop.

The childless view is lazy. Nothing evaluates it until a child, or a
reader of `childlessManifest`, reads one of its values. A
configuration that declares no children is evaluated once.

The childless result holds every option of the laptop's configuration
that does not depend on a child, and the laptop's `caisson.forChildren`
settings. The full result holds the children, the configurations the
laptop exports, and the value that is published as
`nixosConfigurations.laptop`.

## What the child receives

### The manifest chain

`baseUnder` in caisson-core builds the start of a child's manifest
from its parent. It sets `type`, `class`, `parent`, `ancestors`, and
`nearest`. It takes the rest from `connectNearest`, which calls
`inheritedFrom`. `inheritedFrom` copies the fields that
`inheritedFields` lists from the parent: the registries, `projects`,
`root`, `dependencies`, `pkgSets`, `systems`, `defaultPkgs`,
`defaultModuleImports`, and `crossChildFrom`, among others. A field
that the child's integration records, such as its `defaultPkgs`
argument, is merged after them and wins.

`ancestors` lists the manifests above, from the library's manifest
down. `nearest` maps each integration to the nearest ancestor of that
integration. Each entry in both is a childless manifest, because each
parent in the chain is one. In `examples/nested`, alice's
`ancestors` have the types `lib`, `flake-parts`, `system`, `nixos`,
and `system`. A `system` manifest stands between a parent and each
configuration it evaluates per system, as
[Which systems a child is evaluated for](#which-systems-a-child-is-evaluated-for)
describes.

### `nearestOf`

`lib.caisson.integrations.nearestOf` takes a list of integrations and
a manifest. It looks up each integration in the manifest's `nearest`
and returns the candidate with the most ancestors, which is the
nearest one. caisson's `nixos-parent` home-manager module reads the
laptop's options this way:

```nix
parentConfig =
  (lib.caisson.integrations.nearestOf [
    "nixos"
    "system-manager"
  ] lib.caisson.evalManifest).value.config;
```

`value.config` is the options of the laptop's childless evaluation.
`nixos-parent` sets alice's home directory from
`users.users.alice`.

### `osConfig`

The home-manager integration, in `lib-overlays/home-manager`, finds
the system configuration above a home-manager configuration with
`nearestOf`. It looks for a NixOS, nix-darwin, or system-manager
configuration, the list `systemConfigurationTypes`. A structural
configuration between the two does not change the result. The
integration passes that configuration's `value.config` as `osConfig`
in home-manager's `extraSpecialArgs`, with `osClass` beside it. An
`osConfig` passed to the constructor replaces it. `osConfig` is
therefore the laptop's childless options, the same value that
`nixos-parent` reads.

## How `forChildren` additions get into a child's default selection

The laptop adds `git-identity` to the default selection of the
home-manager configurations nested in it:

```nix
{{#include ../../examples/nested/configs/nixos/laptop/default.nix:25:27}}
```

`mkModuleConfiguration` reads the option from the evaluation with
`additionsOf`. That function turns each definition into a
`{ select; file; }` record, per class. It merges the definitions as the
module system does, so `mkIf`, `mkMerge`, priorities, and `mkOrder`
apply. `evaluate` returns the records as `forChildren`, beside
`forNearestChildren` and `forDirectChildren`. caisson-core's `view`
records them on the manifest. A child reads them from its parent, the
childless manifest, so a value in `caisson.forChildren` cannot depend
on a child.

caisson-core passes the records down in three ways:

- `inheritedFrom` builds the child's `defaultModuleImports` from the
  parent's, then appends the parent's `forChildren` additions, each
  with `level`, the name path of the parent. Every configuration
  below inherits them.
- `nearestPendingBeneath` carries the `forNearestChildren` additions
  down as `nearestPending`. A configuration of the class removes that
  class from what it passes on. A configuration of another class, a
  configuration with no class, and a `system` manifest pass the
  additions on unchanged.
- `connectNearest` appends, for the configuration's class, the
  `nearestPending` additions and then the `forDirectChildren`
  additions of `directParent`. `directParent` is the configuration
  that declared this one. For a configuration evaluated per system it
  is the configuration above the `system` manifest. The entries added
  here carry `nearest = true` or `direct = true`, and `inheritedFrom`
  leaves them out of what the configuration passes on.

The integration builds the module list with `moduleImportsOf`. A
configuration that passes `moduleImports` gets that selection. Any
other configuration gets `defaultSelectionOf`: each registry entry
named `default` for the class, then each `defaultModuleImports` entry
of the class, in order. Each entry's `select` is called with the
child's library. `appliedSelection` refuses a module of another class,
and `defaultSelectionOf` refuses a module with no registry key. Each
refusal is a `refusalModule` that takes the module's place, so it
fails only the outputs of the configuration that gets it.

alice's manifest in `examples/nested` holds two `homeManager`
additions, both with the laptop as their level. One is
`nixos-parent`, which caisson's default NixOS module adds through
`caisson.forChildren`. The other is `git-identity`.

## Which systems a child is evaluated for

A NixOS or home-manager configuration is evaluated per system. Its
integration passes `perSystem = true` to `mkConfiguration`. In
`configurationFor`, such a configuration reads the systems in force
where it is declared:

```nix
inForce = (inheritedFrom parent).systems or null;
```

It evaluates once for each of them. Each evaluation is built under a
`systemNode`, a manifest of type `system` named by the system, whose
parent is the declaring configuration's childless manifest. The
evaluation's manifest sets `systems = [ system ]`, so the
configurations nested in it are evaluated for that system alone.
alice's `systems` is `[ "x86_64-linux" ]` because the laptop's
evaluation for `x86_64-linux` declares her.

A configuration evaluated once, such as a structural or flake-parts
configuration, keeps the list in force and passes it on. The caisson
top's parent is the library's manifest, and `systems` there is the
list given to `mkLib`. A configuration evaluated once that states a
`system` must name one of the systems in force, and its children are
evaluated for that system alone.

`caisson.forChildren.systems` replaces the list for the
configurations nested in the one that sets it. `inheritedFrom` passes
the stated list through `checkedChildSystems`. An evaluation of a
configuration evaluated per system may list any systems. Any other
configuration may list only systems in force where it is declared, and
`checkedChildSystems` refuses any other system. `view` forces the
checked list before it returns the full manifest's `children` and
`outputs`. The caisson top's output names read those, so a refused
list fails every output.

When no system is in force, a configuration evaluated per system
returns `{ _type = "caisson-no-evaluations"; type; }`. `finalizeChild`
turns that into `{ }`, so the configuration adds no outputs and no
children. A configuration's package set comes from a package config
for its system. `pkgSetsForSystem` refuses a package config that builds
no set for that system, and the message names
`caisson.nixpkgs.systems`.

In the full manifest, a configuration evaluated per system is under
`children.system.<system>.children.<integration>.<name>`. A
configuration evaluated once is under `children.<integration>.<name>`.
alice's manifest is under
`children.system.x86_64-linux.children.home-manager.alice` in the
laptop's evaluation for `x86_64-linux`.

## How a child is published

Publishing starts in each configuration's full evaluation and ends in
the caisson top. In each configuration,
`modules/generic/caisson/configurations.nix` sets
`caisson.exports.configurations`. In the childless evaluation that list
is empty. In the full evaluation, `exportedSelectionOf` applies each
integration's `caisson.<integration>.exported` to the configurations
declared under it. It refuses a value that is not one of them.
`entriesOf` then makes an entry for each selected configuration.

An entry comes from the integration's `exportsTo`, which the
configuration's manifest records. The NixOS integration's `exportsTo`
names the `nixosConfigurations` attribute set and gives
`manifest.value` as the value. The home-manager integration's
`exportsTo` names `homeConfigurations`. Its `name` function calls
`nearestOf` and gives `alice@laptop` for a home-manager configuration
nested in a NixOS configuration named `laptop`. `entryOf` records the
attribute set, the value, and the path: the segments from the
configuration that exports it down to the configuration, with a
`system` segment for each configuration evaluated per system.
`entriesOf` also takes each selected configuration's
`caisson.exports.configurations` and prefixes their paths with the
child's segment. Each configuration passes its descendants up this
way, so the caisson top receives every configuration that each
selector on the way chose.

A structural or flake-parts configuration has no `exportsTo`, so it is
published under no name. The configurations it exports still pass
through it. In `examples/nested`, the caisson top's export record
lists `nixosConfigurations` and `homeConfigurations`, and no entry for
the `checks` flake-parts configuration. The caisson top gathers the
checks of every nested configuration into its `checks` output
separately, whatever `exported` selects, and
`caisson.exportedChecks` can leave them out.

In a flake-parts caisson top, `modules/flake/core/caisson/exports.nix`
calls `lib.caisson.integrations.publish` on the entries.
`publicationOf` groups them by attribute set. `namedByPath` names each
one with `lib.caisson-core.elide`, which keeps the last segment of
each path and the segments where paths that end in the same name
fork. `refuseShared` refuses names that still collide, with their
paths. `recordOf` builds the export record from the same entries, and
the caisson top publishes it in `caisson.manifest.exportRecord`.

## What an error in a child fails

Nix needs every attribute name of a flake's outputs before it returns
any output. The names of a caisson top's outputs come from the
configurations nested in it, their systems, and what each `exported`
selects. caisson reads those from each configuration's options. An
error raised while reading them fails every output.

A misspelled option or a failed assertion in a nested configuration
fails less. Each integration that caisson provides returns its module
evaluation through `deferOptionCheck` or a variant of it. For a
configuration nested in the caisson top, `deferOptionCheckFollowing`
evaluates the modules again with `uncheckedModule`, which sets
`_module.check` to false.
caisson reads `config`, `options`, and the import graph from that
evaluation, so it finds the children, the exports, and the check names
without the check. Each attribute of the published `value` is read
after the check of the original evaluation passes. `confirm` does the
same for each check's derivation, and it also requires every
assertion to hold. A misspelled option in alice's configuration
therefore fails alice's outputs and checks. The laptop's
configuration, `server-1`, and the output names evaluate.

A constructor argument that caisson refuses, and does not need for
the output names, is confined the same way. A `refusalModule` defines
`_module.check` as the error, with a priority between the default and
that of `uncheckedModule`. The evaluation with the check off never
reads it. The evaluation that is published raises it.

The caisson top is evaluated with the check on. `deferOptionCheck`
returns its evaluation as it is, because every output is read from
it. An error in the caisson top's modules fails every output.

These errors fail every output, because the output names depend on
them:

- a module that fails to load, such as a missing import;
- a `caisson.forChildren.systems` that `checkedChildSystems` refuses;
- a configuration of one integration declared under another
  integration's `configurations`;
- a constructor called with an argument it does not take;
- an `exported` selector that fails or returns something other than
  the configurations it receives.

The [options reference](../reference/options.md#caissonintegrationexported)
lists the rest.

A child's error stays out of the parent's childless evaluation,
because that evaluation does not read the child. It can still fail
the parent's full evaluation. The laptop's file reads alice's git name
in its full evaluation, so an error in alice's configuration fails
`environment.etc."alice-git-name"` and the laptop's system build. A
parent that reads no child's value is not affected.

## Reading a sibling's settings

### What the childless evaluation rules out

A child reads its parent's childless manifest, through `parent`,
`nearest`, `nearestOf`, and `osConfig`. That manifest holds no child,
so no child can depend on itself or on a sibling through it. The
evaluations depend on each other in one order. The parent's childless
evaluation depends on no child. Each child depends on that childless
evaluation. The parent's full evaluation depends on the children.

### What `unsafeCrossChildReferences` changes

`caisson.forChildren.unsafeCrossChildReferences`,
`caisson.forNearestChildren.unsafeCrossChildReferences`, and
`caisson.forDirectChildren.unsafeCrossChildReferences` each take a
boolean per class. `mkModuleConfiguration` returns them with the
other `for*Children` settings.

In caisson-core, `view` gives the childless manifest of a
configuration that sets any of them to true an extra field,
`crossChildFull`, which is the full manifest. `crossChildSetBy`
decides that. Elsewhere `crossChildFull` is null. `inheritedFrom`
carries the `forChildren` setting down by class as `crossChildFrom`.
`nearestCrossPendingBeneath` carries the `forNearestChildren` setting
as `nearestCrossPending`, which a configuration of the class connects
and passes no further. `connectNearest` chooses for each
configuration. A `forDirectChildren` setting beats a
`forNearestChildren` setting, which beats a `forChildren` setting.
Among the settings through one of the three options, the nearest
parent that sets the class wins, and a false wins as a true does.
The chosen configuration's `crossChildFull` becomes the child's
`crossChildLevel`, and its name path becomes `crossChildLevelPath`.

The setting does not change `parent` or `nearest`. `osConfig` and
`nearestOf` still read the childless manifest. A child that the
setting applies to reads its siblings through
`lib.caisson.evalManifest.crossChildLevel`, whose `children` hold
every configuration nested in that level, the child itself included.

### Why it is unsafe

The full manifest holds the child that reads it. A child that reads a
sibling's option, where the sibling's option reads the first child,
asks Nix for a value that depends on itself. Nix stops with an
infinite recursion error, and caisson adds no message that names the
loop. The childless evaluation rules this out by construction. With
the setting on, the modules of each configuration it applies to have
to avoid such a loop.

### Where caisson uses it

The colmena integration sets
`caisson.forNearestChildren.unsafeCrossChildReferences.nixos` in
`hiveModule`, in `lib-overlays/colmena`. It builds colmena's `nodes`
argument from `lib.caisson-core.evalManifest` in the colmena
configuration's full evaluation. That full evaluation is the one that
declares the nodes, so `nodes` holds the evaluated NixOS
configurations. The setting records the colmena configuration as each
node's `crossChildLevel`.

A NixOps4 composite, in `lib-overlays/nixops4`, sets
`caisson.forDirectChildren.unsafeCrossChildReferences` for its class.
Its `members` option reads `manifest.crossChildFull` in the childless
evaluation, so the composite's childless result holds its members'
settings. Its children then read a childless result that depends on
them.
