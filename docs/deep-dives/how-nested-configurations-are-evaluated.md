# Evaluating nested configurations

The laptop's NixOS configuration in
[Nested configurations](../concepts/nested-configurations.md) declares
alice's home-manager configuration. alice's configuration gets the
laptop's users through `osConfig`. The laptop's configuration writes
alice's git name into a file in `/etc`. Each configuration uses
the other's settings, and Nix evaluates both without an infinite
recursion. This page follows that example through caisson's code,
from the line that declares alice's configuration to the
`homeConfigurations."alice@laptop"` output. The code is in two
repositories. A configuration's lifecycle is in
[caisson-core](https://github.com/nix-caisson/caisson-core), in
`lib-overlays/lifecycle/default.nix`. The functions that integrations
share are in [caisson](https://github.com/nix-caisson/caisson), in the
files of `lib-overlays/integrations/`. The options under `caisson`
are in the same repository, in `modules/generic/caisson/`.

## Constructors

A constructor returns a configuration that evaluates nothing until a
declaration gives it a name and a parent. The laptop's file declares
alice's configuration with a constructor:

```nix
{{#include ../../examples/nested/configs/nixos/laptop/default.nix:16:20}}
```

`lib.caisson.home-manager.mkConfiguration { }` evaluates no module.
Each integration builds its constructor on `mkModuleConfiguration`,
which calls `lib.caisson-core.mkConfiguration`. In caisson-core,
`mkConfigurationFor` returns an attribute set with three attributes.
`type` is the integration's name, here `home-manager`. Forcing `type`
checks the arguments against the constructor's pattern and evaluates
nothing else. `__functor` makes the set callable as a
function of `{ name, parent }`:

```nix
builtins.seq configuration {
  inherit (args) type;
  ${configurationMarker} = true;
  __functor = _self: configuration;
};
```

The marker tells `finalizeChild` that `mkConfiguration` built the
configuration, so it passes the configuration `crossChildLevels`.

A configuration gets its name and its parent from the
`caisson.children.<integration>` option that declares it. Nothing in
it can be evaluated before that option finalizes it.
The constructor keeps the library it was taken from. In caisson-core
that library is `final`, the library that `mkConfigurationFor`
closes over. A module that calls
`lib.caisson.home-manager.mkConfiguration` on its `lib` argument
therefore gives the child the project's composed library.

## The children option

A child is declared with the `caisson.children.<integration>` option.

caisson's options module, `modules/generic/caisson/default.nix`,
imports `lib.caisson.integrations.childrenModuleOfLib`. That
import declares `caisson.children.home-manager` in the laptop's
evaluation. `childrenModuleOfLib` is `childrenModuleFor`
applied to `integrationsOfLib`, the names under `lib.caisson` that
hold a `childrenModule`. Each integration that `mkIntegration`
builds holds one. A project that adds an integration in a library
overlay therefore gets the option too.

`childrenOptionsOf` declares three options for each
integration: `caisson.children.<integration>`,
`caisson.exported.<integration>`, and
`caisson.exportNote.<integration>`. The
`caisson.children.<integration>` option has this type and `apply`:

```nix
type = lib.types.attrsOf (configurationTypeOf lib name);
default = { };
apply = builtins.mapAttrs finalize;
```

`attrsOf` leaves out an entry under `mkIf` whose condition is false.
To tell which entries are present, it evaluates each entry's
definition to its outermost value and the conditions around it.
Evaluating what `mkConfiguration` returns that far evaluates no
configuration.

`configurationTypeOf` accepts a function of exactly `{ name, parent }`.
It also accepts a deferred configuration, a configuration whose
evaluation waits for values that a deployment tool supplies after the
flake is evaluated. `configurationTypeOf` checks the `type` of a
constructor's result and refuses a configuration of another
integration. The refusal names the option, the definition's file, and
the option that takes such a configuration.

`apply` finalizes each entry when it is forced. `finalize` uses
`lib.caisson-core.evalManifest`, the manifest of the evaluation that
declares the option. `finalize` refuses when there is no manifest. In a
childless evaluation, which the next section describes, it refuses
with a message that says to guard the definition with
`!lib.caisson.evalManifest.childless`. Otherwise it calls
`lib.caisson-core.finalizeChild` with the attribute name and with
`manifest.childlessManifest` as the parent. `finalizeChild` checks the
function's arguments and calls the function. So forcing
`config.caisson.children.home-manager.alice` in the laptop's
configuration gives alice's manifest. For an integration that
evaluates per system, it gives manifests by system.

An integration gets a configuration's children with
`lib.caisson.integrations.childrenOf`. That function forces
`caisson.children.<integration>` for each integration that
`integrationsDeclaringIn` returns. Those are the integrations whose
`caisson.children.<integration>` a module defines with a priority
higher than the option default's priority, or with the option default's
priority, which `lib.mkOptionDefault` gives a definition. An evaluation
that declares no NixOS configuration never forces `caisson.children.nixos`.

## Parent evaluations

caisson evaluates the laptop's configuration twice, once without its
children and once with them. `configurationFor` in caisson-core
builds a configuration's manifest with `evaluation`. That function
calls `view` twice:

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
`manifest` as `lib.caisson.evalManifest`. Both views therefore
run the same modules on the same library. The manifest tells them
apart. In the childless view, `childless` is true and `children` is
the empty set. In the full view, `children` holds what `childrenOf`
returned. The full view's manifest also holds `childlessManifest`.
`evaluation` returns the full manifest.

A child is finalized with the childless manifest as its parent, so
alice's configuration gets the laptop's childless evaluation. That
evaluation leaves out alice's configuration. Nothing that alice's
configuration uses of the laptop's configuration through its
manifest can depend on alice's configuration. The laptop's file uses
alice's git name only in the full evaluation:

```nix
{{#include ../../examples/nested/configs/nixos/laptop/default.nix:32:39}}
```

In the childless evaluation the option is `""`. In the full
evaluation it uses alice's settings, which were evaluated against the
childless evaluation. The dependency runs one way at each step, so
there is no loop.

The childless view is lazy. Nothing evaluates it until a child, or
code that uses `childlessManifest`, forces one of its values. A
configuration that declares no children is evaluated once.

Besides the options that do not depend on a child, the childless
result holds the laptop's `caisson.forChildren` settings. The full
result holds the children, the configurations the
laptop exports, and the value that is published as
`nixosConfigurations.laptop`.

## Child arguments

A child receives its parent's settings through the manifest chain and
`nearestOf`. A home-manager child also receives them through
`osConfig`.

### The manifest chain

`baseUnder` in caisson-core builds the first fields of a child's
manifest from its parent. It sets `type`, `class`, `parent`,
`ancestors`, and `nearest`. It takes the rest from `connectNearest`,
which calls `inheritedFrom`. `inheritedFrom` copies from the parent
the fields that `inheritedFields` lists. Among them are the
registries, `projects`, `root`, `dependencies`, `pkgSets`, `systems`,
`defaultPkgs`, and `defaultModuleImports`. A field that the child's
integration records, such as a `defaultPkgs` argument, is merged
after the inherited fields and takes precedence.

`ancestors` lists the manifests above the child, from the library's
manifest down. `nearest` maps each integration to the nearest
ancestor of that integration. Each entry in both is a childless
manifest, because each parent in the chain is a childless manifest.
In `examples/nested`, alice's `ancestors` have the types `lib`,
`flake-parts`, `system`, `nixos`, and `system`. A `system` manifest
stands between a parent and each child evaluated per system, as
[Child systems](#child-systems) describes.

### `nearestOf`

`lib.caisson.integrations.nearestOf` looks up each integration of its
list in the manifest's `nearest`. It returns the candidate with the
most ancestors, which is the nearest one. caisson's `nixos-parent`
home-manager module gets the laptop's options this way:

```nix
parentConfig =
  (lib.caisson.integrations.nearestOf [
    "nixos"
    "system-manager"
  ] lib.caisson.evalManifest).value.config;
```

`value.config` holds the options of the laptop's childless evaluation.
`nixos-parent` sets alice's home directory from
`users.users.alice`. By default, the configuration whose options it
uses is the one that gave it the module. caisson's default NixOS module gives `nixos-parent`
through `caisson.forDirectChildren`, so only the home-manager
configurations declared in that NixOS configuration, directly or in a
structural configuration, get it.

### `osConfig`

The home-manager integration, in `lib-overlays/home-manager`, finds
the system configuration above a home-manager configuration with
`nearestOf`. It looks for a configuration of one of the integrations
that `systemConfigurationTypes` lists: NixOS, nix-darwin, and
system-manager. A structural configuration between the two does not
change the result. The integration passes that configuration's
`value.config` as `osConfig` in home-manager's `extraSpecialArgs`. It
also passes that configuration's class as `osClass`. An `osConfig`
passed to the constructor replaces the value the integration found.
In alice's configuration, `osConfig` is therefore the laptop's
childless options, the same value that `nixos-parent` uses.

## `forChildren` additions

A parent's `forChildren` additions go into its children's default
selection. The laptop adds `git-identity` to the default selection of
the home-manager configurations nested in it:

```nix
{{#include ../../examples/nested/configs/nixos/laptop/default.nix:25:27}}
```

`mkModuleConfiguration` takes `caisson.forChildren` from the
evaluation with `additionsOf`. That function turns each definition
into a `{ select; file; }` record, per class. It merges the
definitions as the module system does, so `mkIf`, `mkMerge`,
priorities, and `mkOrder` apply. `evaluate` returns the records as
`forChildren`, along with `forNearestChildren` and
`forDirectChildren`. caisson-core's `view` records them on the
manifest. A child gets them from its parent's childless manifest, so
a value in `caisson.forChildren` cannot depend on a child.

caisson-core passes the records down in three ways. `handedDownFields`
pairs each field of the containers with the manifest field that holds
the entries in force. It pairs `extraDefaultModuleImports` with
`defaultModuleImports` and `extraDefaultTags` with `defaultTags`. It
pairs `excludedDefaultModuleImports` and `excludedDefaultTags` each
with the manifest field of the same name. Each way applies to every pair, as
this section describes for the additions.

- `inheritedFrom` builds the child's `defaultModuleImports` from the
  parent's `defaultModuleImports`. It then appends the parent's
  `forChildren` additions. Each addition carries `level`, the
  parent's name path, which lists the `{ type, name }` of each
  manifest from the top configuration down to the parent. Every
  configuration below the parent inherits these additions.
- `nearestPendingBeneath` carries the `forNearestChildren` entries
  down as `nearestPending`, by field and then by class. A configuration of a given class removes
  that class's additions from what it passes on. A configuration of
  another class, a configuration with no class, and a `system`
  manifest pass the additions on unchanged.
- For the configuration's class, `connectNearest` appends the
  `nearestPending` additions and then the `forDirectChildren`
  additions of the levels that `directLevelsOf` gives. The level is
  the configuration that declared this one. For a configuration
  evaluated per system, it is `directParent`, the configuration above
  the `system` manifest. A manifest whose integration passes
  `structural = true` to `mkConfiguration` records `structural`, and
  is no level either: `directLevelsOf` goes on to the level above it,
  and lists the levels nearest the top configuration first. A structural
  configuration gets no `forDirectChildren` additions. The entries
  added here carry `nearest = true` or `direct = true`.
  `inheritedFrom` leaves them out of what the configuration passes
  on.

The integration builds the module list with `moduleImportsOf`. A
configuration that passes `moduleImports` gets that selection,
followed by the refusals in its default selection and in its
exclusions, described below. Any
other configuration gets the selection that `defaultSelectionOf`
builds. That selection holds each registry entry named `default` for
the class, then each `defaultModuleImports` entry of the class, in
order. Each entry's `select` is called with the child's library.
`keptDefaultSelectionOf` then removes each module whose registry key
an entry of `excludedDefaultModuleImports`, or the
`excludedDefaultModuleImports` argument of the configuration, names.
`appliedSelection` refuses a module of another class in a selection or an
addition. An exclusion of a module of another class matches no entry and
removes nothing.
`defaultSelectionOf` refuses a module with no registry key in an
addition, and `excludedSelectionOf` refuses one in an exclusion. Each
refusal is a module, built with `refusalModule`, that takes the
refused module's place. It fails only the outputs of the
configuration that imports it. The module list ends with the refusal
of each tag argument that is not a list of strings.

alice's manifest in `examples/nested` holds two `homeManager`
additions, both with the laptop's name path as their `level`. One is
`nixos-parent`, which caisson's default NixOS module adds through
`caisson.forDirectChildren`, so its entry also holds `direct = true`.
The other is `git-identity`.

## Child systems

A NixOS or home-manager configuration is evaluated per system. Its
integration passes `perSystem = true` to `mkConfiguration`. In
`configurationFor`, such a configuration takes the systems in force
where it is declared:

```nix
inForce = (inheritedFrom declaredUnder).systems or null;
```

`declaredUnder` is the parent without the cross-child levels that
`finalizeChild` adds to it.

It is evaluated once for each of those systems. Each evaluation is
built under a `systemNode`. A `systemNode` is a manifest of type
`system`, named by the system. Its parent is the declaring
configuration's childless manifest. The evaluation's manifest sets
`systems = [ system ]`, so the configurations nested in it are
evaluated for that system alone. alice's `systems` is
`[ "x86_64-linux" ]` because the laptop's evaluation for
`x86_64-linux` declares alice's configuration.

A configuration evaluated once, such as a structural or flake-parts
configuration, keeps the list in force and passes it on. The parent of the
top configuration is the library's manifest. That manifest's `systems` is
the list given to `mkLib`. A configuration evaluated once that states
a `system` must name one of the systems in force. Its children are
evaluated for that system alone.

`caisson.forChildren.systems` replaces the list for the
configurations nested in the configuration that sets it.
`inheritedFrom` passes the stated list through `checkedChildSystems`.
An evaluation of a configuration evaluated per system may list any
systems. Any other configuration may list only systems in force where
it is declared. `checkedChildSystems` refuses any other system.
`view` forces the checked list before it returns the full manifest's
`children` and `outputs`. The output names of the top configuration
are computed from those two fields, so a refused list fails every
output.

When no system is in force, a configuration evaluated per system
returns `{ _type = "caisson-no-evaluations"; type; }`. `finalizeChild`
turns that into `{ }`, so the configuration adds no outputs and no
children. A configuration's package set comes from a package config
for its system. `pkgSetsForSystem` refuses a package config that
builds no set for that system. The refusal's message names
`caisson.nixpkgs.systems`.

In the full manifest, a configuration evaluated per system is under
`children.system.<system>.children.<integration>.<name>`. A
configuration evaluated once is under `children.<integration>.<name>`.
alice's manifest is under
`children.system.x86_64-linux.children.home-manager.alice` in the
laptop's evaluation for `x86_64-linux`.

## Publishing children

Publishing starts in each configuration's full evaluation and ends in
the top configuration. In each configuration,
`modules/generic/caisson/children.nix` sets
`caisson.exports.configurations`. In the childless evaluation that list
is empty. In the full evaluation, `exportedSelectionOf` applies
`caisson.exported.<integration>` to the configurations declared in
`caisson.children.<integration>`, for each integration. It refuses a
selected value that is not one of those configurations. `entriesOf`
then makes an entry for each selected configuration.

An entry comes from the integration's `exportsTo`, which the
configuration's manifest records. The NixOS integration's `exportsTo`
gives `manifest.value` as the value, and its upstream mapping names the
`nixosConfigurations` attribute set. The home-manager integration's
upstream mapping names `homeConfigurations`. Its `name` function calls
`nearestOf` and gives `alice@laptop` for a home-manager configuration
nested in a NixOS configuration named `laptop`. `entryOf` records the
integration, the upstream mapping, the value, and the path. The path
lists the segments from the exporting configuration down to the
exported configuration.
It has a `system` segment for each configuration evaluated per
system. `entriesOf` also takes each selected configuration's
`caisson.exports.configurations`. It prefixes the path of each of
those entries with the selected configuration's segment. Each
configuration passes its descendants up this way. The top configuration
therefore receives every configuration that each selector along the
path chose.

A structural or flake-parts configuration has no `exportsTo`, so it is
published under no name. The configurations it exports still pass
through it. The top configuration's export record describes each name the
top configuration publishes. In `examples/nested`, that record lists the
`nixos` and `home-manager` configurations in `configurations`. It
also lists the compatibility outputs `nixosConfigurations` and
`homeConfigurations`, whose entries name the paths in
`configurations` that they are derived from. The record has no entry
for the `checks` flake-parts configuration. The top configuration gathers
the checks of every nested configuration other than a package config,
a deferred configuration, or a configuration nested in a deferred
configuration into its `checks` output separately, whatever
`caisson.exported.<integration>` selects.
`caisson.exportedChecks` can leave them out.

In a flake-parts top configuration, `modules/flake/core/caisson/exports.nix`
calls `lib.caisson.integrations.publish` on the entries.
`publicationOf` groups the entries by integration into
`configurations`. `namedByPath` names each entry with
`lib.caisson-core.elide`. `elide` keeps the last segment of each path,
and the segments where paths that end in the same name fork.
`refuseShared` refuses names that still collide, and its message lists
their paths. `publicationOf` then groups the entries that carry an
upstream mapping by the mapping's attribute set, names them in the
same way, and takes each value from `configurations`. `recordOf`
builds the export record from the same entries. The top configuration
publishes that record in `caisson.manifest.exportRecord`.

## Child errors

Nix needs every attribute name of a flake's outputs before it returns
any output. The names of a top configuration's outputs come from the
configurations nested in it, their systems, and what each
`caisson.exported.<integration>` selects. caisson evaluates those
options in each configuration other than a deferred configuration
or a configuration nested in a deferred configuration, which the
top configuration does not evaluate. An error raised while evaluating
them fails every output.

A misspelled option or a failed assertion in a nested configuration
fails fewer outputs. Each integration that caisson provides returns
its module evaluation through `deferOptionCheck` or a variant of it.
For a configuration nested in the top configuration,
`deferOptionCheckFollowing` evaluates the modules again with
`uncheckedModule`, which sets `_module.check` to false. caisson takes
`config`, `options`, and the import graph from that evaluation. It
finds the children, the exports, and the check names without the
option check. Each attribute of the published `value` is forced after
the original evaluation's check passes. `confirm` does the same for
each check's derivation. It also requires every assertion to hold. A
misspelled option in alice's configuration therefore fails alice's
outputs and checks. The laptop's configuration, `server-1`, and the
output names still evaluate.

A constructor argument that caisson refuses, and does not need for
the output names, is confined the same way. A `refusalModule` defines
`_module.check` as the error. Its priority is between the default and
`uncheckedModule`'s priority. The evaluation with the check off never
forces that definition. The evaluation that is published raises the
error.

The top configuration is evaluated with the check on. `deferOptionCheck`
returns the evaluation of the top configuration unchanged, because
every output is taken from that evaluation. An error in the top configuration's modules
fails every output.

These errors fail every output, because the output names depend on
them:

- a module that fails to load, such as a missing import;
- a `caisson.forChildren.systems` that `checkedChildSystems` refuses;
- a configuration of one integration declared under the
  `caisson.children.<integration>` of another integration;
- a constructor called with an argument it does not take;
- a `caisson.exported.<integration>` selector that fails or returns
  something other than the configurations it receives.

The [options reference](../reference/options.md#error-scope)
lists the rest.

A child's error stays out of the parent's childless evaluation,
because that evaluation does not evaluate the child. The error can
still fail the parent's full evaluation. The laptop's file uses
alice's git name in the laptop's full evaluation, so an error in
alice's configuration fails `environment.etc."alice-git-name"` and the
laptop's system build. A parent that uses no child's value is not
affected.

## Sibling settings

### The childless evaluation

The childless evaluation rules out a child that depends on itself or
on a sibling. A child gets its parent's childless manifest through
`parent`, `nearest`, `nearestOf`, and `osConfig`. That manifest holds
no child, so no child can depend on itself or on a sibling through
it. The evaluations depend on each other in one order. The parent's
childless evaluation depends on no child. Each child depends on that
childless evaluation. The parent's full evaluation depends on the
children.

### `unsafeCrossChildReferences`

`caisson.forChildren.unsafeCrossChildReferences`,
`caisson.forNearestChildren.unsafeCrossChildReferences`, and
`caisson.forDirectChildren.unsafeCrossChildReferences` each take a
boolean per class. `mkModuleConfiguration` returns them with the
other `for*Children` settings.

In caisson-core, `crossChildLevelsBeneath` works out, in a
configuration's full evaluation, what that evaluation gives the
configurations it finalizes. Its result holds three attribute sets
by class, one per option. Each set maps a class to the full manifest
of the level that set the option to true for that class, or to null
where that level set it to false. The `forChildren` set holds the
settings passed down to the configuration, replaced by the settings
the configuration makes. The `forNearestChildren` set passes on what
was passed down to the configuration, less the setting for the
configuration's class, which connects there. It adds the settings
the configuration makes. The `forDirectChildren` set holds the
settings the configuration makes through that option. A structural
configuration passes on the settings passed down to it, replaced by
those it makes. A system between a configuration and those it
evaluates per system adds nothing.

No manifest holds these sets. `view` builds the full evaluation's lib
with `withEvaluation`, which binds that lib's `finalizeChild` and
`deferChild` to the sets. `finalizeChild` hands the sets to a
configuration that `mkConfiguration` built, attached to its parent.
`configurationFor` takes them off the parent before it records the
parent. The childless evaluation's lib binds nothing. A child gets
that lib through the value of its parent's childless manifest, so
that lib must carry nothing.

`connectNearest` chooses which setting applies to each configuration.
A `forDirectChildren` setting takes precedence over a
`forNearestChildren` setting. A `forNearestChildren` setting takes
precedence over a `forChildren` setting. Among the settings made
through one of the three options, the nearest parent that sets the
class wins. A false setting wins the same way a true one does. The
child's `crossChildLevel` is the chosen configuration's full
manifest. The child's `crossChildLevelPath` is the chosen
configuration's name path. A configuration of a class that no
setting names gets null for both. A configuration with no class has
neither field.

`view` sets both fields to null in the childless manifest. Only the
full manifest of the child, and the lib of its full evaluation, hold
the chosen configuration. The configurations nested in the child get
the childless manifest as `parent`, and their descendants find it in
`ancestors` and `nearest`. The lib of the childless evaluation, which
code finds through the value of the childless manifest, has
that manifest as `evalManifest`. Only the configurations of the
classes a setting names get the full manifest from caisson. A
configuration of a class that no setting names finds it neither on
the manifest of an ancestor nor in the lib that the value of that
manifest carries. The childless evaluation of the child gets null as
its `crossChildLevel`, so what the configurations nested in the child
use of its result is built without the full manifest.

An integration that passes the evaluated value of a configuration to
other configurations passes what that value holds. The `nodes`
argument of colmena holds the values of the nodes. The childless
value of an upstream NixOps4 composite holds the values of its
members as `members`. The value of a full evaluation holds the lib of
that evaluation, and a module evaluation holds its manifest as
`config.caisson.manifest`. A configuration that gets such a value can
get the `crossChildLevel` of the configuration it comes from, whatever
its class. A structural configuration nested in a member
of an upstream composite gets the full manifest of the composite as
`members.<member>.caisson.manifest.crossChildLevel` in the childless
value of the composite.

The setting does not change `parent` or `nearest`. `osConfig` and
`nearestOf` give the childless manifest. A child that the setting
applies to gets its siblings through
`lib.caisson.evalManifest.crossChildLevel`. That manifest's
`children` hold every configuration nested in the chosen
configuration, including the child.

### Infinite recursion

The setting is unsafe because the full manifest holds the child that
uses it. Suppose a child uses a sibling's option, and that option
uses the first child. The child's value then depends on itself. Nix stops with an infinite recursion error.
caisson adds no message that names the loop. The childless
evaluation rules this out by construction. With the setting on, the
modules have to avoid such a loop in each configuration that the
setting applies to.

### Uses in caisson

A NixOps4 composite, in `lib-overlays/nixops4`, sets
`caisson.forDirectChildren.unsafeCrossChildReferences` for its class.
Where a configuration sets it, caisson-core hands the configuration's
full manifest to an `evaluate` that names `crossChildFull` in its
pattern. The composite's `evaluate`, in
`lib-overlays/caisson-nixops4-composite`, names `crossChildFull` and
passes it on to the composite's `members` option. That option takes
the members from it in the childless evaluation. The composite's
childless result therefore holds its members' settings. Its children
then get a childless result that depends on them.

The colmena integration builds colmena's `nodes` argument without
the setting. `hiveModule`, in `lib-overlays/colmena`, runs in the
colmena configuration's full evaluation, where
`lib.caisson.evalManifest` is the full manifest. That evaluation
declares the nodes, so the manifest's `children` hold them evaluated.
`hiveModule` hands their values to each node as the special argument
`nodes`. The colmena configuration sets no
`unsafeCrossChildReferences`, so no node gets the colmena
configuration as its `crossChildLevel`. Nodes that use each other in
a loop are an infinite recursion, as they are in colmena.
