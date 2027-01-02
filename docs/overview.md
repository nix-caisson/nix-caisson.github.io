# Overview

A Nix project that manages machines and users usually holds several
kinds of configuration. It can have NixOS configurations,
home-manager configurations for the users on each machine, a colmena
or NixOps4 deployment of the machines, disko disk layouts, and the
flake outputs. Each of these tools evaluates its configurations with
a separate function. Each function takes a list of modules and a
package set. A flake that combines the tools calls each function by
hand. It also decides which modules and which package set each call
gets.

A module that one flake publishes and another flake imports has a
second problem. In flake-parts, the module gets the `inputs` of the
flake that evaluates it, which is the importing flake. The importing
flake therefore has to pin every input that the module uses.

caisson is a Nix library for such projects. It does the following:

- It finds a project's library functions, modules, and configurations
  in separate files, each in a directory named after what it holds.
- It evaluates configurations for NixOS, nix-darwin, Home Manager,
  hjem, colmena, disko, terranix, system-manager, microvm.nix,
  NixOps4, flake-parts, and other tools. Each tool's configurations
  select their modules and their package set the same way.
- It lets a configuration declare configurations of other tools
  inside it, and lets those configurations use each other's
  settings without risking a cycle. A NixOS configuration can declare
  the home-manager configurations of its users. Each home-manager
  configuration can use the machine's settings, such as the user's
  account, and the NixOS configuration can use settings from the
  home-manager configurations. caisson evaluates a configuration
  once without its children and gives that result to the children,
  so no child can depend on itself through its parent. Sibling
  configurations use each other's settings only where their parent
  allows it, as the NixOS configurations in a colmena hive do.
- It evaluates each module and library function with the library
  and pinned dependencies of the project that defines it, not those
  of the project that uses it. A module that another flake imports
  keeps the versions its publisher pinned, and the importing flake
  needs no matching inputs.
- It works with and without flakes. A project can be a flake, or a
  plain `default.nix` whose dependencies are pinned with npins or
  read from a `flake.lock` by `lib.caisson.pins.flake-compat`. Flake
  and non-flake projects can depend on each other. A flake can list
  a project that has only a `default.nix` in `projects`, and a
  project without flakes can use a flake project by evaluating its
  `flake.nix` with `lib.caisson.callConsumerFlake`, with inputs it
  pins itself.

## Terms

The rest of the documentation uses the following terms. Getting
started shows each of them in a small project.

- A **module** is a module of the Nix module system, the kind that
  NixOS and flake-parts evaluate. Its **module class** is the module
  system it is written for, such as `nixos`, `homeManager`, or `flake`
  for flake-parts.
- A **configuration** is one evaluation of modules, such as one NixOS
  system or one user's home-manager setup. Each configuration has a
  name. By default, its main module is the file under that name in the
  project's `configs` directory.
- An **integration** is the attribute set under `lib.caisson`, such as
  `lib.caisson.nixos`, whose `mkConfiguration` declares and evaluates
  one tool's configurations. `lib.caisson.nixos` evaluates NixOS configurations,
  and `lib.caisson.home-manager` evaluates home-manager
  configurations. Each integration has a `mkConfiguration` function
  that declares a configuration.
- A **registry** is an attribute set, keyed by name, of a project's
  modules of one class, its configurations of one integration, its
  library overlays, its package overlays, its evaluation data
  directories (`evalDataDirs`), or its source directories
  (`sourceDirs`).
  `lib.caisson.modules.nixos` is the registry of NixOS modules, and
  `lib.caisson.configs.nixos` the registry of NixOS configurations. By default, caisson fills the module
  registries from `modules/<class>/<name>/default.nix` and the
  configuration registries from
  `configs/<integration>/<name>/default.nix`. A registry also holds
  the entries of that kind that the projects in `projects` export.
- One configuration is **nested** in another when the other sets
  it as a value of its `caisson.children` option. A laptop's NixOS
  configuration that sets `caisson.children.home-manager.alice` to a
  home-manager configuration has that home-manager configuration
  nested in it. The configuration that sets the option is the
  **parent**, and the configuration it sets is its **child**.
- The **top configuration** is a project's outermost configuration,
  the configuration with no parent that an integration's
  `mkTopConfiguration` finalizes. A flake-parts or structural top
  configuration evaluates into the flake outputs, and another
  integration's top configuration, such as a NixOS configuration,
  evaluates into its value. `flake.nix` or `default.nix` evaluates a
  project's top configuration, and it publishes the outputs. Every
  configuration other than a package config is nested in the top
  configuration. A package config is declared in `mkLib`'s `pkgSets`,
  and its parent is the library. The top configuration publishes the
  configurations exported to it in the output `configurations`, by
  integration and name, such as `configurations.nixos.laptop`. It
  derives a compatibility output from `configurations` for each
  integration that declares one, such as `nixosConfigurations`, which
  `nixos-rebuild` builds from.
- A configuration imports every module named `core` in its class. It
  also imports its **default selection**, unless it names its modules
  in the `moduleImports` argument to `mkConfiguration`. The default
  selection is every module named `default` in its class, followed by
  the modules that the configurations above it add through
  `caisson.forChildren`, `caisson.forNearestChildren`, and
  `caisson.forDirectChildren`, less the modules that it or they
  exclude.
- A **check** is a derivation that `nix flake check` builds, such as a
  test or a configuration's build result. Each configuration other
  than a package config declares checks. The top configuration
  publishes them under `checks.<system>`, other than the checks of a
  [deferred configuration](reference/lib.md#deferred-configurations)
  and of a configuration nested in a deferred configuration.
- The **manifest** is the data that caisson records about each
  configuration, such as its integration, its modules, and the outputs
  it is published under.
- **[topside](reference/topside.md)** is the command-line tool for a
  caisson project. It evaluates the project and prints what the
  manifests record.

## Consistency across integrations

Every integration selects modules, declares nested configurations,
declares checks, and records a manifest in the same way. That
includes an external integration written by following
[Writing an integration](guides/writing-an-integration.md). A
configuration nested in the top configuration behaves the same way
whatever integration evaluates it. This gives a project the
following:

- Selecting modules works the same way in every integration. Each
  integration's `mkConfiguration` takes `moduleImports`, which replaces
  the default selection, and `extraModuleImports`, which adds modules
  after the selection.
- Any configuration that evaluates modules can hold configurations of
  every integration. It declares each of them the same way, under
  `caisson.children.<integration>`. A parent can set
  `caisson.forChildren` to add modules to the default selection of its
  nested configurations of any class.
- Moving NixOS configurations from colmena to NixOps4 keeps their
  files, their modules, and the checks they declare. A NixOS
  configuration comes from the file `configs/nixos/<name>` and selects
  its modules from the registry of NixOS modules whether a colmena
  configuration or a NixOps4 resource declares it. The move replaces
  the colmena configuration with NixOps4 configurations. It also
  replaces colmena's `deployment` options with each NixOps4
  resource's settings.
- topside's commands work for every integration's configurations,
  because each integration records the same manifest.
  `topside configuration tree`, `topside selection show`, and
  `topside check list` print from it.
- When a nested configuration has a misspelled option or a failed
  assertion, only the outputs built from that configuration fail.
  This holds for the integrations that caisson provides.

## topside

topside lists the configurations, shows where each module in a
configuration came from, and lists the pinned dependencies. It also
builds the checks and moves the pins forward. In the project from
[colmena, NixOS, and home-manager](guides/nixos-home-manager-colmena.md),
`topside configuration tree` draws the configurations as a tree, each
with the flake output it is published under:

```console
$ topside configuration tree
{{#include ../tests/examples/topside/colmena-configuration-tree.txt}}
```

The first line is the top configuration, the flake-parts configuration
`homelab`. `colmenaHive` is the colmena configuration that deploys
the NixOS configurations drawn under it. alice's home-manager
configuration is drawn under the laptop's NixOS configuration because
the laptop's NixOS configuration declares it.
[Getting started](getting-started.md#running-topside)
shows how to run topside, and the [topside
reference](reference/topside.md) describes every command.

## Contents

The pages are in the order of the table of contents:

- [Getting started](getting-started.md) builds a first project and
  explains each file in it.
- [Repository layout](layout.md) lists the directories that caisson
  registers files from by default.
- The **Concepts** pages explain how caisson works and why.
  [Configurations and modules](concepts/configurations-and-modules.md)
  says how caisson uses each kind of file.
  [Module classes](concepts/module-classes.md) covers registering and
  exporting modules by class.
  [Nested configurations](concepts/nested-configurations.md) says what
  a parent gives its children.
  [Closed-over Dependencies](concepts/closed-over-dependencies.md)
  explains how a file gets the dependencies of the project that
  registered it.
  [Library overlays](concepts/library-overlays.md) covers how projects
  add functions to `lib`.
  [Ecosystem sources](concepts/ecosystem-sources.md) says where an
  integration gets nixpkgs, home-manager, or another upstream project.
- The **Guides** are worked examples, and CI evaluates each of them
  against caisson. They cover nesting home-manager in NixOS and NixOS
  in colmena, module selection, package configs, using
  another caisson project, hardware and disks, checks and topside, the
  list of integrations, writing an integration, testing, and
  evaluation cost.
- The **Deep dives** follow the library and the pinned dependencies
  through caisson's code.
- The **Reference** lists the [library functions](reference/lib.md)
  and the [module options](reference/options.md). The library
  reference also documents each integration that caisson ships.
- The [FAQ](faq.md) answers common questions about the concepts.
  [Compared with flake tools](positioning.md) compares caisson with
  plain flake-parts, flakelight, snowfall-lib, the dendritic pattern,
  and Den.

For a complete working flake with comments, see
`examples/literate-flake/` in the caisson repository. The caisson
README has a quick start.

---

Despite the org name, caisson is an independent project and is not
affiliated with, endorsed by, or sponsored by the NixOS Foundation.
Nix and NixOS are trademarks of the NixOS Foundation.
