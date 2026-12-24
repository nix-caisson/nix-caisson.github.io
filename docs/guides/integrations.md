# Choosing an integration

An integration evaluates a kind of configuration. A configuration is
registered under the name of its integration,
`configs/<integration>/<name>/`, and declared with
`lib.caisson.<integration>.mkConfiguration`. The integration finds the
sources it evaluates by the keys in the table below, as
[Ecosystem sources](../concepts/ecosystem-sources.md) describes. The
column Check names the check that the integration declares for each
configuration, which `topside checks` lists and `nix flake check`
builds.

| Integration | Module class | Ecosystem key | Published as | Check |
| --- | --- | --- | --- | --- |
| `flake-parts` | `flake` | `flake-parts` | the outputs of the flake | |
| `structural` | `structural` | | the outputs of the configurations it holds | |
| `nixpkgs` | `nixpkgsConfig` | `nixpkgs` | package sets, in `pkgSets` of `mkLib` | |
| `nixos` | `nixos` | `nixos` | `nixosConfigurations.<name>` | `toplevel` |
| `nixos-minimal` | `nixos` | `nixos` | `nixosConfigurations.<name>` | |
| `nixos-test` | `nixosTest` | `nixos` | no output | `test` |
| `nix-unit` | `nixUnit` | | no output | `unit` |
| `home-manager` | `homeManager` | `home-manager` | `homeConfigurations.<name>`, `"<user>@<nixos>"` inside a NixOS configuration | `activation` |
| `home-manager-minimal` | `homeManager` | `home-manager` | `homeConfigurations.<name>` | |
| `hjem` | `hjem` | `hjem` | activated by the configuration it is declared inside | `manifest` |
| `darwin` | `darwin` | `nix-darwin`, `nixpkgs` | `darwinConfigurations.<name>` | `toplevel` |
| `system-manager` | `systemManager` | `system-manager`, `nixos` | `systemConfigs.<name>` | `toplevel` |
| `caisson-colmena` | `caisson-colmena` | `colmena` | `colmenaHive` | |
| `colmena` | `colmena` | `colmena` | `colmenaHive` | |
| `caisson-disko` | `caisson-disko` | `disko` | `diskoConfigurations.<name>` | `format` |
| `disko` | `disko` | `disko` | `diskoConfigurations.<name>` | `format` |
| `caisson-facter` | `caisson-facter` | | the manifest | |
| `caisson-microvm` | `caisson-microvm` | `microvm` | the guests of the NixOS configuration that runs them | |
| `microvm` | `nixos` | `microvm`, `nixos` | the guests of the NixOS configuration that runs them | `runner` |
| `caisson-nixops4-composite` | `caisson-nixops4-composite` | `nixops4` | `nixops4` | |
| `caisson-nixops4-resource` | `caisson-nixops4-resource` | `nixops4` | deployed by its composite | |
| `nixops4` | `nixops4Component` | `nixops4` | `nixops4` | |
| `terranix` | `terranix` | `terranix` | `terranixConfigurations.<name>` | `json` |
| `treefmt` | `treefmt` | `treefmt-nix` | `formatter.<system>` | `treefmt` |
| `nvf` | `nvf` | `nvf` | `nvfConfigurations.<system>.<name>` | `activation` |
| `nixvim` | `nixvim` | `nixvim` | `nixvimConfigurations.<system>.<name>` | `activation` |
| `nemacs` | `nemacs` | | `nemacsConfigurations.<system>.<name>` | `activation` |
| `topology` | `topology` | `nix-topology` | `topology.<system>` | `output` |
| `kubenix` | `kubenix` | `kubenix` | `kubenixConfigurations.<system>.<name>` | `result` |
| `nixidy` | `nixidy` | `nixidy` | `nixidyEnvs.<system>.<name>` | `environment` |

The [Library](../reference/lib.md) reference describes each integration
under `caisson.<integration>`.

## Native and upstream-compatible integrations

Some tools have two integrations. The integration with the `caisson-`
prefix is native: its configurations hold the configurations they act
on, declared inside them as any caisson configuration declares
another, and we recommend it for new configurations. The integration
without the prefix takes the configuration in the form the tool
documents, for porting an existing configuration with the modules
written for it.

| Tool | Native | Upstream-compatible |
| --- | --- | --- |
| colmena | `caisson-colmena`: the nodes are NixOS configurations declared inside the colmena configuration, with the `deployment` options from the module `colmena-deployment` | `colmena`: a hive as `makeHive` of colmena takes it, with `meta`, `defaults` and the nodes |
| disko | `caisson-disko`: a disk layout with the NixOS configurations installed onto it declared inside it | `disko`: a standalone layout, or a NixOS configuration that selects the module `disko` and sets `disko.devices` |
| nixos-facter | `caisson-facter`: a report checked against the report versions caisson knows, extensible with options of a project, with the NixOS configurations and disk layouts on the hardware declared inside it | none: a NixOS configuration reads a `facter.json` by setting nixpkgs' `hardware.facter.reportPath` |
| microvm.nix | `caisson-microvm`: guests declared inside the NixOS configuration that runs them, which gets the module `microvm-host` | `microvm`: a guest as microvm.nix reads it |
| NixOps4 | `caisson-nixops4-composite` and `caisson-nixops4-resource`: composites and resources that hold caisson configurations | `nixops4`: the root modules as `mkRoot` takes them |

The guides use the native integrations:
[NixOS, home-manager and colmena](nixos-home-manager-colmena.md)
declares a caisson-colmena configuration, and
[Hardware and disks](hardware-and-disks.md) declares a caisson-facter
and a caisson-disko configuration.
