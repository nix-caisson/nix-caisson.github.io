# Writing an integration

An integration is the part of caisson that evaluates one kind of
configuration: `lib.caisson.nixos` evaluates NixOS configurations, and
`lib.caisson.home-manager` evaluates home-manager configurations.
caisson ships integrations for the tools that
[Choosing an integration](integrations.md) lists. A project can add an
integration for another tool that is built on the module system, from
one of its library overlays.

In this example, the homelab flake adds an integration for
[git-hooks.nix](https://github.com/cachix/git-hooks.nix), a collection
of modules that describe the git hooks of a repository. The homelab
then declares a git-hooks configuration in its caisson top. `nix flake
check` runs the hooks over the repository, and `nix develop` installs
them into its `.git/hooks`.

The project is
[`examples/git-hooks`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/git-hooks)
in this site's repository, and CI evaluates it against caisson's main
branch.
[Configurations and modules](../concepts/configurations-and-modules.md)
and [Nested configurations](../concepts/nested-configurations.md)
explain the terms this guide uses.

## How the files of the project are organized

```
flake.nix                                 pins git-hooks.nix
lib-overlays/default/default.nix          the integration
modules/gitHooks/default/default.nix      a module of the class gitHooks
configs/git-hooks/default/default.nix     the hooks of the repository
configs/flake-parts/homelab/default.nix   the caisson top
```

## Pinning git-hooks.nix

`flake.nix`:

```nix
{{#include ../../examples/git-hooks/flake.nix}}
```

The input `git-hooks` is the source tree of git-hooks.nix. The
integration evaluates the modules of git-hooks.nix itself, so the
input is not a flake and brings none of the inputs of git-hooks.nix's
flake. The entry `git-hooks` of `defaultEcosystemSrc` tells
the integration which dependency holds that source.
[Ecosystem sources](../concepts/ecosystem-sources.md) explains how an
integration finds the source of the tool it evaluates.

`libOverlays` registers the files of `lib-overlays/`. The integration
is the library overlay `lib-overlays/default/default.nix`, and the
project composes it because its name is `default`.

## Evaluating the modules of git-hooks.nix

git-hooks.nix evaluates its modules in `nix/run.nix`: it calls
`lib.evalModules` with the file `modules/all-modules.nix`, and gives
the modules the arguments `pkgs`, `tools`, and `rootSrc`. The
integration makes the same call, with the modules of caisson added.
The function `evaluate` of the library overlay evaluates one
configuration for one system:

```nix
{{#include ../../examples/git-hooks/lib-overlays/default/default.nix:evaluate}}
```

`evaluate` takes the arguments of the configuration, then the library
and the manifest of the configuration. A manifest is the attribute set
that caisson records about a configuration: its name, its system, its
parent, and what it was evaluated with. Each call under
`lib.caisson.integrations` does a part of the work:

- `resolveEcosystemSrc` finds the source of git-hooks.nix: the
  `ecosystemSrc` of the configuration, the entry `git-hooks` of
  `defaultEcosystemSrc`, or the dependency named `git-hooks`. `holds`
  lists the files the overlay reads from that source. A source that
  lacks one is refused with a message that names the configuration,
  the key, the source, and the file, before the overlay imports it.
  `ecosystemAccountOf`, returned under `ecosystems`, records where the
  source came from and carries the refusal. Through that account, a
  refused source fails this configuration and leaves the
  configurations beside it working.
- `pkgSetsForSystem` and `pkgSetOf` give the package set that caisson
  selected for the configuration. The hooks run with the packages of
  that package set.
- `frameworkModules` gives the modules every configuration imports:
  the options of caisson, and the module named `core` of the class
  `gitHooks` from each project. `moduleImportsOf` gives the modules
  the configuration selects, the modules named `default` unless it
  passes `moduleImports`. `configModuleOf` gives the file of the
  configuration, `configs/git-hooks/<name>/default.nix`.
- `ecosystemSpecialArgsOf` and `ecosystemArgsBeside` merge the
  `ecosystemArgs` into the call. `ecosystemArgs` is an attribute set
  of arguments to `lib.evalModules`, such as `specialArgs`. A
  configuration made with `mkConfigurationWithEcosystemArgs` passes it
  to the evaluator of the tool. `ecosystemSpecialArgsOf` returns
  `{ value; modules; }`. `value` holds the special arguments, and the
  evaluation adds `modules` to its modules. A special argument that
  names a special argument the integration supplies, such as `lib`,
  is refused. `value` then holds the supplied argument. `modules`
  holds a module that fails the check of option definitions with the
  refusal, as a misspelled option fails that check.

`upstream` is the module that stands in for `nix/run.nix`: it sets the
module argument `pkgs` and the options `tools` and `rootSrc`.
`rootSrc` is the tree the hooks run over, and it defaults to the root
of the project, from the manifest.

With `deferOptionCheck`, a configuration that fails does not fail the
outputs of other configurations. The module system checks the option
definitions each time `config` or `options` is read from an
evaluation. To find the outputs of the caisson top, caisson reads the
options under `caisson` in every nested configuration. If caisson
reads them with the check on, a misspelled option or a refusal in a
single configuration fails every output of the caisson top. A
git-hooks configuration with no file under `configs/git-hooks/` is
such a refusal. For a nested configuration, `deferOptionCheck`
evaluates the modules a second time with the check off, for caisson
to read. At a caisson top it uses the evaluation as it is, with the
check on. It returns `value` and `confirm`. `value` is the
evaluation, and each of its attributes is read after the check
passes. `confirm` is a function that returns its argument after the
check passes and the assertions hold.

`evaluate` returns these attributes:

- `value`, `config`, `options`, `graph`, and `confirm`, from
  `deferOptionCheck`;
- `modules`, the module list;
- `outputs`, the options of git-hooks.nix that the caisson top uses:
  `run`, the derivation that runs the hooks, `shellHook`, which
  installs them, and `enabledPackages`, the packages of the enabled
  hooks. Each is read through `confirm`, so a misspelled option or a
  refusal fails it.

## Describing a configuration with `mkModuleConfiguration`

```nix
{{#include ../../examples/git-hooks/lib-overlays/default/default.nix:configuration}}
```

`mkModuleConfiguration` turns `evaluate` into a configuration, which
caisson evaluates where a module declares it:

- `type` is the name of the integration, which the manifest records.
- `perSystem = true` evaluates the configuration once for each system,
  as caisson evaluates a NixOS configuration. A git-hooks
  configuration declared in the caisson top gets an evaluation result
  for each of the `systems` on `mkLib`.
- `selection` names the class of the modules the configuration
  selects, and `defaultPkgs` selects its package set.
- `checkCategories` declares the category `hooks`, and `checks`
  declares the check `git-hooks`, the derivation `run`. caisson
  publishes the checks of every configuration in the `checks` output
  of the caisson top, so `nix flake check` builds it.

## Declaring the integration with `mkIntegration`

```nix
{{#include ../../examples/git-hooks/lib-overlays/default/default.nix:integration}}
```

`mkIntegration` takes the name of the integration, its class, and its
entry points `mkConfiguration` and `mkConfigurationWithEcosystemArgs`.
The class is the module system its configurations
evaluate, here `gitHooks`. caisson keeps no list of classes, so a
module registered as `modules/gitHooks/<name>/default.nix` is of that
class. Each entry point names the arguments it takes, without `...`,
so a misspelled argument is refused with the name of the entry point.
`mkConfigurationWithEcosystemArgs` takes `ecosystemArgs` as well.

The overlay sets `lib.caisson.git-hooks` to the `namespace` that
`mkIntegration` returns. The namespace holds `mkConfiguration`,
`mkConfigurationWithEcosystemArgs`, the `class`, and what
`mkIntegration` adds:

- `mkModule`, which makes a module of the class;
- `types`, the option types `module` and `configuration`, for an
  option that takes a module of the class or a git-hooks configuration;
- `mkConfigurations`, which makes a configuration for every file under
  `configs/git-hooks/`, because `mkConfiguration` takes `configModule`
  as optional;
- `configurationsModule`, the module that declares
  `caisson.git-hooks.configurations` alone.

caisson declares that option for every attribute of `lib.caisson`
that holds a `configurationsModule`. So every configuration of the
homelab has the option `caisson.git-hooks.configurations`, as it has
`caisson.nixos.configurations`.

The overlay imports `caisson/integrations`, the library overlay of
caisson that defines `lib.caisson.integrations`, and sets nothing
outside `lib.caisson.git-hooks`.

## A module that every git-hooks configuration imports

`modules/gitHooks/default/default.nix`:

```nix
{{#include ../../examples/git-hooks/modules/gitHooks/default/default.nix}}
```

The module is of the class `gitHooks` and named `default`, so every
git-hooks configuration of the project that passes no `moduleImports`
imports it. It enables `check-merge-conflicts`, a hook of git-hooks.nix
that refuses a commit with conflict markers.

## The hooks of the repository

`configs/git-hooks/default/default.nix`:

```nix
{{#include ../../examples/git-hooks/configs/git-hooks/default/default.nix}}
```

The file sets the options of git-hooks.nix, as a module written for
git-hooks.nix does. It enables the hook `nixfmt` with the width that
the formatter of the project uses.

## Declaring the git-hooks configuration in the caisson top

`configs/flake-parts/homelab/default.nix`:

```nix
{{#include ../../examples/git-hooks/configs/flake-parts/homelab/default.nix}}
```

`caisson.git-hooks.configurations.default` declares the git-hooks
configuration `default`, and the integration finds its file,
`configs/git-hooks/default/default.nix`, under that name.

The development shell uses the configuration's `shellHook` and
`enabledPackages` for the shell's system. The caisson top
gets the manifest of the configuration from
`config.caisson.git-hooks.configurations.default.<system>`, and its
`outputs` are the `outputs` that `evaluate` returned. When a
configuration declares others, caisson evaluates it twice. In the
first evaluation, the childless one, the git-hooks configuration does
not exist, so the shell takes them only when
`lib.caisson.evalManifest.childless` is false.
[Using a nested configuration's settings in its parent](../concepts/nested-configurations.md#using-a-nested-configurations-settings-in-its-parent)
explains the two evaluations.

## Running the hooks

```sh
nix flake check
nix develop
```

`nix flake check` builds the check `git-hooks`, which runs the
enabled hooks over the files of the repository. `nix develop` enters
the shell, and its `shellHook` installs the hooks, so `git commit`
runs them on the files of the commit.

topside lists the git-hooks configuration under the caisson top, and
the check it declares:

```console
$ topside tree
...  (flake-parts)   homelab

package configs
  default   x86_64-linux

configurations
  git-hooks   default   x86_64-linux

$ topside checks
...   2 checks for x86_64-linux

name         category   needs   stages   description
git-hooks    hooks                       the enabled hooks pass on the source tree
registries   eval                        every registry entry can be read, and every registry entry that defines an option under `caisson` imports a module that declares it
...
```

## Using the integration in another project

A project that lists the homelab in `projects` on `mkLib`, beside
caisson, composes the library overlays that the homelab exports. The
homelab's overlay `default` is one of them. The library of that
project then has `lib.caisson.git-hooks`, and its configurations have
the option `caisson.git-hooks.configurations`. Its git-hooks
configurations can select the homelab's module, which is named
`homelab/default` there. They read their files from
`configs/git-hooks/` of that project.

## Where to read more

An integration that evaluates the class of another integration with a
different evaluator is made with `mkAltIntegration`, as `nixos-minimal`
evaluates the class `nixos`. Its configurations are declared under the
integration that owns the class. The
[library reference](../reference/lib.md) describes `mkIntegration`,
`mkAltIntegration`, `mkModuleConfiguration`, and the functions under
`lib.caisson.integrations`.
