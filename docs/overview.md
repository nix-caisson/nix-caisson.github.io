# Overview

This is the documentation for the framework's design and API.

caisson composes Nix libraries, modules and configurations across
ecosystems. Flakes are one way to enter it, and flake-parts is one of
its integrations; the framework also wraps NixOS, nix-darwin, Home
Manager, hjem, colmena, disko, terranix, system-manager, microvm.nix,
NixOps4 and others, and its library and module machinery is the same
under each.

New here? [Getting started](getting-started.md) sets up a first
project, as a flake or pinned with npins; the [FAQ](faq.md) answers the questions the concept
pages tend to raise.

**Reference** documents the exported surface: the
[Library](reference/lib.md) functions and the
[Options](reference/options.md).

**Conventions**: [Repository layout](layout.md) describes the
directory conventions the documentation and examples assume.

**Concepts** explain the machinery and the reasoning behind it, in
reading order:

- [Closed-over Dependencies](concepts/closed-over-dependencies.md): how
  modules and library overlays close over the defining flake's
  dependencies, and the explicit closure convention every registered
  thing follows.
- [Module classes](concepts/module-classes.md): class-keyed module
  registration and export.
- [Library overlays](concepts/library-overlays.md): namespaced,
  dependency-declaring `lib` composition, and the patterns for writing
  overlays.
- [Ecosystem sources](concepts/ecosystem-sources.md): why
  integrations pin nothing, and the places a source can come
  from.

**Deep dives**:
[How `lib` is composed](deep-dives/how-lib-is-composed.md) traces a
`mkLib` call from arguments to finished attrset, including the rules
that decide conflicts and composing through caisson-core directly.
[How dependencies are closed over](deep-dives/how-dependencies-are-closed-over.md)
traces the closure attrset from `mkLib` to a registered file,
including what each kind of registration receives and which values
cross flake boundaries.

**Guides** are worked examples that CI evaluates against caisson:

- [NixOS, home-manager and colmena](guides/nixos-home-manager-colmena.md):
  a home-manager configuration inside a NixOS configuration, inside a
  colmena configuration.
- [Modules and default selections](guides/modules.md): registering
  modules, the defaults a configuration adds for the configurations
  declared inside it, and selections that replace or append.
- [Package sets and other projects](guides/package-sets-and-projects.md):
  package configs and overlays, consuming another caisson project, and
  what a project exports.
- [Hardware and disks](guides/hardware-and-disks.md): a nixos-facter
  report, a disko layout and the NixOS configuration installed onto it.
- [Checks, upgrades and topside](guides/checks-and-topside.md):
  inspecting a project, building its checks and moving its pins.
- [Choosing an integration](guides/integrations.md): the integrations,
  what each publishes and checks, and the native and upstream-compatible
  pairs.
- [Testing](./testing.md): unit and integration testing, including
  `callConsumerFlake`, and the checks caisson publishes.
- [Evaluation weight](eval-weight.md): measuring and gating evaluation
  cost.

The [library reference](reference/lib.md) documents every shipped
integration, the `lib.caisson` API and the module options, and the
[options reference](reference/options.md) documents the `caisson.*`
options of every evaluation.

For a complete working flake with commentary, see
`examples/literate-flake/` in the repository. The repository README
covers the quick start.

---

Despite the org name, caisson is an independent project and is not
affiliated with, endorsed by, or sponsored by the NixOS Foundation.
Nix and NixOS are trademarks of the NixOS Foundation.
