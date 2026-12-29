# Integrations

This page lists caisson's integrations and what each one publishes
and checks. An integration is the part of caisson that evaluates one
kind of configuration, and caisson has one integration for each tool,
such as NixOS or home-manager. A configuration is a file that caisson
evaluates with one tool, as
[Configurations and modules](../concepts/configurations-and-modules.md)
describes. A configuration uses the integration of the tool it
configures. A NixOS configuration uses the `nixos` integration. It is
registered in `configs/nixos/<name>/` in the conventional layout and
declared with `lib.caisson.nixos.mkConfiguration`. The other
integrations follow the same pattern with their names.

The first table gives each integration's module class and ecosystem
keys. The second table gives what each integration publishes and the
check it declares.

- **Module class** is the module system that each configuration's
  modules are written for. A configuration imports modules
  registered as `modules/<class>/<name>/`.
  [Module classes](../concepts/module-classes.md) describes classes.
- **Ecosystem key** is the name the integration looks up its source
  by, such as `nix-darwin` for `darwin`. An ecosystem is an upstream
  project that an integration evaluates code from, such as nixpkgs or
  nix-darwin. Without an `ecosystemSrc` argument, the source is the
  `defaultEcosystemSrc` entry with that name, or else the dependency
  with that name. [Ecosystem sources](../concepts/ecosystem-sources.md)
  describes the keys.
- **Published as** is the flake output a configuration appears under.
- **Check** is the check that the integration declares for each
  configuration. `topside checks` lists it, and `nix flake check`
  builds it. A configuration that has no check enabled for a system
  declares the
  [`evaluation`](../guides/checks-and-topside.md#the-evaluation-check)
  check for that system.

| Integration | Module class | Ecosystem key |
| --- | --- | --- |
| `flake-parts` | `flake` | `flake-parts` |
| `structural` | `structural` | |
| `nixpkgs` | `nixpkgsConfig` | `nixpkgs` |
| `nixos` | `nixos` | `nixos` |
| `nixos-minimal` | `nixos` | `nixos` |
| `nixos-test` | `nixosTest` | `nixos` |
| `nix-unit` | `nixUnit` | |
| `home-manager` | `homeManager` | `home-manager` |
| `home-manager-minimal` | `homeManager` | `home-manager` |
| `hjem` | `hjem` | `hjem` |
| `nix-darwin` | `darwin` | `nix-darwin`, `nixpkgs` |
| `system-manager` | `systemManager` | `system-manager`, `nixos` |
| `caisson-colmena` | `caisson-colmena` | `colmena` |
| `colmena` | `colmena` | `colmena` |
| `caisson-disko` | `caisson-disko` | `disko` |
| `disko` | `disko` | `disko` |
| `caisson-facter` | `caisson-facter` | |
| `caisson-microvm` | `caisson-microvm` | `microvm` |
| `microvm` | `nixos` | `microvm`, `nixos` |
| `caisson-nixops4-composite` | `caisson-nixops4-composite` | `nixops4`, `nixops4-nixos` |
| `caisson-nixops4-resource` | `caisson-nixops4-resource` | `nixops4`, `nixops4-nixos` |
| `nixops4` | `nixops4Component` | `nixops4`, `nixops4-nixos` |
| `terranix` | `terranix` | `terranix` |
| `treefmt-nix` | `treefmt` | `treefmt-nix` |
| `nvf` | `nvf` | `nvf` |
| `nixvim` | `nixvim` | `nixvim` |
| `nemacs` | `nemacs` | |
| `nix-topology` | `topology` | `nix-topology` |
| `kubenix` | `kubenix` | `kubenix` |
| `nixidy` | `nixidy` | `nixidy` |

[What each integration reads from its source](#what-each-integration-reads-from-its-source)
says what an integration with two keys reads from the second one,
and how the integrations without a key evaluate.

| Integration | Published as | Check |
| --- | --- | --- |
| `flake-parts` | the flake outputs | `<package>-package` |
| `structural` | see below | |
| `nixpkgs` | see below | |
| `nixos` | `nixosConfigurations.<name>` | `toplevel` |
| `nixos-minimal` | `nixosConfigurations.<name>` | |
| `nixos-test` | no output | `test` |
| `nix-unit` | no output | `unit` |
| `home-manager` | `homeConfigurations.<name>` | `activation` |
| `home-manager-minimal` | `homeConfigurations.<name>` | `activation` |
| `hjem` | `hjemConfigurations.<name>` | `manifest` |
| `nix-darwin` | `darwinConfigurations.<name>` | `toplevel` |
| `system-manager` | `systemConfigs.<name>` | `toplevel` |
| `caisson-colmena` | `colmenaHive` | |
| `colmena` | `colmenaHive` | |
| `caisson-disko` | `diskoConfigurations.<name>` | `format` |
| `disko` | `diskoConfigurations.<name>` | `format` |
| `caisson-facter` | the manifest | |
| `caisson-microvm` | see below | |
| `microvm` | `nixosConfigurations.<name>` | `runner` |
| `caisson-nixops4-composite` | `nixops4` | |
| `caisson-nixops4-resource` | see below | |
| `nixops4` | `nixops4` | |
| `terranix` | `terranixConfigurations.<name>` | `json` |
| `treefmt-nix` | `formatter.<system>` | `treefmt` |
| `nvf` | `nvfConfigurations.<system>.<name>` | `activation` |
| `nixvim` | `nixvimConfigurations.<system>.<name>` | `activation` |
| `nemacs` | `nemacsConfigurations.<system>.<name>` | `activation` |
| `nix-topology` | `topology.<system>` | `output` |
| `kubenix` | `kubenixConfigurations.<system>.<name>` | `result` |
| `nixidy` | `nixidyEnvs.<system>.<name>` | `environment` |

A structural configuration publishes the outputs of the configurations
nested in it. The package sets of the nixpkgs configurations are
published in the `pkgSets` argument to `mkLib`. The flake-parts
integration declares a `<package>-package` check for each package in
the `packages` output. A home-manager configuration nested in a NixOS,
nix-darwin, or system-manager configuration is published as
`homeConfigurations."<name>@<configuration>"`, where `<configuration>`
is the name of the configuration it is nested in. A hjem configuration
nested in a NixOS configuration is also published as
`hjemConfigurations.<name>`, and the NixOS configuration activates it.
A caisson-microvm configuration publishes no output, and its guests
are published as `nixosConfigurations.<guest>`. A
caisson-nixops4-resource configuration publishes no output, and the
composite it is nested in deploys it.

The [Library](lib.md) reference describes each integration under
`caisson.<integration>`. For a tool that no caisson integration
evaluates, [Writing an integration](../guides/writing-an-integration.md)
adds one from a library overlay in the project.

## Native and upstream-compatible integrations

Some tools have two integrations. The integration with the `caisson-`
prefix is native. The configurations it acts on are caisson
configurations nested in a configuration that the native integration
evaluates, the same way a home-manager configuration is nested in a
NixOS configuration.
[Nested configurations](../concepts/nested-configurations.md)
describes nesting. The integration without the prefix takes the
configuration in the form that the tool documents, such as a hive in
the form that colmena's `makeHive` takes. A new configuration uses
the native integration. An existing colmena hive, disko layout,
microvm.nix guest, or NixOps4 root uses the upstream-compatible
integration, which takes it together with the modules written for it.

| Tool | Native | Upstream-compatible |
| --- | --- | --- |
| colmena | `caisson-colmena`: the nodes are NixOS configurations nested in the colmena configuration, with the `deployment` options from the `colmena-deployment` module | `colmena`: a hive in the form that colmena's `makeHive` takes, with `meta`, `defaults`, and the nodes |
| disko | `caisson-disko`: a disk layout. The disk layout declares the NixOS configurations installed on its disks in `caisson.nixos.configurations`. | `disko`: a standalone layout, or a NixOS configuration that selects the `disko` module and sets `disko.devices` |
| nixos-facter | `caisson-facter`: the hardware in a computer, read from its nixos-facter report. caisson checks the report against the report versions it knows. A project can add options for more of the report. The hardware configuration declares the NixOS configurations and disk layouts on that computer. | none: a NixOS configuration reads a `facter.json` by setting nixpkgs' `hardware.facter.reportPath` |
| microvm.nix | `caisson-microvm`: guests nested in the NixOS configuration that runs them, which gets the `microvm-host` module | `microvm`: a guest in the form that microvm.nix reads |
| NixOps4 | `caisson-nixops4-composite` and `caisson-nixops4-resource`: composites and resources with caisson configurations nested in them | `nixops4`: the root modules in the form that `mkRoot` takes |

The guides use the native integrations:
[colmena, NixOS, and home-manager](../guides/nixos-home-manager-colmena.md)
declares a caisson-colmena configuration, and
[Hardware and disks](../guides/hardware-and-disks.md) declares a
caisson-facter configuration and a caisson-disko configuration.

## Minimal integrations

`nixos-minimal` and `home-manager-minimal` evaluate the `nixos` and
`homeManager` classes with fewer of the tool's modules than `nixos`
and `home-manager`. `nixos-minimal` evaluates with `evalModules` from
nixpkgs' `nixos/lib` and none of NixOS' modules, so the configuration
declares every option it uses. Its package set is the `pkgs` module
argument instead of `nixpkgs.pkgs`. It declares no `toplevel` check,
and it activates no home-manager configuration nested in it.
`home-manager-minimal` evaluates with home-manager's necessary modules
alone, and the configuration imports the other modules it uses from
the `modulesPath` argument. Its outputs and its `activation` check
are the same as those of `home-manager`. A minimal configuration is
registered in `configs/nixos-minimal/` or
`configs/home-manager-minimal/` and published beside the full
integration's configurations. A configuration that uses a few of the
tool's modules, such as a test of a module of the class, uses the
minimal integration and evaluates only the modules it imports.

## Ecosystem sources

An ecosystem source is the source tree or flake of a project that an
integration evaluates code from.
[Ecosystem sources](../concepts/ecosystem-sources.md) describes them,
and
[Where caisson finds an ecosystem source](../concepts/ecosystem-sources.md#where-caisson-finds-an-ecosystem-source)
gives the places a key resolves its source from. Integrations can
share a key, each with a different evaluator over the same source.
Each key takes a source of one shape.

| Key | Source |
| --- | --- |
| `nixpkgs-lib` | a source tree that holds nixpkgs' `lib` directory, or that directory |
| `nixpkgs` | nixpkgs source tree |
| `nixos` | nixpkgs source tree |
| `flake-parts` | flake-parts source tree |
| `nix-darwin` | nix-darwin flake or source tree |
| `home-manager` | home-manager source tree |
| `hjem` | hjem flake or source tree |
| `colmena` | colmena flake |
| `nixops4` | NixOps4 flake |
| `nixops4-nixos` | nixops4-nixos flake |
| `disko` | disko flake or source tree |
| `microvm` | microvm.nix flake or source tree |
| `terranix` | terranix flake or source tree |
| `system-manager` | system-manager flake |
| `treefmt-nix` | treefmt-nix flake or source tree |
| `nvf` | nvf flake |
| `nixvim` | nixvim flake or source tree |
| `nix-topology` | nix-topology flake or source tree |
| `kubenix` | kubenix flake or source tree |
| `nixidy` | nixidy flake |

The nixpkgs library that the integrations call is loaded by caisson's
`nixpkgs-lib` integration, from the source resolved under the
`nixpkgs-lib` key.

### What each integration reads from its source

- `caisson.nixos` takes the NixOS module collection under the `nixos`
  key (it evaluates `nixos/lib/eval-config.nix` from it).
  `caisson.nixos-minimal` takes the same key and evaluates
  `nixos/lib`'s `evalModules` from it. `caisson.nixos-test` takes the
  same key and evaluates the modules that make up the NixOS test
  framework with `evalTest` from `nixos/lib`.
- `caisson.nixpkgs` takes a nixpkgs source tree under the `nixpkgs`
  key, for the package set and its configuration.
- `caisson.caisson-microvm` and `caisson.microvm` take the microvm.nix
  flake or source tree under the `microvm` key. That source holds the
  guest module at `nixos-modules/microvm` and the host module at
  `nixos-modules/host`. `caisson.microvm` evaluates its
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
  under its `topology` directory. It extends the package set with the
  overlay in its `pkgs/default.nix`. By default, the nearest NixOS
  configurations nested in a nix-topology configuration import the
  NixOS module in nix-topology's `nixos/module.nix`.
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
  the composed library alone. The structural integration evaluates
  only caisson's core module. The nemacs core module is the module
  that the nemacs flake registers for the class, which it registers
  when the nemacs project is listed in `projects`.

### What each source must hold

Each integration checks the source it resolves before its evaluator
reads it, and refuses a source that lacks a file or attribute in this
table.
[A source of the wrong kind](../concepts/ecosystem-sources.md#a-source-of-the-wrong-kind)
describes the refusal.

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
