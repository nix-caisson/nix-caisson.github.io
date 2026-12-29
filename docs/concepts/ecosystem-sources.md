# Ecosystem sources

A framework that pins nixpkgs, home-manager, or colmena decides which
revision of each its users evaluate. A user who wants another
revision overrides the framework's input with `follows`, or carries
two copies. caisson pins no nixpkgs, home-manager, colmena, or other
project that it integrates. Your project pins them, and you tell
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
[Where caisson finds an ecosystem source](#where-caisson-finds-an-ecosystem-source)
gives the other places a source can come from.

## The library, the package set, and NixOS from a nixpkgs checkout

caisson reads the nixpkgs library, package set, and NixOS modules from
separate keys. A key does not fall back to another key:

- `nixpkgs-lib`: the library (`lib/`: the module system
  `lib.evalModules`, `lib.types`, `lib.mkOption`, and the rest), which
  the `nixpkgs-lib` entry composes into the lib.
- `nixpkgs`: the package set and its configuration
  (`pkgs/top-level`).
- `nixos`: the NixOS module collection (`nixos/modules`,
  `nixos/lib/eval-config.nix`). NixOS configurations read it, and
  system-manager reads its NixOS modules from it. The key names the
  module collection. The Linux distribution is a use of that
  collection.

A key that a flake does not declare resolves to the source pinned
under exactly that name in `dependencies`. A flake that takes the
library and NixOS from the same checkout names that checkout under
the `nixpkgs-lib` and `nixos` keys. A flake that uses caisson uses
`nixpkgs-lib`. A flake with package sets also uses `nixpkgs`. A flake with NixOS or system-manager
configurations also uses `nixos`. The keys may name different sources
on purpose: the nixpkgs.lib mirror can supply the library, and the
NixOS modules from one revision can run on the library from another.

A flake with a single nixpkgs checkout can pin it under the input name
`nixpkgs`, and declare a second input, `nixpkgs-lib`, that follows
it:

```nix
inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
inputs.nixpkgs-lib.follows = "nixpkgs";
```

An input declared with `follows` is another input under a second
name: Nix resolves it to the input it names, and the lock records no
separate revision for it. `pins.flake` reads it as the `nixpkgs-lib`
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

### The library of a project that other flakes list

We recommend that a project other flakes list in `projects` take its
library from the nixpkgs.lib mirror, a repository that holds only the
nixpkgs `lib/` directory:

```nix
inputs.nixpkgs-lib.url = "github:nix-community/nixpkgs.lib";
```

Listing a project reads its outputs, and reading them builds its lib.
Building that lib fetches the library source the project pins. The
nixpkgs.lib mirror is about 1.4 MB in the store, and a nixpkgs
checkout is about 210 MB. A flake that lists projects fetches the
library source that each of them pins, once for each distinct
revision.

The nixpkgs.lib mirror follows the nixpkgs `master` branch and is
updated about once a week. Its revision therefore rarely matches the
nixpkgs revision a package set comes from. A project that only publishes
modules and overlays runs its registrations and its caisson top on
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
reads `maintainers` and `teams` from its `maintainers` directory
beside `lib/`, so a package set needs them from that source in any
case.

The module system still comes from `nixpkgs-lib`. A NixOS
configuration whose `nixos` key names a stable release runs that
module collection on the module system from the nixpkgs.lib mirror.

## Which integration uses which ecosystem

Integrations can share an ecosystem, each with a different evaluator
over the same source. The ecosystem name is the
key that the integration resolves its source by, in the places listed
in the next section.

| Integration | Ecosystem name | Source shape |
| --- | --- | --- |
| `caisson.flake-parts` | `flake-parts` | flake-parts source tree |
| `caisson.nixpkgs` | `nixpkgs` | nixpkgs source tree (package set and configuration) |
| `caisson.nixos` | `nixos` | nixpkgs source tree (the NixOS module collection) |
| `caisson.nixos-minimal` | `nixos` | nixpkgs source tree (the `nixos` class under the minimal evaluator) |
| `caisson.nixos-test` | `nixos` | nixpkgs source tree (NixOS VM tests, evaluated with `evalTest`) |
| `caisson.nix-unit` | none | no source: the evaluator is the module system on the composed library |
| `caisson.nix-darwin` | `nix-darwin`, and `nixpkgs` for `nixpkgs.source` | nix-darwin flake or source tree; nixpkgs source tree |
| `caisson.home-manager` | `home-manager` | home-manager source tree |
| `caisson.home-manager-minimal` | `home-manager` | home-manager source tree (the `homeManager` class with home-manager's necessary modules alone) |
| `caisson.hjem` | `hjem` | hjem flake or source tree |
| `caisson.caisson-colmena` | `colmena` | colmena flake |
| `caisson.colmena` | `colmena` | colmena flake |
| `caisson.caisson-nixops4-composite`, `caisson.caisson-nixops4-resource`, `caisson.nixops4` | `nixops4`, and `nixops4-nixos` for the `nixops4-apply` NixOS module | NixOps4 flake; nixops4-nixos flake |
| `caisson.caisson-disko` | `disko` | disko flake or source tree |
| `caisson.disko` | `disko` | disko flake or source tree |
| `caisson.caisson-microvm` | `microvm` | microvm.nix flake or source tree |
| `caisson.microvm` | `microvm`, and `nixos` for the guest's NixOS module collection | microvm.nix flake or source tree; nixpkgs source tree |
| `caisson.terranix` | `terranix` | terranix flake or source tree |
| `caisson.system-manager` | `system-manager`, and `nixos` for its NixOS modules | system-manager flake |
| `caisson.treefmt-nix` | `treefmt-nix` | treefmt-nix flake or source tree |
| `caisson.nvf` | `nvf` | nvf flake |
| `caisson.nixvim` | `nixvim` | nixvim flake or source tree |
| `caisson.nemacs` | none | no source: the nemacs core module is the module the nemacs flake registers for the class, which it registers when the nemacs project is listed in `projects` |
| `caisson.caisson-facter` | none | no source: the evaluator is the module system on the composed library |
| `caisson.nix-topology` | `nix-topology` | nix-topology flake or source tree |
| `caisson.kubenix` | `kubenix` | kubenix flake or source tree |
| `caisson.nixidy` | `nixidy` | nixidy flake |
| `caisson.structural` | none | no source: the empty integration evaluates caisson's core module alone |

The nixpkgs library that the integrations call is loaded by caisson's
`nixpkgs-lib` integration, from the source resolved under the
`nixpkgs-lib` key.

### What each integration reads from its source

- `caisson.nixos` takes the NixOS module collection under the `nixos`
  key (it evaluates `nixos/lib/eval-config.nix` from it);
  `caisson.nixos-minimal` takes the same key and evaluates
  `nixos/lib`'s `evalModules` from it; `caisson.nixos-test` takes the
  same key and evaluates the modules that make up the NixOS test
  framework with `evalTest` from `nixos/lib`.
- `caisson.nixpkgs` takes a nixpkgs source tree under the `nixpkgs`
  key, for the package set and its configuration.
- `caisson.caisson-microvm` and `caisson.microvm` take the microvm.nix
  flake or source tree under the `microvm` key: a microvm.nix flake or
  source tree holds the guest module at `nixos-modules/microvm` and the
  host module at `nixos-modules/host`. `caisson.microvm` evaluates its
  guest with `nixos/lib/eval-config.nix` from the source under the
  `nixos` key, as `caisson.nixos` does.
- `caisson.nix-darwin` takes the nix-darwin flake or source tree under
  the `nix-darwin` key (it evaluates `eval-config.nix` from it), and the
  nixpkgs source tree under the `nixpkgs` key, which it defines as
  nix-darwin's `nixpkgs.source`.
- `caisson.home-manager` takes a home-manager source tree.
- `caisson.hjem` takes the hjem flake or source tree (it evaluates the
  user module `modules/common/user.nix` from it, with hjem's library
  from `lib.nix`).
- `caisson.caisson-colmena` and `caisson.colmena` take the colmena
  flake: they read the hive schema from its `lib.makeHive` and the
  deployment options from its `nixosModules`.
- `caisson.caisson-nixops4-composite`,
  `caisson.caisson-nixops4-resource`, and `caisson.nixops4` take the
  NixOps4 flake: they evaluate
  components with NixOps4's component modules under `nix/component`,
  and the NixOS adapter reads the `local` provider from its `modules`.
  caisson's `nixops4-apply` NixOS module takes the nixops4-nixos flake,
  for the `apply` NixOS module in its `modules`.
- `caisson.caisson-disko` and `caisson.disko` take the disko flake or
  source tree: they build disko's type library from its
  `lib/default.nix`, and `caisson.disko` gives its NixOS configurations
  the NixOS module in its `module.nix`.
- `caisson.terranix` takes the terranix flake or source tree and
  imports terranix's core from its `core/default.nix`.
  `caisson.nixvim` takes the nixvim flake or source tree and imports
  nixvim's library overlay from its `lib/overlay.nix` and its modules
  from `modules/top-level`. Neither evaluates the flake, so the nixpkgs
  and the other inputs that flake pins are not part of the
  configuration's closure.
- `caisson.system-manager` takes the system-manager flake (it calls
  `lib.makeSystemConfig` on it) and the `nixos` key, for the NixOS
  module collection it mixes into the evaluation.
- `caisson.flake-parts` takes a flake-parts source tree and calls its
  `flake.nix` with the composed library as `nixpkgs-lib`.
- `caisson.treefmt-nix` takes the treefmt-nix flake or source tree
  under the `treefmt-nix` key. It imports treefmt-nix's library from
  its `default.nix`, which reads the options in `module-options.nix`.
- `caisson.nvf` takes the nvf flake under the `nvf` key. It imports
  nvf's library from its `lib` and its modules from
  `modules/modules.nix`. It passes them the flake `inputs`, which
  nvf's modules read.
- `caisson.nix-topology` takes the nix-topology flake or source tree
  under the `nix-topology` key. It evaluates the topology modules
  under its `topology`. It extends the package set with the overlay in
  its `pkgs/default.nix`. By default, the nearest NixOS configurations
  nested in a nix-topology configuration import the NixOS module in
  the nix-topology `nixos/module.nix`.
- `caisson.kubenix` takes the kubenix flake or source tree under the
  `kubenix` key. It evaluates the configuration on the composed
  library extended with kubenix's `lib/upstreamables.nix`. The
  `kubenix` special argument holds kubenix's library from its `lib`,
  the `evalModules` from its `lib/eval-modules.nix`, and its modules
  from `modules`.
- `caisson.nixidy` takes the nixidy flake under the `nixidy` key and
  evaluates the configuration with the `lib.mkEnv` it publishes.
- `caisson.nemacs`, `caisson.nix-unit`, `caisson.caisson-facter`, and
  `caisson.structural` resolve no ecosystem source. They evaluate on
  the composed library alone.

## Where caisson finds an ecosystem source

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

When none of these places provides a needed ecosystem source, the
evaluation fails with an error. The configurations nested in a
configuration are read from its evaluation. A nested configuration
with no source for the ecosystem its evaluator comes from, such as a
NixOS configuration with no `nixos` source, therefore fails every
output of the caisson top, `lib` and `packages` included
([`caisson.<integration>.exported`](../reference/options.md#caissonintegrationexported)).
A nested configuration with no `nixpkgs` source for its package set
fails only the outputs built from that configuration.

A NixOS configuration that selects another module collection with
`ecosystemSrc` is still evaluated on the flake's library;
only the source under the `nixos` key changes.

### A source of the wrong kind

Each integration checks the source it resolves before its evaluator
reads it. The source must hold every file that the integration reads
directly from it. It must also publish every attribute that the
integration reads from it. A file that those files load is not
checked, such as a module that nixpkgs lists in `module-list.nix`.
caisson refuses any other source, such as the home-manager source
returned by a NixOS configuration's `ecosystemSrc`:

```console
error: caisson.nixos: the `nixos` ecosystem source of the nixos configuration `host` for x86_64-linux does not hold `nixos/lib/default.nix`, `nixos/lib/eval-config.nix`, and `nixos/modules/module-list.nix`.
The source is the dependency `home-manager`, which `ecosystemSrc` selects (`/nix/store/…-source`).
The `nixos` key takes a source that holds `nixos/lib/default.nix`, `nixos/lib/eval-config.nix`, and `nixos/modules/module-list.nix`.
Select such a source with `ecosystemSrc = dependencies: dependencies.<name>;` on the
configuration, return it as `nixos` from the `defaultEcosystemSrc` function of the mkLib
call, or pin it under the name `nixos` in the `dependencies` passed to mkLib.
```

The message names the configuration, the key, the source, the place
that selected it, and each file or attribute the source lacks. A
refused source fails the configuration that reads the key. Its value,
its outputs, and its checks fail with the refusal, and it has no
nested configurations and no exports. The configurations beside it
and above it evaluate, and so do the outputs that do not read it.
caisson's NixOS modules that read a source, such as `disko` and
`microvm-host`, refuse the NixOS configuration that imports them in
the same way. An `ecosystemSrc` that is not a function fails its
configuration the same way, and caisson resolves no source for it. A
home-manager configuration whose `ecosystemSrc` selects a home-manager
other than the one the composition declares fails the same way. A
home-manager evaluation runs on the library that holds `lib.hm` from
the declared home-manager. A refused `nixpkgs-lib` source fails every
output, since every configuration runs on that library. A refused
`nixpkgs` source for a package config fails the package sets built from
it, wherever they are read.
These are the files and attributes each integration checks:

| Key | Read by | The source holds or publishes |
| --- | --- | --- |
| `nixpkgs-lib` | the `nixpkgs-lib` entry | `lib/default.nix` and `lib/fixed-points.nix`, or `default.nix` and `fixed-points.nix` for the `lib` directory itself |
| `nixpkgs` | `caisson.nixpkgs` | `lib/default.nix`, `pkgs/top-level/default.nix`, `pkgs/top-level/stage.nix`, `pkgs/top-level/config.nix`, `pkgs/stdenv/booter.nix`, `pkgs/stdenv/default.nix` |
| `nixpkgs` | `caisson.nix-darwin` | `default.nix`, `lib/default.nix`, `pkgs/top-level/default.nix` |
| `nixos` | `caisson.nixos`, `caisson.nixos-minimal`, `caisson.microvm` | `nixos/lib/default.nix`, `nixos/lib/eval-config.nix`, `nixos/modules/module-list.nix` |
| `nixos` | `caisson.nixos-test` | `nixos/lib/default.nix` |
| `nixos` | `caisson.system-manager` | `nixos/lib/utils.nix`, `nixos/modules/module-list.nix`, `nixos/modules/config/nix.nix` |
| `flake-parts` | `caisson.flake-parts` | `flake.nix`, `lib.nix` |
| `home-manager` | `caisson.home-manager`, `caisson.home-manager-minimal` | `modules/lib/default.nix`, `modules/modules.nix` |
| `nix-darwin` | `caisson.nix-darwin` | `eval-config.nix` |
| `hjem` | `caisson.hjem` | `modules/common/user.nix`, `lib.nix`, `modules/nixos/systemd.nix`, `manifest/v3.cue`, `cli/package.nix` |
| `colmena` | `caisson.caisson-colmena`, `caisson.colmena` | the `lib.makeHive` and `nixosModules` attributes |
| `colmena` | the `colmena-deployment` NixOS module | the `nixosModules.deploymentOptions`, `nixosModules.assertionModule`, `nixosModules.keyChownModule`, and `nixosModules.keyServiceModule` attributes |
| `nixops4` | `caisson.caisson-nixops4-composite`, `caisson.caisson-nixops4-resource`, `caisson.nixops4` | `nix/component/base-modules.nix`, `nix/component/resource.nix`, `nix/component/provider-values.nix`, `nix/component/provider-declarations.nix`, and the `modules.nixops4Provider` attribute |
| `nixops4-nixos` | the `nixops4-apply` NixOS module | the `modules.nixos.apply` attribute |
| `disko` | `caisson.caisson-disko`, `caisson.disko` | `lib/default.nix` and `lib/types/disk.nix` |
| `disko` | the `disko` NixOS module | `module.nix` |
| `microvm` | `caisson.caisson-microvm`, `caisson.microvm` | `nixos-modules/microvm/default.nix`, `nixos-modules/host/default.nix` |
| `microvm` | the `microvm-host` NixOS module | `nixos-modules/host/default.nix` |
| `terranix` | `caisson.terranix` | `core/default.nix` |
| `nixvim` | `caisson.nixvim` | `lib/overlay.nix`, `modules/top-level/default.nix` |
| `nvf` | `caisson.nvf` | `modules/modules.nix`, `lib/default.nix`, and the `inputs` attribute |
| `system-manager` | `caisson.system-manager` | `nix/lib.nix`, `nix/modules/default.nix`, `nix/modules/upstream/nixpkgs/default.nix`, `nix/packages/wrapper.nix`, `package.nix`, and the `inputs.userborn` attribute |
| `treefmt-nix` | `caisson.treefmt-nix` | `default.nix` and `module-options.nix` |
| `nix-topology` | `caisson.nix-topology` | `topology/default.nix`, `nixos/module.nix`, `pkgs/default.nix` |
| `kubenix` | `caisson.kubenix` | `lib/default.nix`, `lib/upstreamables.nix`, `lib/eval-modules.nix`, `modules/default.nix` |
| `nixidy` | `caisson.nixidy` | the `lib.mkEnv` attribute |

An attribute is read from a flake. A source given as a path publishes
no attribute, so a key that requires one takes the flake.

### Where each source came from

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
the order above. `source` names the source among the pinned dependencies,
where the manifest records its revision under
`dependencies.<name>.pin`. It is null when a selection builds the
value in another way, such as a directory inside a source. A package
config also lists, under `nixpkgs.libraries`, the names its sets take
from their source
([`ecosystemAccountOf`](../reference/lib.md#ecosystemaccountof) has the
details).
