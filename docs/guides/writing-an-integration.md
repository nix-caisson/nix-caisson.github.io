# Writing an integration

An integration is the part of caisson that evaluates one kind of
configuration: `lib.caisson.nixos` evaluates NixOS configurations, and
`lib.caisson.home-manager` evaluates home-manager configurations.
A configuration is one evaluation of modules, such as one NixOS
system, registered as a file, as
[Configurations and modules](../concepts/configurations-and-modules.md)
describes. caisson ships integrations for the tools that
[Integrations](../reference/integrations.md) lists. A project can add an
integration for another tool that is built on the module system, from
one of its library overlays. An integration is the attribute set under
`lib.caisson`, such as `lib.caisson.nixos`, whose `mkConfiguration`
declares and evaluates one tool's configurations. A library overlay
adds functions to `lib`, as
[Library overlays](../concepts/library-overlays.md) describes.

In this example, the homelab flake adds an integration for
[git-hooks.nix](https://github.com/cachix/git-hooks.nix), a collection
of modules that describe the git hooks in a repository. The homelab
then declares a git-hooks configuration in its top configuration. The
top configuration is the outermost configuration, which caisson evaluates
into the flake outputs. `nix flake check` runs the hooks over the
repository, and `nix develop` installs them into its `.git/hooks`.

The project is
[`examples/git-hooks`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/git-hooks)
in this site's repository, and CI evaluates it against caisson's main
branch.

## File layout

```
flake.nix                                 pins git-hooks.nix
lib-overlays/default/default.nix          the integration
modules/gitHooks/default/default.nix      a module of the class gitHooks
configs/git-hooks/default/default.nix     the hooks of the repository
configs/flake-parts/homelab/default.nix   the top configuration
```

A module's class is the module system it is written for, and the
first directory under `modules/` names it.
[Module classes](../concepts/module-classes.md) describes classes.

## Pinning git-hooks.nix

`flake.nix`:

```nix
{{#include ../../examples/git-hooks/flake.nix}}
```

The `git-hooks` input is the git-hooks.nix source tree. The
integration evaluates the git-hooks.nix modules itself, so the input
is not a flake and brings none of the inputs from the git-hooks.nix
flake. That tree is the integration's ecosystem source, the upstream
source that it evaluates. The `git-hooks` entry in
`defaultEcosystemSrc` tells the integration which dependency holds
that source.
[Ecosystem sources](../concepts/ecosystem-sources.md) explains how an
integration finds the source for the tool it evaluates.

`libOverlays` registers the files in `lib-overlays/`. The integration
is the `lib-overlays/default/default.nix` library overlay, and the
project applies it because its name is `default`.

## Evaluating the git-hooks.nix modules

git-hooks.nix evaluates its modules in `nix/run.nix`: it calls
`lib.evalModules` with `modules/all-modules.nix`, and gives the
modules the `pkgs`, `tools`, and `rootSrc` arguments. The integration
makes the same call, with caisson's modules added. The `evaluate`
function in the library overlay evaluates one configuration for one
system:

```nix
{{#include ../../examples/git-hooks/lib-overlays/default/default.nix:evaluate}}
```

`evaluate` takes the arguments to the configuration, then its library
and its manifest. A manifest is the attribute set that caisson
records about a configuration: its name, its system, its parent, and
what it was evaluated with. Each call under
`lib.caisson.integrations` does a part of the work:

- [`resolveEcosystemSrc`](../reference/lib-caisson-integrations.md#lib.caisson.integrations.resolveEcosystemSrc)
  finds the git-hooks.nix source. It is the `ecosystemSrc` argument
  to the configuration, the `git-hooks` entry in
  `defaultEcosystemSrc`, or the dependency named `git-hooks`. `holds`
  lists the files the overlay imports from that source. A source that
  lacks one is refused with a message that names the configuration,
  the key, the source, and the file, before the overlay imports it.
  `ecosystemAccountOf`, returned under `ecosystems`, records where the
  source came from and carries the refusal. Through that account, a
  refused source fails this configuration and leaves the
  configurations beside it working.
- `pkgSetsForSystem` and `pkgSetOf` give the package set that caisson
  selected for the configuration. The hooks run with packages from
  that package set.
- `frameworkModules` gives the modules every configuration imports:
  caisson's options, and the module named `core` in the `gitHooks`
  class from each project. `moduleImportsOf` gives the modules the
  configuration selects, the modules named `default` unless it passes
  `moduleImports`. `configModuleOf` gives the configuration file,
  `configs/git-hooks/<name>/default.nix`, when the configuration
  passes no `configModule`.
- [`ecosystemSpecialArgsOf`](../reference/lib-caisson-integrations.md#lib.caisson.integrations.ecosystemSpecialArgsOf)
  and
  [`ecosystemArgsBeside`](../reference/lib-caisson-integrations.md#lib.caisson.integrations.ecosystemArgsBeside)
  merge the `ecosystemArgs` into the call. `ecosystemArgs` is an attribute set
  of arguments to `lib.evalModules`, such as `specialArgs`. A
  configuration made with `mkConfigurationWithEcosystemArgs` passes it
  to the evaluator for the tool. `ecosystemSpecialArgsOf` returns
  `{ value; modules; }`. `value` holds the special arguments, and the
  evaluation adds `modules` to its modules. A special argument that
  names a special argument the integration supplies, such as `lib`,
  is refused. `value` then holds the supplied argument. `modules`
  holds a module that fails the check on option definitions with the
  refusal, as a misspelled option fails that check.

`resolveEcosystemSrc`, `pkgSetsForSystem`, `pkgSetOf`, and
`ecosystemSpecialArgsOf` take a `context`, and their refusals open
with it. A refusal of an integration opens with `caisson.<namespace>`,
where `lib.caisson.<namespace>` holds the constructor the
configuration was made with. caisson's integrations follow this rule,
so the overlay passes `caisson.git-hooks` to each of these calls.
`messages.what` names the configuration in the refusals.

`upstream` is the module that stands in for `nix/run.nix`: it sets the
`pkgs` module argument and the `tools` and `rootSrc` options.
`rootSrc` is the tree the hooks run over, and it defaults to the
project root, from the manifest.

With `deferOptionCheck`, a configuration that fails does not fail the
outputs from other configurations. The module system checks the
option definitions each time `config` or `options` of an evaluation is
forced. A configuration that another configuration declares is
nested in it, as
[Nested configurations](../concepts/nested-configurations.md)
describes. To find the outputs that the top configuration publishes,
caisson evaluates the options under `caisson` in every nested
configuration other than a deferred configuration or a configuration
nested in a deferred configuration. If caisson evaluates them with the
check on, a misspelled option or a refusal in a single configuration fails every output that
the top configuration publishes. A git-hooks configuration with no file
under `configs/git-hooks/` is such a refusal. For a nested
configuration, `deferOptionCheck` evaluates the modules a second time
with the check off, for caisson to evaluate. For a top configuration,
it uses the evaluation as it is, with the check on. It returns `value`
and `confirm`. `value` is the evaluation, and each of its attributes
is forced only after the check passes. `confirm` is a function that returns its
argument after the check passes and the assertions hold.

`evaluate` returns these attributes:

- `value`, `config`, `options`, `graph`, and `confirm`, from
  `deferOptionCheck`;
- `modules`, the module list;
- `outputs`, the git-hooks.nix options that the top configuration uses:
  `run`, the derivation that runs the hooks, `shellHook`, which
  installs them, and `enabledPackages`, the packages that the enabled
  hooks use. Each passes through `confirm`, so a misspelled option or
  a refusal fails it.

## `mkModuleConfiguration`

The integration describes a git-hooks configuration with
`mkModuleConfiguration`:

```nix
{{#include ../../examples/git-hooks/lib-overlays/default/default.nix:configuration}}
```

`mkModuleConfiguration` turns `evaluate` into a configuration, which
caisson evaluates where a module declares it:

- `type` is the integration name, which the manifest records.
- `perSystem = true` evaluates the configuration once for each system,
  as caisson evaluates a NixOS configuration. A git-hooks
  configuration declared in the top configuration gets an evaluation result
  for each of the `systems` on `mkLib`.
- `selection` names the class the configuration selects modules
  from, and `defaultPkgs` selects its package set.
- `checkCategories` declares the `hooks` category, and `checks`
  declares the `git-hooks` check, the `run` derivation. By default,
  the top configuration publishes the checks of a git-hooks configuration in its
  `checks` output, so `nix flake check` builds it.

## `mkIntegration`

The integration is declared with `mkIntegration`:

```nix
{{#include ../../examples/git-hooks/lib-overlays/default/default.nix:integration}}
```

`mkIntegration` takes the integration name, its class, and its entry
points `mkConfiguration` and `mkConfigurationWithEcosystemArgs`.
The class is the module system its configurations
evaluate, here `gitHooks`. caisson keeps no list of classes, so a
module registered as `modules/gitHooks/<name>/default.nix` is of that
class. Each entry point names the arguments it takes, without `...`,
so a misspelled argument is refused with an error naming the entry
point.
`mkConfigurationWithEcosystemArgs` takes `ecosystemArgs` as well.

The overlay merges the `namespace` that `mkIntegration` returns over
`lib.caisson.git-hooks`, so an attribute that an earlier overlay put
there stays. Its `types` merges the same way. The namespace holds
`mkConfiguration`, `mkConfigurationWithEcosystemArgs`, the `class`, and what
`mkIntegration` adds:

- `mkModule`, which makes a module of the class;
- `types`, the `module` and `configuration` option types, for an
  option that takes a module of the class or a git-hooks configuration;
- `mkConfigurations`, which makes a configuration for every file under
  `configs/git-hooks/`, because `mkConfiguration` takes `configModule`
  as optional;
- `childrenModule`, the module that declares
  `caisson.children.git-hooks`, `caisson.exported.git-hooks`, and
  `caisson.exportNote.git-hooks`.

caisson declares those options for every `lib.caisson` attribute that
holds a `childrenModule`. So every homelab configuration has
the `caisson.children.git-hooks` option, as it has
`caisson.children.nixos`.

The overlay imports `caisson/integrations`, the caisson library
overlay that defines `lib.caisson.integrations`, and sets nothing
outside `lib.caisson.git-hooks`.

## The default module

Every git-hooks configuration imports the module
`modules/gitHooks/default/default.nix`, unless it selects its modules
itself:

```nix
{{#include ../../examples/git-hooks/modules/gitHooks/default/default.nix}}
```

The module is in the `gitHooks` class and named `default`, so every
git-hooks configuration in the project that passes no `moduleImports`
imports it. It enables `check-merge-conflicts`, a git-hooks.nix hook
that refuses a commit with conflict markers.

## Repository hooks

`configs/git-hooks/default/default.nix`:

```nix
{{#include ../../examples/git-hooks/configs/git-hooks/default/default.nix}}
```

The file sets git-hooks.nix options, as a module written for
git-hooks.nix does. It enables the `nixfmt` hook with the width that
the formatter in the project uses.

## The git-hooks configuration

The top configuration, `configs/flake-parts/homelab/default.nix`, declares
the git-hooks configuration:

```nix
{{#include ../../examples/git-hooks/configs/flake-parts/homelab/default.nix}}
```

`caisson.children.git-hooks.default` declares the git-hooks
configuration `default`, and the integration finds its file,
`configs/git-hooks/default/default.nix`, under that name.

The development shell uses the configuration's `shellHook` and
`enabledPackages` for the shell's system. The top configuration gets the
manifest from
`config.caisson.children.git-hooks.default.<system>`, and its
`outputs` are the `outputs` that `evaluate` returned. When a
configuration declares others, caisson evaluates it twice. In the
first evaluation, the childless one, the git-hooks configuration does
not exist, so the shell takes them only when
`lib.caisson.evalManifest.childless` is false.
[Child settings](../concepts/nested-configurations.md#child-settings)
explains the two evaluations.

## Running the hooks

```sh
nix flake check
nix develop
```

`nix flake check` builds the `git-hooks` check, which runs the
enabled hooks over the files in the repository. `nix develop` enters
the shell, and its `shellHook` installs the hooks, so `git commit`
runs them on the files in the commit.

[topside](../reference/topside.md) draws the git-hooks configuration
under the top configuration, and lists the check it declares:

```console
$ topside configuration tree
{{#include ../../tests/examples/topside/git-hooks-configuration-tree.txt}}
$ topside check list
{{#include ../../tests/examples/topside/git-hooks-check-list.txt}}
```

## Other projects

A project that lists the homelab in `projects` on `mkLib`, beside
caisson, applies the library overlays that the homelab exports. The
homelab's `default` overlay is one of them. That project's library
then has `lib.caisson.git-hooks`, and its configurations have the
`caisson.children.git-hooks` option. Its git-hooks
configurations can select the homelab's module, which is named
`homelab/default` there. Their files are registered from
`configs/git-hooks/` in that project.

## Alternative integrations

An integration that evaluates a class another integration owns, with
a different evaluator, is made with `mkAltIntegration`, as
`nixos-minimal` evaluates the `nixos` class. Its configurations are
declared under the integration that owns the class. The
[library reference](../reference/lib.md) describes `mkIntegration`,
`mkAltIntegration`, `mkModuleConfiguration`, and the functions under
`lib.caisson.integrations`.
