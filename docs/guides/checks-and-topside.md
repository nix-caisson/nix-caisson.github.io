# Checks, upgrades, and topside

A flake with many configurations raises questions that `nix flake
show` does not answer. Which configuration is nested in which? Which
modules does a configuration import, and where did each come from?
Does each configuration evaluate and build? Which revision is each
dependency pinned to, and what would an update move it to?
[topside](https://github.com/nix-caisson/topside) is the command-line
tool for a caisson project, and it answers each of these. caisson
also declares checks for each configuration, which `nix flake check`
and `topside check` build.

The guide uses these caisson terms:

- A configuration is a file under `configs/<integration>/<name>/`
  that caisson evaluates with one tool, such as NixOS. An integration
  is the part of caisson that evaluates one kind of configuration.
  [Configurations and modules](../concepts/configurations-and-modules.md)
  describes configurations.
- A nested configuration is a configuration that another
  configuration, its parent, declares.
  [Nested configurations](../concepts/nested-configurations.md)
  describes what a parent gives.
- The caisson top is the outermost configuration, which caisson
  evaluates into the flake's outputs. The manifest is the data
  caisson records about each configuration, and the caisson top
  publishes it. topside prints what it reads from the manifest.
  [Getting started](../getting-started.md#the-caisson-top-configsflake-partsmy-project)
  introduces both.
- A registry is an attribute set of the files a project registers
  from one directory, such as `modules/nixos/`.
  [Getting started](../getting-started.md#the-files) introduces the
  registries.

[Getting started](../getting-started.md#running-topside-on-the-project)
shows how to run topside and how it finds a project. The commands
below run topside on the examples from the other guides. CI checks
those examples with topside too.

## Naming a configuration

A verb takes an attribute path that points to a configuration. A
flake output that the caisson top publishes is such a path:
`nixosConfigurations.box-1`. Attribute names after a published name
step into the child configurations, so
`nixosConfigurations.laptop.alice` is the home-manager configuration
`alice` nested in the NixOS configuration `laptop`. The full path to a
manifest, as `tree` and `ancestors` print it, works as well.

## Inspecting

| Verb | Prints |
| --- | --- |
| `tree` | the configurations, the configurations nested in each, and the names they are published under |
| `record <path>` | the manifest fields, each with the verb that prints it in full |
| `ancestors <path>` | the configurations above a configuration, and the nearest of each integration |
| `selections <path>` | the modules a configuration imports and where each selection comes from |
| `pkgsets` | the package configs, their systems, and their overlays |
| `dependencies` | the pinned dependencies, with their revisions and updaters |
| `ecosystems <path>` | each ecosystem a configuration uses, such as nixpkgs, NixOS, and home-manager, with its source and revision and how the source was chosen |
| `exports <path>` | each published name, the configuration it came from, and the code that named it |
| `history <path>` | the events that built a configuration |
| `namespace <path>` | the names under `lib.caisson` and `lib.caisson-core` in the library a configuration is evaluated with |
| `options <path> <substring>`, `option <path> <option>` | the options whose path contains the substring, and the declarations, definitions, and value for the named option |
| `value <path> <value path>` | a value under the evaluation result for a configuration, as JSON |
| `package <package set path> <package>` | the overrides and the `callPackage` that made a package in a set |
| `profiles <path>` | the Nix profiles for a configuration |

`--json` prints what a verb read as JSON.

```console
$ topside record nixosConfigurations.box-1
nixos box-1 (x86_64-linux) in caisson-disko box-1
  path                   children.caisson-facter.box-1.children.caisson-disko.box-1.children.system.x86_64-linux.children.nixos.box-1
  type                   nixos
  name                   box-1
  system                 x86_64-linux
  ...
  outputs                checks  exports  images  toplevel  vm  vmWithBootLoader
  ancestors              lib  caisson top (flake-parts)  caisson-facter box-1  … (5 in all)   (ancestors)
  ...
  pkgSet                 pkgSets.default, the default, since nothing selects   (pkgsets)
  moduleImports          (default) modules.nixos."caisson/default"  … (3 in all)   (selections)
```

## Checks

An integration can declare checks for its configurations. The NixOS
integration declares `toplevel`, which builds the system closure.
caisson-disko declares `format`, which builds the format script for
the disk layout. The caisson top collects the checks from every
configuration nested in it. By default, it publishes them under
`checks.<system>`, so `nix flake check` builds them. The manifest
says what each check checks, and `topside checks` prints it:

```console
$ topside checks
...   4 checks for x86_64-linux

name         category   needs   stages   description
evaluation   eval                        the configuration defines no option that does not exist, its assertions hold, and caisson refuses none of its arguments
format       build                       the format script of the disk layout, which disko's command runs, builds
registries   eval                        every registry entry can be read, and every registry entry that defines an option under `caisson` imports a module that declares it
toplevel     build                       the system closure of the NixOS configuration builds

declared
  evaluation   caisson-facter box-1                                       caisson: lib-overlays/integrations/default.nix:1970, homelab: configs/flake-parts/homelab/default.nix:7
  format       caisson-facter box-1 / caisson-disko box-1                 caisson: lib-overlays/caisson-disko/default.nix:375, homelab: configs/caisson-facter/box-1/default.nix:9
  registries   the caisson top                                            caisson: lib-overlays/integrations/default.nix:4824
  toplevel     caisson-facter box-1 / caisson-disko box-1 / nixos box-1   caisson: lib-overlays/nixos/default.nix:219, homelab: configs/caisson-disko/box-1/default.nix:34
```

`topside check` builds the checks you select by name, with
`--category`, or with `--stage`. With no selector, it builds all of
them. It evaluates the derivations for the selected checks and no
others:

```console
$ topside check registries
...   1 of 4 checks for x86_64-linux selected   (name registries)

registries   eval   present   /nix/store/bgil4pjkzzlkq1nr6c50rdy3hsxn5yyq-registries

every selected check passed
```

```sh
topside check --category eval
topside check --no-run
```

`--no-run` builds nothing and reports whether each selected check is
in the local store or in a cache. A configuration turns a check off
with `caisson.checks.<name>.enable = false` and declares more checks
under `caisson.checks`. In a flake-parts configuration, these are
under `perSystem`, beside flake-parts' `checks`, whose entries are
`build` checks. The [Options](../reference/options.md)
reference describes `caisson.checks`, the categories, and the stages.

### The checks each integration declares

The [integrations table](integrations.md) lists the check that each
integration declares. The flake-parts integration declares a check
for each package in the `packages` output, named after the package.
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
declares the `evaluation` check for that system, so each
configuration has a check that fails with its error. Such a
configuration declares no other check, or turns off each check it
has, as a NixOS configuration with
`caisson.checks.toplevel.enable = false;` does. A structural
configuration that declares no check under `perSystem` has the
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
its name and fails with an error that says so.

### The `registries` check

The caisson top declares `registries` for each system in force. The
check reads each registry entry. It fails on an entry that throws
when it is read, such as a stray file in a directory that a reader
reads. Another such entry is a module that the project itself
registers whose file throws when it is imported.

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

`topside upgrade` moves the pinned dependencies with the tool that
belongs to the pin system: `nix flake update` for a flake, `npins`
for npins. An updater decides which revision a dependency moves to.
The default updater is `native`, which moves the dependency along the
branch or ref its pin tracks. `upgrades` on `mkLib` sets another
updater for a dependency. The flake in
[Hardware and disks](hardware-and-disks.md) does that for disko:

```nix
{{#include ../../examples/hardware-disks/flake.nix:22:26}}
```

`topside dependencies` prints the updater for each dependency:

```console
$ topside dependencies
pins from flake   (refs in flake.nix, revisions in flake.lock)
root   homelab   ...   no revision
  caisson       native    github:nix-caisson/caisson            rev a9672ca…   narHash sha256-…
  disko         release   github:nix-community/disko            rev 725ea35…   narHash sha256-…   (default declared in homelab: flake.nix line 27)
  flake-parts   native    github:hercules-ci/flake-parts        rev 31729ca…   narHash sha256-…
  nixpkgs       native    github:NixOS/nixpkgs/nixos-unstable   rev 20b1ddd…   narHash sha256-…
  nixpkgs-lib   native    github:NixOS/nixpkgs/nixos-unstable   rev 20b1ddd…   narHash sha256-…   (follows [ "nixpkgs" ])
```

topside comes with these updaters besides `native`:

- `tag` picks the greatest tag that matches the `pattern` argument.
- `release` picks the newest release of a GitHub, GitLab, or
  SourceHut repository that is not marked as a preview.

```sh
topside upgrade --dry-run
topside upgrade disko
topside upgrade nixpkgs --updater native
```

`--dry-run` prints the current revision for each dependency, the
revision it would move to, and the command that would move it. It
writes nothing. Without `--dry-run`, topside writes the pin files and
prints each change and the command that made it.
