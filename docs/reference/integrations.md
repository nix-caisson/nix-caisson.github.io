# Integrations

This page lists caisson's integrations and what each one publishes
and checks. An integration is the attribute set under `lib.caisson`,
such as `lib.caisson.nixos`, whose `mkConfiguration` declares and
evaluates one tool's configurations.
A configuration is one evaluation of modules, such as one NixOS
system or one user's home-manager setup.
[Configurations and modules](../concepts/configurations-and-modules.md)
describes configurations. A configuration is registered as a file,
and the integration for its tool evaluates it. The `nixos`
integration evaluates NixOS configurations. In the conventional
layout, a NixOS configuration is registered in `configs/nixos/<name>/`
and declared with `lib.caisson.nixos.mkConfiguration`. The other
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
  configuration. For each configuration that the top configuration
  [gathers checks from](../guides/checks-and-topside.md#checks),
  [`topside check list`](topside.md#check-list) lists it, and
  `nix flake check` builds it. A configuration that has no
  check enabled for a system declares the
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

[Source use by integration](#source-use-by-integration)
says what an integration with two keys takes from the second one,
and how the integrations without a key evaluate.

A top configuration publishes each configuration it exports in its
`configurations` output, as `configurations.<integration>.<name>`.
`<integration>` is the integration whose `caisson.children` option
declares the configuration. A configuration of an integration that
evaluates another integration's class is declared under that
integration, so a microvm guest is in `configurations.nixos`. The
table names each integration's compatibility output, which the top
configuration derives from `configurations` through the integration's upstream
mapping. The values in a compatibility output are the values
in `configurations`. A configuration whose integration publishes no
output, such as a nixos-test or nix-unit configuration, is not in
`configurations` either.

| Integration | Compatibility output | Check |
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
| `treefmt-nix` | `formatter.<system>` | |
| `nvf` | `configurations.nvf.<name>` | `activation` |
| `nixvim` | `nixvimConfigurations.<system>.<name>` | `activation` |
| `nemacs` | `configurations.nemacs.<name>` | `activation` |
| `nix-topology` | `topology.<system>` | `output` |
| `kubenix` | `configurations.kubenix.<name>` | `result` |
| `nixidy` | `nixidyEnvs.<system>.<name>` | `environment` |

A top configuration with a root (`mkLib`'s `root`) that exports a
treefmt-nix configuration has the check `treefmt`, in the `format`
category. It checks the root with the treefmt-nix configuration that
`formatter.<system>` takes. A
treefmt-nix configuration declares no check, so it has the check
`evaluation`.

A structural configuration publishes the outputs of the configurations
nested in it. The nixpkgs configurations' package sets are published
in the `pkgSets` argument to `mkLib`. The flake-parts integration
declares a `<package>-package` check for each package in the
`packages` output. A home-manager configuration nested in a NixOS,
nix-darwin, or system-manager configuration is published as
`homeConfigurations."<name>@<configuration>"`. In that name,
`<configuration>` is the parent configuration's name. A hjem
configuration nested in a NixOS configuration is also published as
`hjemConfigurations.<name>`. The NixOS configuration activates it. A
caisson-microvm configuration publishes no output. Its guests are
published as `nixosConfigurations.<guest>`. A
caisson-nixops4-resource configuration publishes no output. The
composite it is nested in deploys it. nvf, nemacs, and kubenix define
no flake output, so a top configuration publishes their configurations in
its `configurations` output alone, which holds them by integration and
then by name. The
name of a configuration evaluated for more than one system starts
with its system, as in `configurations.nvf."x86_64-linux/editor"`.

The [Library](lib.md) reference describes each integration under
`caisson.<integration>`. For a tool that no caisson integration
evaluates, a project can add an integration from a library overlay.
[Writing an integration](../guides/writing-an-integration.md)
describes how.

## Native and upstream-compatible integrations

Some tools have two integrations. The integration with the `caisson-`
prefix is native. The configurations that a native integration acts
on are caisson configurations. They are nested in the configuration
that the native integration evaluates. A home-manager configuration
is nested in a NixOS configuration the same way.
[Nested configurations](../concepts/nested-configurations.md)
describes nesting. The integration without the prefix is
upstream-compatible. It takes an existing colmena hive, disko layout,
microvm.nix guest, or NixOps4 root in the form that the tool
documents, together with the modules written for it. A colmena hive,
for example, is in the form that colmena's `makeHive` takes.

| Tool | Native | Upstream-compatible |
| --- | --- | --- |
| colmena | `caisson-colmena` | `colmena` |
| disko | `caisson-disko` | `disko` |
| nixos-facter | `caisson-facter` | none |
| microvm.nix | `caisson-microvm` | `microvm` |
| NixOps4 | `caisson-nixops4-composite`, `caisson-nixops4-resource` | `nixops4` |

- In a `caisson-colmena` configuration, the nodes are NixOS
  configurations nested in the colmena configuration. They get the
  `deployment` options from the `colmena-deployment` module, which
  imports them from the caisson-colmena configuration's colmena
  source. The `colmena` integration takes a hive in the form that
  colmena's `makeHive` takes, with `meta`, `defaults`, and the nodes.
- A `caisson-disko` configuration is a disk layout. The disk layout
  declares the NixOS configurations installed on its disks in
  `caisson.children.nixos`. The `disko` integration takes a
  standalone layout. The other form of disko, a NixOS configuration
  that sets `disko.devices`, is a NixOS configuration that selects the
  `disko` NixOS module of caisson.
- A `caisson-facter` configuration is the hardware in a computer, read
  from its nixos-facter report. caisson checks the report against the
  report versions it supports. A project can add options for more of the
  report. The hardware configuration declares the NixOS configurations
  and disk layouts on that computer. nixos-facter has no
  upstream-compatible integration. A NixOS configuration reads a
  `facter.json` by setting nixpkgs' `hardware.facter.reportPath`.
- A `caisson-microvm` configuration's guests are nested in the NixOS
  configuration that runs them. That NixOS configuration selects the
  `microvm-host` module to run them, as `caisson/microvm-host` in a
  flake that lists caisson in `projects`. The guests get the
  `microvm-guest` module by default. The `microvm` integration takes a
  guest in the form that microvm.nix takes. The `microvm-host` module
  imports
  microvm.nix's host module from the composition's `microvm` source.
  It refuses a host with a guest on another microvm.nix
  source.
- `caisson-nixops4-composite` and `caisson-nixops4-resource` evaluate
  composites and resources with caisson configurations nested in them.
  The `nixops4` integration takes the root modules in the form that
  `mkRoot` takes.

The guides use the native integrations.
[colmena, NixOS, and home-manager](../guides/nixos-home-manager-colmena.md)
declares a caisson-colmena configuration.
[Hardware and disks](../guides/hardware-and-disks.md) declares a
caisson-facter configuration and a caisson-disko configuration.

## Minimal integrations

`nixos-minimal` and `home-manager-minimal` evaluate the `nixos` and
`homeManager` classes with fewer of the tool's modules than `nixos`
and `home-manager`. `nixos-minimal` evaluates with `evalModules` from
nixpkgs' `nixos/lib` and none of NixOS' modules, so the configuration
declares every option it uses. Its package set is the `pkgs` module
argument instead of `nixpkgs.pkgs`. It declares no `toplevel` check.
It activates no home-manager configuration nested in it.
`home-manager-minimal` evaluates with home-manager's necessary modules
alone. The configuration imports the other modules it uses from the
`modulesPath` argument. Its outputs and its `activation` check are
the same as `home-manager`'s. In the conventional layout, a minimal
configuration is registered in `configs/nixos-minimal/` or
`configs/home-manager-minimal/`. It is published beside the full
integration's configurations. With a minimal integration, a
configuration that uses a few of the tool's modules, such as a test
of one module, evaluates only the modules it imports.

## Ecosystem sources

An ecosystem source is an ecosystem's source tree or flake.
[Ecosystem sources](../concepts/ecosystem-sources.md) describes them.
[Resolution order](../concepts/ecosystem-sources.md#resolution-order)
gives the places a key resolves its source from. Integrations can
share a key, each with a different evaluator over the same source.
Each key takes a source of one shape.

| Key | Source |
| --- | --- |
| `nixpkgs-lib` | a source tree that holds nixpkgs' `lib` directory, or that directory |
| `nixpkgs` | nixpkgs flake or source tree |
| `nixos` | nixpkgs flake or source tree |
| `flake-parts` | flake-parts flake or source tree |
| `nix-darwin` | nix-darwin flake or source tree |
| `home-manager` | home-manager flake or source tree |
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

### Source use by integration

The integrations take the following from their sources. The last
entry lists the integrations that resolve no source:

- `caisson.nixos` takes the NixOS module collection under the `nixos`
  key. It evaluates `nixos/lib/eval-config.nix` from that source.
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
  the `nix-darwin` key. It evaluates `eval-config.nix` from that
  source. It also takes the nixpkgs source tree under the `nixpkgs`
  key, which it defines as nix-darwin's `nixpkgs.source`.
- `caisson.home-manager` takes a home-manager source tree.
- `caisson.hjem` takes the hjem flake or source tree. It evaluates the
  user module `modules/common/user.nix` from that source, with hjem's
  library from `lib.nix`.
- `caisson.caisson-colmena` and `caisson.colmena` take the colmena
  flake. They take the hive schema from its `lib.makeHive` and the
  deployment options from its `nixosModules`.
- `caisson.caisson-nixops4-composite`,
  `caisson.caisson-nixops4-resource`, and `caisson.nixops4` take the
  NixOps4 flake. They evaluate components with NixOps4's component
  modules under `nix/component`. The NixOS adapter takes the `local`
  provider from the `modules` of the NixOps4 flake that the resource
  resolves. caisson's `nixops4-apply` NixOS module takes the
  nixops4-nixos flake, for the `apply` NixOS module in its `modules`.
- `caisson.caisson-disko` and `caisson.disko` take the disko flake or
  source tree. They build disko's type library from its
  `lib/default.nix`. The `disko` NixOS module of caisson gives a
  NixOS configuration that selects it the NixOS module in the
  `module.nix` of disko, from the source that the composition
  declares or pins as `disko`.
- `caisson.terranix` takes the terranix flake or source tree and
  imports terranix's core from its `core/default.nix`.
  `caisson.nixvim` takes the nixvim flake or source tree and imports
  nixvim's library overlay from its `lib/overlay.nix` and its modules
  from `modules/top-level`. Neither evaluates the flake, so the nixpkgs
  and the other inputs that flake pins are not part of the
  configuration's closure.
- `caisson.system-manager` takes the system-manager flake and
  reproduces its `makeSystemConfig` against the flake's source tree.
  It imports the flake's `nix/lib.nix` for `printAttrPos` alone.
  It also takes the `nixos` key, for the NixOS module collection that
  it mixes into the evaluation.
- `caisson.flake-parts` takes the flake-parts flake or source tree and
  calls its `flake.nix` with the composed library as `nixpkgs-lib`.
- `caisson.treefmt-nix` takes the treefmt-nix flake or source tree
  under the `treefmt-nix` key. It imports treefmt-nix's library from
  its `default.nix`, which imports the options in `module-options.nix`.
- `caisson.nvf` takes the nvf flake under the `nvf` key. It imports
  nvf's library from its `lib` and its modules from
  `modules/modules.nix`. It passes them the flake `inputs`, which
  nvf's modules use.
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
  only caisson's core module. The nemacs integration's core module is
  the module that the nemacs flake registers for the `nemacs` class.
  The flake registers it when the nemacs project is listed in
  `projects`.

### Source requirements

Each integration checks the source it resolves before its evaluator
loads anything from it. It refuses a source that lacks a file or attribute in this
list.
[Refused sources](../concepts/ecosystem-sources.md#refused-sources)
describes the refusal.

- The `nixpkgs-lib` entry needs `lib/default.nix` and
  `lib/fixed-points.nix` from the `nixpkgs-lib` source. A source that
  is the `lib` directory itself holds `default.nix` and
  `fixed-points.nix` instead.
- `caisson.nixpkgs` needs `lib/default.nix`,
  `pkgs/top-level/default.nix`, `pkgs/top-level/stage.nix`,
  `pkgs/top-level/config.nix`, `pkgs/stdenv/booter.nix`, and
  `pkgs/stdenv/default.nix` from the `nixpkgs` source.
- `caisson.nix-darwin` needs `default.nix`, `lib/default.nix`, and
  `pkgs/top-level/default.nix` from the `nixpkgs` source.
- `caisson.nixos`, `caisson.nixos-minimal`, and `caisson.microvm` need
  `nixos/lib/default.nix`, `nixos/lib/eval-config.nix`, and
  `nixos/modules/module-list.nix` from the `nixos` source.
- `caisson.nixos-test` needs `nixos/lib/default.nix` from the `nixos`
  source.
- `caisson.system-manager` needs `nixos/lib/utils.nix`,
  `nixos/modules/module-list.nix`, `nixos/modules/config/nix.nix`, and
  `nixos/modules/services/system/userborn.nix` from the `nixos` source.
- `caisson.flake-parts` needs `lib.nix`, `modules/flake.nix`,
  `modules/perSystem.nix`, `extras/flakeModules.nix`, and
  `extras/modules.nix` from the `flake-parts` source. It imports
  `lib.nix` with every `.nix` file in `modules` as a built-in module
  and every `.nix` file in `extras` as an extra module, as the
  flake-parts flake does.
- `caisson.home-manager` and `caisson.home-manager-minimal` need
  `modules/lib/default.nix` and `modules/modules.nix` from the
  `home-manager` source.
- `caisson.nix-darwin` needs `eval-config.nix` from the `nix-darwin`
  source.
- `caisson.hjem` needs `modules/common/user.nix`, `lib.nix`,
  `modules/nixos/systemd.nix`, `manifest/v3.cue`, and
  `cli/package.nix` from the `hjem` source.
- `caisson.caisson-colmena` and `caisson.colmena` need the
  `lib.makeHive`, `nixosModules.deploymentOptions`,
  `nixosModules.assertionModule`, `nixosModules.keyChownModule`, and
  `nixosModules.keyServiceModule` attributes from the `colmena`
  source.
- The `colmena-deployment` NixOS module uses the colmena source of
  the caisson-colmena configuration that its NixOS configuration is
  nested in. A NixOS configuration nested in no caisson-colmena
  configuration uses the composition's `colmena` source, and needs
  the `nixosModules` attributes above from it.
- `caisson.caisson-nixops4-composite`,
  `caisson.caisson-nixops4-resource`, and `caisson.nixops4` need
  `nix/component/base-modules.nix`, `nix/component/resource.nix`,
  `nix/component/provider-values.nix`,
  `nix/component/provider-declarations.nix`, and the
  `modules.nixops4Provider` attribute from the `nixops4` source.
- The `nixops4-apply` NixOS module needs the `modules.nixos.apply`
  attribute from the `nixops4-nixos` source.
- `caisson.caisson-disko` and `caisson.disko` need `lib/default.nix`
  and `lib/types/disk.nix` from the `disko` source.
- The `disko` NixOS module needs `module.nix` from the `disko` source.
- `caisson.caisson-microvm` and `caisson.microvm` need
  `nixos-modules/microvm/default.nix` and
  `nixos-modules/host/default.nix` from the `microvm` source.
- The `microvm-host` NixOS module needs
  `nixos-modules/host/default.nix` from the composition's `microvm`
  source. It refuses a host with a guest on another microvm.nix
  source. A guest's source is the source of its caisson-microvm
  configuration, or the source that a microvm
  configuration resolves under the `microvm` key.
- `caisson.terranix` needs `core/default.nix` from the `terranix`
  source.
- `caisson.nixvim` needs `lib/overlay.nix` and
  `modules/top-level/default.nix` from the `nixvim` source.
- `caisson.nvf` needs `modules/modules.nix`, `lib/default.nix`, and
  the `inputs` attribute from the `nvf` source.
- `caisson.system-manager` needs `nix/lib.nix`,
  `nix/modules/default.nix`, `nix/modules/upstream/nixpkgs/default.nix`,
  `nix/modules/upstream/nixpkgs/userborn.nix`,
  `nix/packages/wrapper.nix`, `package.nix`, and the `inputs.userborn`
  attribute from the `system-manager` source.
- `caisson.treefmt-nix` needs `default.nix` and `module-options.nix`
  from the `treefmt-nix` source.
- `caisson.nix-topology` needs `topology/default.nix`,
  `nixos/module.nix`, and `pkgs/default.nix` from the `nix-topology`
  source.
- `caisson.kubenix` needs `lib/default.nix`, `lib/upstreamables.nix`,
  `lib/eval-modules.nix`, and `modules/default.nix` from the `kubenix`
  source.
- `caisson.nixidy` needs the `lib.mkEnv` attribute from the `nixidy`
  source.

Only a flake publishes attributes. A source given as a path publishes
no attribute, so a key that requires one takes the flake.
