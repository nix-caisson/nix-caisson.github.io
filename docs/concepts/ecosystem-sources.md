# Ecosystem sources

A framework that pins nixpkgs, home-manager, or colmena decides which
revision of each its users evaluate. A user who wants another
revision overrides the framework's input with `follows`, or carries
two copies. caisson pins no nixpkgs, home-manager, colmena, or other
project that it integrates. Your project pins them, and it can tell
caisson which pin each integration uses.

An ecosystem is a project outside caisson whose modules or functions
a caisson integration evaluates, such as NixOS, home-manager, or
colmena. Most ecosystems are built on the NixOS module system. Some
use other abstractions, such as a package set or a `lib`. The
ecosystem source is that project's source tree or flake, in the shape
that its evaluator expects. The NixOS integration, for example,
evaluates `nixos/lib/eval-config.nix` from the nixpkgs that your
flake pins. A caisson revision therefore works with any nixpkgs,
home-manager, or colmena revision with a compatible evaluation
contract. Projects that use the same caisson revision can pin
different nixpkgs revisions.

caisson finds each source by a key, the ecosystem name, such as
`nixos` or `home-manager`. By default, the key resolves to the
dependency pinned under the same name.
[Resolution order](#resolution-order) gives the other places a source
can come from. Integrations can share a key, each with a different
evaluator over the same source.
[Ecosystem sources](../reference/integrations.md#ecosystem-sources)
in the Integrations reference lists each integration's keys and the
source each key takes. It also lists the files and attributes that each
integration takes from its source.

## The nixpkgs keys

caisson takes the nixpkgs library, package set, and NixOS modules from
the sources of separate keys. A key does not fall back to another key:

- `nixpkgs-lib`: the library (`lib/`: the module system
  `lib.evalModules`, `lib.types`, `lib.mkOption`, and the rest), which
  the `nixpkgs-lib` entry composes into the lib.
- `nixpkgs`: the package set and its configuration
  (`pkgs/top-level`).
- `nixos`: the NixOS module collection (`nixos/modules`,
  `nixos/lib/eval-config.nix`). NixOS configurations are evaluated
  from it, and system-manager imports its NixOS modules from it. The key names the
  module collection. The Linux distribution is a use of that
  collection.

A key that a flake does not declare resolves to the source pinned
under exactly that name in `dependencies`. A flake that takes the
library and NixOS from the same checkout names that checkout under
the `nixpkgs-lib` and `nixos` keys. A flake that uses caisson uses
`nixpkgs-lib`. A flake with package sets also uses `nixpkgs`. A flake
with NixOS or system-manager configurations also uses `nixos`. The
keys may name different sources on purpose: the nixpkgs.lib mirror
can supply the library, and the NixOS modules from one revision can
run on the library from another.

A flake with a single nixpkgs checkout can pin it under the input name
`nixpkgs`, and declare a second input, `nixpkgs-lib`, that follows
it:

```nix
inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
inputs.nixpkgs-lib.follows = "nixpkgs";
```

An input declared with `follows` is another input under a second
name: Nix resolves it to the input it names, and the lock records no
separate revision for it. `pins.flake` gives it as the `nixpkgs-lib`
dependency, with the `nixpkgs` source tree and
`pin.follows = [ "nixpkgs" ]`. The `nixpkgs-lib` key then resolves to
the nixpkgs checkout through the exact-name fallback below. The
`nixpkgs` key resolves to the `nixpkgs` input the same way. A flake
with NixOS configurations can name the checkout under the `nixos` key
with `defaultEcosystemSrc`:

```nix
caisson.lib.caisson.mkLib {
  inherit dependencies root;
  defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };
};
```

A project pinned with npins, which has no `follows`, names its
nixpkgs pin under the `nixpkgs-lib` key in `defaultEcosystemSrc` as
well.

### The nixpkgs.lib mirror

We recommend that a project other flakes list in `projects` take its
library from the nixpkgs.lib mirror, a repository that holds only the
nixpkgs `lib/` directory:

```nix
inputs.nixpkgs-lib.url = "github:nix-community/nixpkgs.lib";
```

Listing a project evaluates its outputs, and evaluating them builds
its lib.
Building that lib fetches the library source the project pins. The
nixpkgs.lib mirror is about 1.4 MB in the store, and a nixpkgs
checkout is about 210 MB. A flake that lists projects fetches the
library source that each of them pins, once for each distinct
revision.

The nixpkgs.lib mirror follows the nixpkgs `master` branch and is
updated about once a week. Its revision therefore rarely matches the
nixpkgs revision a package set comes from. A project that only publishes
modules and overlays runs its registrations and its top configuration on
that library, and nothing else. The flakes that list the project
evaluate its modules and overlays on the listing flake's lib, so the
difference does not affect them. A project that also builds packages
or configurations runs them on general utilities and a module system
from the revision that the nixpkgs.lib mirror holds.

In the nixpkgs library, the general utilities
(`strings`, `lists`, `attrsets`, and the rest) and the module system
(`modules`, `options`, `types`) are used by each evaluation, and a flake
supplies them from its `nixpkgs-lib` key. The package-set libraries
describe and build packages:

- `systems` and `platforms`, the platform model;
- `meta`, `licenses`, `sourceTypes`, `maintainers`, and `teams`, the
  package metadata;
- `customisation`, which holds `callPackageWith` and `makeOverridable`;
- `derivations`, `fetchers`, and `versions`.

Inside a package set, the nixpkgs integration takes the package-set
libraries from the same source as the package set, together with the
names nixpkgs publishes from them at the top level of its library,
such as `lib.getExe` and `lib.callPackageWith`. The packages in a set
are written against the package-set libraries from the same revision.
The general utilities still come from the nixpkgs.lib mirror, which
follows the unstable branch. So the packages in a package set from a
stable release call general utilities from a later revision. nixpkgs
imports `maintainers` and `teams` from its `maintainers` directory
beside `lib/`, so a package set needs them from that source in any
case.

The module system still comes from `nixpkgs-lib`. A NixOS
configuration whose `nixos` key names a stable release runs that
module collection on the module system from the nixpkgs.lib mirror.

## Resolution order

caisson looks for a source in these places, in priority order:

1. **Explicit argument.** The `ecosystemSrc` argument to a
   `mkConfiguration` call wins over the other places. It is a function
   that takes the flake's `dependencies` and returns the source for
   that call. A value given in place of the function is refused.
   `ecosystemSrc = dependencies: dependencies.nixpkgs;` names the
   `nixpkgs` input explicitly. It replaces the source for that
   evaluation and nothing else. A NixOS configuration that sets
   `ecosystemSrc` does not change the source for the home-manager
   configurations nested in it. A
   package config on a different nixpkgs revision writes
   `ecosystemSrc = dependencies: dependencies.nixpkgs-stable;`. It adds
   `configModule = { };` when no configuration is registered under its
   name.
2. **Composition default.** `defaultEcosystemSrc` on `mkLib` is a
   function of `dependencies`, returning a source for each ecosystem by
   its exact key:
   `defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };`.
   An attribute set given in place of the function is refused.
3. **Exact-name source.** As a final fallback, the source named
   exactly like the key (`nixpkgs`, `home-manager`, and the rest) in
   the `dependencies` passed to `mkLib` is used. For a flake that
   declares that input anyway, this is the common case.

A selection that returns null, and a `defaultEcosystemSrc` entry that
is null, give no source, and the next place is used.

When none of these places provides the source for a key that a
configuration's integration resolves, caisson refuses that
configuration, as it refuses a source of the wrong kind
([Refused sources](#refused-sources)). A nested configuration with no
source for the ecosystem its evaluator comes from, such as a NixOS
configuration with no `nixos` source, fails with a message that names
it and the key. It has no nested configurations and no exports, and
the configurations beside it and above it evaluate ([Error scope](../reference/options.md#error-scope)).
A package set is not refused this way. A nested configuration with no
`nixpkgs` source for its package set fails only the outputs built from
that configuration.

A NixOS configuration that selects another module collection with
`ecosystemSrc` is still evaluated on the flake's library;
only the source under the `nixos` key changes.

`ecosystemSrc` selects one key of a configuration. An integration
with a second key takes that key from the composition alone, or from
another argument. A microvm configuration selects its microvm.nix
source with `microvmSrc`, a function of `dependencies` like
`ecosystemSrc`. A nix-darwin configuration's `nixpkgs` key and a
system-manager configuration's `nixos` key come from
`defaultEcosystemSrc` or the dependency of that name.

### Refused sources

caisson refuses a source of the wrong kind. Each integration checks
the source it resolves before its evaluator uses it. The source must
hold every file that the integration imports directly from it. It must
also publish every attribute that the integration uses from it. A
file that those files load is not checked, such as a module that
nixpkgs lists in `module-list.nix`.
caisson refuses any other source, such as the home-manager source
returned by a NixOS configuration's `ecosystemSrc`:

```console
error: caisson.nixos: the `nixos` ecosystem source of the nixos configuration `host` for x86_64-linux does not hold `nixos/lib/default.nix`, `nixos/lib/eval-config.nix`, and `nixos/modules/module-list.nix`.
The source is the dependency `home-manager`, which `ecosystemSrc` selects (`/nix/store/…-source`).
The `nixos` key takes a source that holds `nixos/lib/default.nix`, `nixos/lib/eval-config.nix`, and `nixos/modules/module-list.nix`.
Select such a source with `ecosystemSrc = dependencies: dependencies.<name>;` on the
configuration. Where the configuration sets no `ecosystemSrc`, returning the source as
`nixos` from the `defaultEcosystemSrc` function of the mkLib call also selects it.
Where that function returns no `nixos`, pinning the source under the name `nixos` in
the `dependencies` passed to mkLib selects it.
```

The message names the configuration, the key, the source, the place
that selected it, and each file or attribute the source lacks. The
remedy names the argument that selects the key, such as `microvmSrc`
for a microvm configuration's microvm.nix source. For a key that no
argument selects, such as a nix-darwin configuration's `nixpkgs` key,
the remedy names `defaultEcosystemSrc` and the dependency of that name
alone. caisson's NixOS modules that take a source from the composition
give that remedy too. A refused source fails the configuration that
uses the key. Its value, its outputs, and its checks fail with the
refusal, and it has no nested configurations and no exports. The
configurations beside it and above it evaluate, and so do the outputs
that do not use it.
caisson's NixOS modules that take a source, such as `disko` and
`microvm-host`, refuse the NixOS configuration that imports them in
the same way. An `ecosystemSrc` that is not a function fails its
configuration the same way, and caisson resolves no source for it.
The source of a key whose integration imports files from it is refused
the same way when it is not a path, a string that starts with `/`, or
an attribute set whose `outPath` is one of them. A flake reference
written as a string is refused this way. A key whose integration uses
only attributes of its source, such as `colmena`, takes any attribute
set that publishes them. A home-manager configuration whose
`ecosystemSrc` selects a home-manager other than the one the
composition declares fails the same way. A
home-manager evaluation runs on the library that holds `lib.hm` from
the declared home-manager. A refused `nixpkgs-lib` source fails every
output, since every configuration runs on that library. A refused
`nixpkgs` source for a package config fails the package sets built from
it, wherever they are used.

[Source requirements](../reference/integrations.md#source-requirements)
in the Integrations reference lists the files and attributes that
each integration checks.

### The `ecosystems` attribute

Every configuration manifest has an `ecosystems` attribute. For
each ecosystem that the configuration used, it records which of the
places above supplied the source, and which pinned source it is.

```nix
{
  nixpkgs-lib = { from = "dependencies"; source = "nixpkgs-lib"; };
  nixos = { from = "ecosystemSrc"; source = "nixpkgs"; };
}
```

`from` is `ecosystemSrc`, `defaultEcosystemSrc`, or `dependencies`, in
the order above. For a key that another argument selects, `from` names
that argument, such as `microvmSrc`. `source` names the source among
the pinned dependencies, where the manifest records its revision under
`dependencies.<name>.pin`. It is null when a selection builds the
value in another way, such as a directory inside a source. A package
config also lists, under `nixpkgs.libraries`, the names its sets take
from their source
([`ecosystemAccountOf`](../reference/lib-caisson-integrations.md#lib.caisson.integrations.ecosystemAccountOf) has the
details).
