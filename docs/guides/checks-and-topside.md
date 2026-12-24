# Checks, upgrades and topside

[topside](https://github.com/nix-caisson/topside) reads the manifest a
caisson top publishes and prints what it records: the configurations,
where each module came from, the pinned dependencies and the checks.
It also builds the checks and moves the pins. This guide runs it on
the examples of the other guides, which CI reads with topside too.

topside reads a flake with `--flake <ref>` and a Nix file with
`--file <path>`. With neither, it reads the flake of the nearest
directory upward that holds a `flake.nix`, else the `default.nix` of
the current directory. `--override-input` is passed to Nix. `topside
--help` lists the verbs, and the
[README of topside](https://github.com/nix-caisson/topside#readme)
describes each.

```sh
nix run github:nix-caisson/topside -- tree
nix run github:nix-caisson/topside -- --file ./default.nix tree
```

## Naming a configuration

A verb reads the manifest named by an attribute path. A name the caisson
top publishes is a path: `nixosConfigurations.box-1`. The names after a
published name are the configurations declared inside it, so
`nixosConfigurations.laptop.alice` is the home-manager configuration
`alice` declared inside the NixOS configuration `laptop`. The full path
of a manifest, as `tree` and `ancestors` print it, is a path too.

## Inspecting

| Verb | Prints |
| --- | --- |
| `tree` | the configurations, the configurations declared inside each, and the names they are published under |
| `record <path>` | the fields of a manifest, each with the verb that prints it in full |
| `ancestors <path>` | the configurations above a configuration, and the nearest of each integration |
| `selections <path>` | the modules a configuration imports and where each selection comes from |
| `pkgsets` | the package configs, their systems and overlays |
| `dependencies` | the pinned dependencies, with their revisions and updaters |
| `ecosystems <path>` | the parts of the stack, the source of each with its revision, and how the source was chosen |
| `exports <path>` | each published name, the configuration it came from, and the code that named it |
| `history <path>` | the events that built a configuration |
| `namespace <path>` | the names of `lib.caisson` and `lib.caisson-core` in the library of a configuration |
| `options <path> <substring>`, `option <path> <option>` | the options whose path holds the substring, and the declarations, definitions and value of one option |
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

An integration declares checks for its configurations: the NixOS
integration declares `toplevel`, which builds the system closure, and
caisson-disko declares `format`, which builds the format script. The
caisson top declares `registries`, an evaluation of the registries. The
[integrations table](integrations.md) lists the check of each
integration. The checks are published under `checks.<system>`, so
`nix flake check` builds them, and the check record says what each
checks:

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

`topside check` builds the checks it selects by name, `--category` or
`--stage`, and all of them with no selector. It evaluates the
derivations of the selected checks alone:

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
in the local store or a cache. A configuration turns a check off with
`caisson.checks.<name>.enable = false` and declares further checks
under `caisson.checks`. The [Options](../reference/options.md)
reference describes `caisson.checks`, the categories and the stages.

## Upgrades

`topside upgrade` moves the pinned dependencies with the tool of their
pin system: `nix flake update` for a flake, `npins` for npins. An
updater decides where a dependency goes. The default is `native`,
which moves the dependency along what its pin tracks. `upgrades` on
`mkLib` names another updater for a dependency, as the flake of
[Hardware and disks](hardware-and-disks.md) does for disko:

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

topside ships the updaters `tag`, which picks the greatest tag that
matches the argument `pattern`, and `release`, which picks the newest
release of a GitHub, GitLab or SourceHut repository that is not a
preview.

```sh
topside upgrade --dry-run
topside upgrade disko
topside upgrade nixpkgs --updater native
```

`--dry-run` prints where each dependency stands, where it goes and the
command that moves it, and writes nothing. Without it, topside writes the pin files and
prints each change and the command that made it.
