# Checks, upgrades, and topside

[topside](https://github.com/nix-caisson/topside) is the command-line
tool for a caisson project. With topside you can list the
configurations of a flake, see where each module of a configuration
came from, see the pinned dependencies, build the checks, and move the
pins forward. topside reads all of this from the manifest that the
caisson top publishes. The manifest is the record caisson keeps of
each configuration, and the caisson top is the outermost configuration
of a project, as
[Getting started](../getting-started.md#the-caisson-top-configsflake-partsmy-project)
describes. This guide runs topside on the examples of the other
guides. CI checks those examples with topside too.

topside reads a flake with `--flake <ref>` and a Nix file with
`--file <path>`. Without either flag, it reads the flake in the
nearest directory upward that has a `flake.nix`, and otherwise the
`default.nix` of the current directory. topside passes
`--override-input` on to Nix. `topside --help` lists the verbs, and
the [README of topside](https://github.com/nix-caisson/topside#readme)
describes each verb.

```sh
nix run github:nix-caisson/topside -- tree
nix run github:nix-caisson/topside -- --file ./default.nix tree
```

## Naming a configuration

A verb takes an attribute path that points to a configuration. A
flake output that the caisson top publishes is such a path:
`nixosConfigurations.box-1`. Attribute names after a published name
step into the child configurations, so
`nixosConfigurations.laptop.alice` is the home-manager configuration
`alice` nested in the NixOS configuration `laptop`. The full path of a
manifest, as `tree` and `ancestors` print it, works as well.

## Inspecting

| Verb | Prints |
| --- | --- |
| `tree` | the configurations, the configurations nested in each, and the names they are published under |
| `record <path>` | the fields of a manifest, each with the verb that prints it in full |
| `ancestors <path>` | the configurations above a configuration, and the nearest of each integration |
| `selections <path>` | the modules a configuration imports and where each selection comes from |
| `pkgsets` | the package configs, their systems, and their overlays |
| `dependencies` | the pinned dependencies, with their revisions and updaters |
| `ecosystems <path>` | the source of each ecosystem a configuration uses, such as nixpkgs, NixOS, and home-manager, with its revision and how the source was chosen |
| `exports <path>` | each published name, the configuration it came from, and the code that named it |
| `history <path>` | the events that built a configuration |
| `namespace <path>` | the names of `lib.caisson` and `lib.caisson-core` in the library of a configuration |
| `options <path> <substring>`, `option <path> <option>` | the options whose path contains the substring, and the declarations, definitions, and value of an option |
| `value <path> <value path>` | a value under the evaluation result of a configuration, as JSON |
| `package <package set path> <package>` | the overrides and the `callPackage` that made a package of a set |
| `profiles <path>` | the Nix profiles of a configuration |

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

An integration declares checks for its configurations. The NixOS
integration declares `toplevel`, which builds the system closure, and
caisson-disko declares `format`, which builds the format script of the
disk layout. The caisson top declares `registries`. The check
evaluates each module in the
[registries](../getting-started.md#the-files) of the project. A module
that sets an option under `caisson` passes when it imports the module
that declares the option. The [integrations table](integrations.md) lists the
check of each integration. The checks are published under
`checks.<system>`, so `nix flake check` builds them. The check record
in the manifest says what each check checks:

```console
$ topside checks
...   3 checks for x86_64-linux

name         category   needs   stages   description
format       build                       the format script of the disk layout, which disko's command runs, builds
registries   eval                        every registry entry that defines an option under `caisson` imports a module that declares it
toplevel     build                       the system closure of the NixOS configuration builds

declared
  format       caisson-facter box-1 / caisson-disko box-1                 lib-overlays/caisson-disko/default.nix:373, configs/caisson-facter/box-1/default.nix:9
  registries   the caisson top                                            lib-overlays/integrations/default.nix:2612
  toplevel     caisson-facter box-1 / caisson-disko box-1 / nixos box-1   lib-overlays/nixos/default.nix:158, configs/caisson-disko/box-1/default.nix:34
```

`topside check` builds the checks you select by name, with
`--category`, or with `--stage`. With no selector, it builds all of
them. It evaluates the derivations of the selected checks and no
others:

```console
$ topside check registries
...   1 of 3 checks for x86_64-linux selected   (name registries)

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
under `caisson.checks`. The [Options](../reference/options.md)
reference describes `caisson.checks`, the categories, and the stages.

## Upgrades

`topside upgrade` moves the pinned dependencies with the tool of the
pin system: `nix flake update` for a flake, `npins` for npins. An
updater decides which revision a dependency moves to. The default
updater is `native`, which moves the dependency along the branch or
ref its pin tracks. `upgrades` on `mkLib` sets another updater for a
dependency. The flake of [Hardware and disks](hardware-and-disks.md)
does that for disko:

```nix
{{#include ../../examples/hardware-disks/flake.nix:24:28}}
```

`topside dependencies` prints the updater of each dependency:

```console
$ topside dependencies
pins from flake   (refs in flake.nix, revisions in flake.lock)
root   homelab   ...   no revision
  caisson       native    null   rev a9672ca50b38104fbd7f2e3521de633730c8deb6   narHash sha256-…
  disko         release   null   rev 725ea35e410ad83be4931d1bff7e090eacaf3563   narHash sha256-…   (default declared in flake.nix line 26)
  flake-parts   native    null   rev 31729ca8cbdb4fa927b34e5f4353e6a83f39e993   narHash sha256-…
  nixpkgs       native    null   rev 20b1ddd1aa5ace70c9468305030aa4f9ef79671b   narHash sha256-…
```

topside comes with these updaters besides `native`:

- `tag` picks the greatest tag that matches the argument `pattern`.
- `release` picks the newest release of a GitHub, GitLab, or
  SourceHut repository that is not marked as a preview.

```sh
topside upgrade --dry-run
topside upgrade disko
topside upgrade nixpkgs --updater native
```

`--dry-run` prints the current revision of each dependency, the
revision it would move to, and the command that would move it. It
writes nothing. Without `--dry-run`, topside writes the pin files and
prints each change and the command that made it.
