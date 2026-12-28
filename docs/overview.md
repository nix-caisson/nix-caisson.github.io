# Overview

caisson lets a Nix project keep its library functions, modules, and
configurations in separate files, and evaluates them with NixOS,
nix-darwin, Home Manager, hjem, colmena, disko, terranix,
system-manager, microvm.nix, NixOps4, flake-parts, and other tools. A
project can be a flake, or a plain `default.nix` with its
dependencies pinned by another tool, such as npins. The library
functions, the module registry, and the configuration files work the
same way with each tool. A configuration nested in the caisson top
behaves the same way whether an integration that caisson provides
evaluates it or an integration written by following
[Writing an integration](guides/writing-an-integration.md) does. It
takes its module from `configs/<integration>/<name>` when it is given
none, selects modules from `modules/<class>/<name>`, and declares
checks that the caisson top gathers under `checks.<system>`.

These rules give a user the following:

- Selecting modules works the same way in every integration. Each
  integration's `mkConfiguration` takes `moduleImports` and
  `extraModuleImports`. A configuration imports the modules named
  `core` in its class, and the modules named `default` unless it
  passes `moduleImports`.
- Any configuration that evaluates modules can hold configurations of
  every integration. It declares each of them the same way, under
  `caisson.<integration>.configurations`. `caisson.forChildren` adds
  modules to what nested configurations of any class select by
  default.
- Moving NixOS configurations from colmena to NixOps4 keeps their
  files, their modules, and the checks they declare. A NixOS
  configuration reads its file from `configs/nixos/<name>` and its
  modules from `modules/nixos/` whether a colmena configuration or a
  NixOps4 resource declares it. The move replaces the colmena
  configuration with NixOps4 configurations. It also replaces the
  `deployment` options that colmena reads with each NixOps4
  resource's settings.
- topside's commands work for every integration's configurations.
  `lib.caisson-core.mkConfiguration` records a manifest for each
  configuration. `topside tree`, `topside selections`, and
  `topside checks` read that manifest.
- When a nested configuration has a misspelled option or a failed
  assertion, only the outputs built from that configuration fail.
  This holds for the integrations that caisson provides.

[Compared with flake tools](positioning.md) compares these
conventions with those of plain flake-parts, flakelight,
snowfall-lib, and the dendritic pattern.

To set up a first project, start with
[Getting started](getting-started.md). The [FAQ](faq.md) answers
questions that come up when reading the concept pages.

[topside](https://github.com/nix-caisson/topside) is the command-line
tool for a caisson project. It shows the configurations, where each
module in a configuration came from, and the pinned dependencies. It
also builds the checks and moves the pins forward. In the project from
[colmena, NixOS, and home-manager](guides/nixos-home-manager-colmena.md),
`topside tree` lists the configurations, each with the flake output
it is published under:

```console
$ topside tree
...  (flake-parts)   homelab

package configs
  default   x86_64-linux

configurations
  caisson-colmena    colmenaHive                  colmenaHive
    nixos            laptop        x86_64-linux   nixosConfigurations.laptop
      home-manager   alice         x86_64-linux   homeConfigurations."alice@laptop"
    nixos            server-1      x86_64-linux   nixosConfigurations.server-1
```

A package config is a nixpkgs package set that the project defines,
here the one named `default`. `colmenaHive` is the colmena
configuration that deploys the NixOS configurations listed under it.
alice's home-manager configuration is listed under the laptop's NixOS
configuration because the laptop's NixOS configuration declares it.
[Getting started](getting-started.md#running-topside-on-the-project)
shows how to run topside.

**Reference** lists what caisson exports: the
[library functions](reference/lib.md) and the
[module options](reference/options.md). The library reference also
documents each integration that caisson ships.

**Conventions**: [Repository layout](layout.md) describes the
directories that the documentation and the examples use.

**Concepts** explain how caisson works and why. Read them in this
order:

- [Closed-over Dependencies](concepts/closed-over-dependencies.md): how
  a module or a library overlay reads the dependencies pinned by the
  project that registered it, through the first argument that each
  registered file takes.
- [Module classes](concepts/module-classes.md): how modules are
  registered and exported, keyed by module class, such as `nixos` or
  `homeManager`.
- [Library overlays](concepts/library-overlays.md): how projects add
  functions to `lib` under their names and declare the overlays they
  depend on, with patterns for writing overlays.
- [Ecosystem sources](concepts/ecosystem-sources.md): where an
  integration gets nixpkgs, home-manager, or another upstream project
  from, and why the integrations pin none of them.

**Deep dives**:
[How `lib` is composed](deep-dives/how-lib-is-composed.md) follows a
`mkLib` call from its arguments to the finished attribute set. It
covers the rules that decide conflicts, and building a library with
caisson-core directly.
[How dependencies are closed over](deep-dives/how-dependencies-are-closed-over.md)
follows the pinned dependencies from `mkLib` to a registered file. It covers what
each kind of registered file receives, and which values pass from one
flake to another.

**Guides** are worked examples, and CI evaluates each of them against
caisson:

- [colmena, NixOS, and home-manager](guides/nixos-home-manager-colmena.md):
  a home-manager configuration nested in a NixOS configuration, and
  the NixOS configuration nested in a colmena configuration.
- [Modules and default selections](guides/modules.md): registering
  modules, the defaults a configuration sets for its child
  configurations, and selections that replace the defaults or append
  to them.
- [Package configs](guides/package-configs.md): package configs, the
  overlays they apply, and the package set a configuration runs on.
- [Using another caisson project](guides/other-projects.md): using
  another caisson project, and what a project exports.
- [Hardware and disks](guides/hardware-and-disks.md): a nixos-facter
  report, a disko layout, and the NixOS configuration installed onto
  the disks.
- [Checks, upgrades, and topside](guides/checks-and-topside.md):
  inspecting a project, building its checks, and updating its pins.
- [Choosing an integration](guides/integrations.md): the integrations,
  what each one publishes and checks, and the tools that have both a
  caisson-native integration and an integration compatible with the
  upstream interface.
- [Testing](./testing.md): unit and integration tests, including
  `callConsumerFlake`, and the checks caisson publishes.
- [Evaluation weight](eval-weight.md): measuring and limiting the
  evaluation cost that caisson adds.

For a complete working flake with comments, see
`examples/literate-flake/` in the repository. The repository README
has a quick start.

---

Despite the org name, caisson is an independent project and is not
affiliated with, endorsed by, or sponsored by the NixOS Foundation.
Nix and NixOS are trademarks of the NixOS Foundation.
