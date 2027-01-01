# Checks, upgrades, and topside

A flake with many configurations raises questions that `nix flake
show` does not answer. Which configuration is nested in which? Which
modules does a configuration import, and where did each come from?
Does each configuration evaluate and build? Which revision is each
dependency pinned to, and what would an update move it to?
[topside](../reference/topside.md) is the command-line tool for a
caisson project. It answers each of these. caisson also declares
checks for each configuration other than a package config.
`nix flake check` and `topside check build` build those that the
caisson top gathers, as [Checks](#checks) describes.

A configuration, in caisson, is a file that caisson evaluates with
one tool, such as a NixOS configuration.
[Configurations and modules](../concepts/configurations-and-modules.md)
describes configurations. A configuration that another configuration
declares is nested in it, as
[Nested configurations](../concepts/nested-configurations.md)
describes.

topside prints what it reads from the manifest, the data caisson
records about each configuration. The caisson top, the outermost
configuration, publishes the manifest with the flake outputs.
The [Overview](../overview.md#terms) defines
both.

[Getting started](../getting-started.md#running-topside)
shows how to run topside and how it finds a project. The commands
below run topside on the examples from the other guides. CI checks
those examples with topside too. The [topside
reference](../reference/topside.md) describes every command.

## Naming a configuration

A topside command is a noun and a verb, such as
`configuration tree`. A command that reads one configuration takes
an attribute path that points to it. A name that the caisson top
publishes is such a path. The caisson top publishes each configuration
it exports as `configurations.<integration>.<name>`, such as
`configurations.nixos.box-1`. A name in an output derived from it,
such as `nixosConfigurations.box-1`, names the same configuration.
Attribute names after a published name step into the child
configurations, so `configurations.nixos.laptop.alice` is the
home-manager configuration `alice` nested in the NixOS configuration
`laptop`. The full path to a
manifest, as `configuration tree --paths` and `ancestor list` print
it, works as well.

## Inspecting

| Command | Prints |
| --- | --- |
| `configuration tree` | the configurations, drawn as a tree under the caisson top, and the names they are published under, with the name in `configurations` first |
| `manifest show <path>` | the manifest fields, each with the command that prints it in full |
| `ancestor list <path>` | the configurations above a configuration, and the nearest of each integration |
| `selection show <path>` | the modules a configuration imports and where each selection comes from |
| `pkgset list` | the package configs, their systems, and their overlays |
| `dependency list` | the pinned dependencies, with their revisions and updaters |
| `ecosystem list <path>` | each ecosystem a configuration uses, such as nixpkgs, NixOS, and home-manager, with its source and revision and how the source was chosen |
| `export list` | each published name, the configuration it came from, and the code that named it |
| `history show <path>` | the events that built a configuration |
| `namespace show <path>` | the names under `lib.caisson`, and under `lib.caisson-core`, which `lib.caisson` mirrors, in the library a configuration is evaluated with |
| `option list <path> <substring>`, `option show <path> <option path>` | the options whose path contains the substring, and the declarations, definitions, and value for the named option |
| `value show <path> <value path>` | a value under the evaluation result for a configuration, as JSON |
| `package show <package set path> <package>` | the overrides and the `callPackage` that made a package in a set |
| `profile list <path>` | the Nix profiles for a configuration |

`--json` prints what a command read as JSON. For the NixOS
configuration of [Hardware and disks](hardware-and-disks.md), the
first lines of `manifest show` are:

```console
$ topside manifest show nixosConfigurations.box-1
{{#include ../../tests/examples/topside/hardware-disks-manifest-show.txt}}
```

## Checks

An integration is the part of caisson that evaluates one kind of
configuration. [Integrations](../reference/integrations.md) lists the
integrations. An integration can declare checks for its
configurations. The NixOS integration declares `toplevel`, which
builds the system closure. caisson-disko declares `format`, which
builds the format script for the disk layout. The caisson top
collects the checks from every configuration nested in it, other
than a package config, a
[deferred configuration](../reference/lib.md#deferred-configurations),
or a configuration nested in a deferred configuration. By
default, it publishes them under `checks.<system>`, so
`nix flake check` builds them. The manifest says what each check
checks, and `topside check list` prints it:

```console
$ topside check list
path:…/examples/hardware-disks?lastModified=…&narHash=…   4 checks for x86_64-linux

name         category   needs   stages   description
evaluation   eval                        the configuration defines no option that does not exist, its assertions hold, and caisson refuses none of its arguments
format       build                       the format script of the disk layout, which disko's command runs, builds
registries   eval                        every registry entry can be read, and every registry entry that defines an option under `caisson` imports a module that declares it
toplevel     build                       the system closure of the NixOS configuration builds

declared
  evaluation   caisson-facter box-1                                       caisson: lib-overlays/integrations/module-configuration.nix:797, homelab: configs/flake-parts/homelab/default.nix:7
  format       caisson-facter box-1 / caisson-disko box-1                 caisson: lib-overlays/caisson-disko/default.nix:616, homelab: configs/caisson-facter/box-1/default.nix:9
  registries   the caisson top                                            caisson: lib-overlays/integrations/registries-check.nix:760
  toplevel     caisson-facter box-1 / caisson-disko box-1 / nixos box-1   caisson: lib-overlays/nixos/default.nix:287, homelab: configs/caisson-disko/box-1/default.nix:34

categories
  build       The artifact itself builds: a system closure, an activation package, a package.
  eval        An assertion on evaluation, as a derivation that builds nothing and fails when the assertion does.
  format      The source files are formatted as the formatter configuration says.
  qemu        A test that boots firmware, a kernel or a disk image in a QEMU process it starts in the build, without the NixOS test driver, passes.
  unit        The unit tests of Nix code pass, run with nix-unit.
  vm          A test that runs virtual machines with the NixOS test driver passes.
```

`topside check build` builds the checks you select by name, with
`--category`, or with `--stage`. With no selector, it builds all of
them. It evaluates the derivations for the selected checks and no
others:

```console
$ topside check build registries
path:…/examples/hardware-disks?lastModified=…&narHash=…   1 of 4 checks for x86_64-linux selected   (name registries)

registries   eval   present   /nix/store/…-registries

every selected check passed
```

```sh
topside check build --category eval
topside check build --no-run
```

`--no-run` builds nothing and reports whether each selected check is
in the local store or in a cache. A configuration turns a check off
with `caisson.checks.<name>.enable = false` and declares more checks
under `caisson.checks`. In a flake-parts configuration, these are
under `perSystem`, beside flake-parts' `checks`, whose entries are
`build` checks. The [Options](../reference/options.md)
reference describes `caisson.checks`, the categories, and the stages.

### Integration checks

Each integration declares checks. The
[integrations table](../reference/integrations.md) lists the check
that each integration declares. The flake-parts integration
declares a check for each package in the `packages` output, named
after the package.
`hello-package` builds the `hello` package. A `checks` entry under
such a name is refused, and so is a `caisson.checks` entry with a
`derivation`. A `caisson.checks` entry without a `derivation`
annotates the check for that package.

### The `evaluation` check

The `evaluation` check is in the `eval` category and builds nothing.
It fails when the configuration defines an option that does not
exist, when one of its assertions fails, or when caisson refuses one
of its arguments. Every check on the configuration fails in those
cases. A configuration that has no check enabled for a system
declares the `evaluation` check for that system. Such a
configuration declares no other check, or turns off each check it
has, as a NixOS configuration with
`caisson.checks.toplevel.enable = false;` does. Each configuration
whose checks the caisson top gathers therefore has a check that fails
with its error. A structural configuration that declares no check
under `perSystem` has the
`evaluation` check, and so does a flake-parts configuration without
packages or checks. A misspelled option in such a configuration
fails its `evaluation` check. It fails no check on the configurations
beside it or nested in it.

The systems in force where a configuration is declared are the
systems that its parent evaluates nested configurations for. A
configuration evaluated for no system declares the `evaluation` check
for each of those systems. A structural configuration also declares
it for each system that its `caisson.forChildren.systems` leaves out,
among the systems in force where the configuration is declared. A
flake-parts configuration declares it for each such system that its
`systems` leaves out. A caisson top has the `registries` check on
each of those systems instead.

A `caisson.checks.evaluation` entry with `enable = false` turns the
check off. A configuration with that entry and no other enabled
check has no check that fails with its error. In a structural or
flake-parts configuration, the entry is declared under `perSystem`.
It turns the check off only for the systems `perSystem` is evaluated
for. In a configuration evaluated for no system, such as a colmena
configuration constructed without a `system`, the entry turns the
check off for each system in force. In such a configuration, a
`caisson.checks` entry with a `derivation` or a `top` is listed under
the entry's name and fails with an error that says so.

### The `registries` check

The caisson top declares `registries` for each system in force. A
registry is an attribute set of the files a project registers from
one directory, such as `modules/nixos/`, as
[Getting started](../getting-started.md#the-files) describes. The
check reads each registry entry. It fails on an entry that throws
when it is read, such as a stray file in a directory that caisson
reads into a registry. It also fails on a module that the project
itself registers whose file throws when it is imported, though
reading that module's entry does not throw.

The check evaluates each registry module that a configuration
selects, in that configuration. It also evaluates each module that
the project itself registers and no configuration selects. It
evaluates such a module alone, in a module evaluation that holds the
module and the modules it imports. A module that sets an option
under `caisson` passes when it imports the module that declares the
option. It needs the import because a configuration evaluated outside
caisson, such as one built with `nixpkgs.lib.nixosSystem`, declares
no option under `caisson`.

Evaluating a module alone gives it each argument that it or a module
it imports asks for beyond the arguments the module system gives,
such as `modulesPath`, `osClass`, or `inputs`. Each of those
arguments is a value that throws when it is read. The check skips an
unselected module whose evaluation alone throws. Such an evaluation
throws when the module imports another module through `modulesPath`,
for example. It also throws when the module's definitions depend on
`osClass`, or when its body throws whatever its arguments. The check
skips no module whose file throws when it is imported.

## Upgrades

`topside dependency upgrade` moves the pinned dependencies with the
tool that belongs to the pin system: `nix flake update` for a flake,
`npins` for npins. An updater decides which revision a dependency
moves to. The default updater is `native`, which moves the dependency
along the branch or ref its pin tracks. `upgrades` on `mkLib` sets
another updater for a dependency. The flake in
[Hardware and disks](hardware-and-disks.md) does that for disko:

```nix
{{#include ../../examples/hardware-disks/flake.nix:21:25}}
```

`topside dependency list` prints the updater for each dependency:

```console
$ topside dependency list
{{#include ../../tests/examples/topside/hardware-disks-dependency-list.txt}}
```

topside comes with these updaters besides `native`:

- `tag` picks the greatest tag that matches the `pattern` argument.
- `release` picks the newest release of a GitHub, GitLab, or
  SourceHut repository that is not marked as a preview.

```sh
topside dependency upgrade --dry-run
topside dependency upgrade disko
topside dependency upgrade nixpkgs --updater native
```

`--dry-run` prints the current revision for each dependency, the
revision it would move to, and the command that would move it. It
writes nothing. Without `--dry-run`, topside writes the pin files and
prints each change and the command that made it.
