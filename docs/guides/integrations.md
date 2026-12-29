# Choosing an integration

This page lists the tools that caisson evaluates configurations for,
and what caisson publishes and checks for each. An integration is the
part of caisson that evaluates one kind of configuration, such as
NixOS or home-manager. A configuration is a file that caisson
evaluates with one tool, as
[Configurations and modules](../concepts/configurations-and-modules.md)
describes. A configuration for the `nixos` integration is registered
in `configs/nixos/<name>/` in the conventional layout and declared
with `lib.caisson.nixos.mkConfiguration`. The other integrations
follow the same pattern with their names.

The table below lists the integrations.

- **Module class** is the module system that the modules of each
  configuration are written for. A configuration imports modules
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
  declares the [`evaluation`](checks-and-topside.md#the-evaluation-check)
  check for that system.

| Integration | Module class | Ecosystem key | Published as | Check |
| --- | --- | --- | --- | --- |
| `flake-parts` | `flake` | `flake-parts` | the flake outputs | `<package>-package` for each package in `packages` |
| `structural` | `structural` | | the outputs from the configurations nested in the structural configuration | |
| `nixpkgs` | `nixpkgsConfig` | `nixpkgs` | package sets, in the `pkgSets` argument to `mkLib` | |
| `nixos` | `nixos` | `nixos` | `nixosConfigurations.<name>` | `toplevel` |
| `nixos-minimal` | `nixos` | `nixos` | `nixosConfigurations.<name>` | |
| `nixos-test` | `nixosTest` | `nixos` | no output | `test` |
| `nix-unit` | `nixUnit` | | no output | `unit` |
| `home-manager` | `homeManager` | `home-manager` | `homeConfigurations.<name>`, or `"<name>@<configuration>"` when nested in a NixOS, nix-darwin, or system-manager configuration | `activation` |
| `home-manager-minimal` | `homeManager` | `home-manager` | `homeConfigurations.<name>`, or `"<name>@<configuration>"` when nested in a NixOS, nix-darwin, or system-manager configuration | `activation` |
| `hjem` | `hjem` | `hjem` | `hjemConfigurations.<name>`, also when nested in a NixOS configuration, which activates it | `manifest` |
| `nix-darwin` | `darwin` | `nix-darwin`, `nixpkgs` | `darwinConfigurations.<name>` | `toplevel` |
| `system-manager` | `systemManager` | `system-manager`, `nixos` | `systemConfigs.<name>` | `toplevel` |
| `caisson-colmena` | `caisson-colmena` | `colmena` | `colmenaHive` | |
| `colmena` | `colmena` | `colmena` | `colmenaHive` | |
| `caisson-disko` | `caisson-disko` | `disko` | `diskoConfigurations.<name>` | `format` |
| `disko` | `disko` | `disko` | `diskoConfigurations.<name>` | `format` |
| `caisson-facter` | `caisson-facter` | | the manifest | |
| `caisson-microvm` | `caisson-microvm` | `microvm` | no output; its guests are published as `nixosConfigurations.<guest>` | |
| `microvm` | `nixos` | `microvm`, `nixos` | `nixosConfigurations.<name>` | `runner` |
| `caisson-nixops4-composite` | `caisson-nixops4-composite` | `nixops4`, `nixops4-nixos` | `nixops4` | |
| `caisson-nixops4-resource` | `caisson-nixops4-resource` | `nixops4`, `nixops4-nixos` | deployed by its composite | |
| `nixops4` | `nixops4Component` | `nixops4`, `nixops4-nixos` | `nixops4` | |
| `terranix` | `terranix` | `terranix` | `terranixConfigurations.<name>` | `json` |
| `treefmt-nix` | `treefmt` | `treefmt-nix` | `formatter.<system>` | `treefmt` |
| `nvf` | `nvf` | `nvf` | `nvfConfigurations.<system>.<name>` | `activation` |
| `nixvim` | `nixvim` | `nixvim` | `nixvimConfigurations.<system>.<name>` | `activation` |
| `nemacs` | `nemacs` | | `nemacsConfigurations.<system>.<name>` | `activation` |
| `nix-topology` | `topology` | `nix-topology` | `topology.<system>` | `output` |
| `kubenix` | `kubenix` | `kubenix` | `kubenixConfigurations.<system>.<name>` | `result` |
| `nixidy` | `nixidy` | `nixidy` | `nixidyEnvs.<system>.<name>` | `environment` |

The [Library](../reference/lib.md) reference describes each integration
under `caisson.<integration>`.

## Native and upstream-compatible integrations

Some tools have two integrations. The integration with the `caisson-`
prefix is native. The configurations it acts on are caisson
configurations nested in a configuration that the native integration
evaluates, the same way a home-manager configuration is nested in a
NixOS configuration.
[Nested configurations](../concepts/nested-configurations.md)
describes nesting. We recommend the native integration for new
configurations. The integration without the prefix takes the
configuration in the form that the tool documents. Use it to bring
over an existing configuration together with the modules written for
it.

| Tool | Native | Upstream-compatible |
| --- | --- | --- |
| colmena | `caisson-colmena`: the nodes are NixOS configurations nested in the colmena configuration, with the `deployment` options from the `colmena-deployment` module | `colmena`: a hive in the form that colmena's `makeHive` takes, with `meta`, `defaults`, and the nodes |
| disko | `caisson-disko`: a disk layout. The disk layout declares the NixOS configurations installed on its disks in `caisson.nixos.configurations`. | `disko`: a standalone layout, or a NixOS configuration that selects the `disko` module and sets `disko.devices` |
| nixos-facter | `caisson-facter`: the hardware in a computer, read from its nixos-facter report. caisson checks the report against the report versions it knows. A project can add options for more of the report. The hardware configuration declares the NixOS configurations and disk layouts on that computer. | none: a NixOS configuration reads a `facter.json` by setting nixpkgs' `hardware.facter.reportPath` |
| microvm.nix | `caisson-microvm`: guests nested in the NixOS configuration that runs them, which gets the `microvm-host` module | `microvm`: a guest in the form that microvm.nix reads |
| NixOps4 | `caisson-nixops4-composite` and `caisson-nixops4-resource`: composites and resources with caisson configurations nested in them | `nixops4`: the root modules in the form that `mkRoot` takes |

The guides use the native integrations:
[colmena, NixOS, and home-manager](nixos-home-manager-colmena.md)
declares a caisson-colmena configuration, and
[Hardware and disks](hardware-and-disks.md) declares a caisson-facter
configuration and a caisson-disko configuration.

For a tool that no caisson integration evaluates,
[Writing an integration](writing-an-integration.md) adds one from a
library overlay in the project.
