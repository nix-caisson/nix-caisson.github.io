# topside

[topside](https://github.com/nix-caisson/topside) is the command-line
tool for a caisson project. It prints the records of a top configuration,
builds the checks the top configuration lists, and moves the project's
pinned dependencies. This page describes every command, how topside
finds the project, and how to install it.

The top configuration is a project's outermost configuration, the one that
`flake.nix` or `default.nix` evaluates with `mkTopConfiguration`. The
top configuration publishes a manifest for each library, package set, and
configuration it builds. A manifest is an attribute set that records
the project and file a library, package set, or configuration came
from, the modules and overlays it selected, its registries, and the
outputs it published. The fields of a manifest are its record.
topside reads the manifests with `nix eval --json` and prints what
they already say.

The manifest of the top configuration holds the manifests of the
configurations nested in it under `children`, so topside finds the
manifest of any configuration in the manifest of the top
configuration. The manifest of a structural or flake-parts top
configuration also holds two records that collect facts from the whole
project. The top configuration of another integration, such as the one
that `hjem.mkTopConfiguration` returns, holds neither, and `check list`
and `export list` say that it has no record:

- The export record, `exportRecord`, lists each output name the
  top configuration publishes, with the manifest of the configuration it
  came from. The top configuration publishes each configuration it exports
  as `configurations.<integration>.<name>`, such as
  `configurations.nixos.laptop`, with the positions of the code that
  named it. The record also lists the names in the outputs derived
  from `configurations`, such as `nixosConfigurations.laptop`, each
  with the name in `configurations` it is derived from.
- The check record, `checkRecord`, lists for each system the checks
  that the top configuration gathers from its configurations, with the
  category and description of each check and the positions of the
  code that declared it.

## Installing

topside is a Rust program with no dependencies. It runs `nix` for
every evaluation, with the `nix-command` and `flakes` experimental features
turned on for each call. `dependency upgrade` also runs `npins` for
npins pins. The package appends the `nix` and `npins` of its nixpkgs
to the `PATH`, so the versions on the caller's `PATH` come first.

`nix run` runs topside without installing it:

```console
$ nix run github:nix-caisson/topside -- configuration tree
```

The commands on this site write `topside` for
`nix run github:nix-caisson/topside --`.

The topside flake publishes the program as `packages.<system>.topside`
and `packages.<system>.default`. A flake that lists topside as an
input installs the package like any other, such as in
`environment.systemPackages` of a NixOS configuration or in
`home.packages` of a home-manager configuration.

A caisson project that lists topside in `projects` applies topside's
package overlay `default` by default, so its package sets hold the
program as `pkgs.topside.topside`:

```nix
projects = dependencies: {
  inherit (dependencies) caisson topside;
};
```

Another package set gets it from the overlay that the topside flake
publishes as `overlays.default`, where `topside` is the flake:

```nix
pkgs = import nixpkgs {
  inherit system;
  overlays = [ topside.overlays.default ];
};
```

The program is then `pkgs.topside.topside`.

The topside flake also has a home-manager module, the file
`modules/homeManager/topside` of the repository. The topside flake's
call to `mkLib` registers the module as `modules.homeManager.topside`,
and a project that lists topside in `projects` refers to it as
`modules.homeManager."topside/topside"`. The module installs topside.
Its option `updaters` installs updater programs for
`dependency upgrade` under names, as
[Installed updaters](#installed-updaters) describes. Its option
`shellAlias` adds a shell alias for `topside` to
`home.shellAliases`:

```nix
programs.topside = {
  enable = true;
  shellAlias = "cts";
};
```

With `shellAlias = "cts"`, interactive shells run
`cts configuration tree` as `topside configuration tree`. The default
of `shellAlias` is null, which adds no alias. The alias `ts` would
shadow moreutils' `ts` command. Without home-manager, the line
`alias cts=topside` in the shell's configuration does the same.

## Running topside

A topside command is a noun, then a verb, then the arguments of the
command:

```
topside <top-configuration> [<global options>] <noun> <verb> [<argument>...]
```

The verbs mean the same thing on every noun:

- `list` prints a collection, an entry per item.
- `show` prints one thing in full.
- `tree` prints nested configurations as a tree.
- `build` builds derivations with `nix build`.
- `upgrade` moves pins and writes the pin files.

`list`, `show`, and `tree` change nothing. `build` and `upgrade` act.

`topside --help` lists the commands. `topside <noun>` lists the verbs
of a noun and exits with status 1, and `topside <noun> --help` prints
the same list and exits with status 0. `topside <noun> <verb> --help`
describes a command. A flag may come anywhere on the command line.

| Command | Prints |
| --- | --- |
| [`configuration tree [<path>]`](#configuration-tree) | the nested configurations, drawn as a tree |
| [`manifest show [<path>]`](#manifest-show) | every field of a manifest's record, each cut short |
| [`ancestor list [<path>]`](#ancestor-list) | the chain of manifests above a manifest, outermost first, and the nearest of each integration |
| [`dependency list [<path>]`](#dependency-list) | the dependencies, their pins, and the source tree |
| [`dependency upgrade [<dependency>...]`](#dependency-upgrade) | the plan for moving pinned dependencies, and the changes to the pin files |
| [`export list [<path>]`](#export-list) | the export record |
| [`history show [<path>]`](#history-show) | the events of a manifest's history |
| [`selection show [<path>]`](#selection-show) | the applied module selection and its default |
| [`ecosystem list [<path>]`](#ecosystem-list) | the source of each ecosystem a configuration is built from |
| [`tag list [<path>]`](#tag-list) | the tags of each child configuration, taken from its declaration |
| [`pkgset list [<path>]`](#pkgset-list) | the package configs visible and the one selected |
| [`namespace show [<path>]`](#namespace-show) | the names of `lib.caisson`, and of `lib.caisson-core`, which `lib.caisson` mirrors |
| [`value show <path> <value path>`](#value-show) | a path under a manifest's value, as JSON |
| [`option list <path> [<substring>]`](#option-list) | the options whose path holds the substring |
| [`option show <path> <option path>`](#option-show) | one option in full |
| [`package show <set path> <package>`](#package-show) | how a package of a package set was made |
| [`profile list [<path>]`](#profile-list) | the Nix profiles of a configuration |
| [`check list`](#check-list) | the checks of the top configuration for a system |
| [`check build [<name>...]`](#check-build) | what came of building the selected checks |

### Finding the project

`<top-configuration>` stands for the options that choose the top configuration,
or, with `--file`, the library or package set whose manifest topside
uses:

- `--flake <ref>` evaluates the `caisson.manifest` output of the flake
  that the flake reference names, such as `.` or
  `github:owner/repo`.
- `--file <path>`, or `-f <path>`, evaluates a Nix file and finds the
  manifest that its value carries: the value itself, its
  `caisson.manifest`, its `config.caisson.manifest`, or, for a library
  that caisson composed or a package set with such a library as its
  `lib`, the manifest under the library's `caisson` attribute.
  caisson fills in that manifest in stages as it builds the
  library, as `libManifest`, `pkgsManifest`, and `evalManifest`.
  topside uses the last of these that is filled in. topside refuses a
  value that carries none of these: ``topside: the value holds no
  caisson manifest: it is not a manifest, `caisson.manifest`,
  `config.caisson.manifest`, a library that caisson composed, or a
  package set whose `lib` is one``.
- `--attr <path>`, or `-A <path>`, selects an attribute of the file's
  value first. It goes with `--file`.

With neither `--flake` nor `--file`, topside searches upward from the
current directory. The top configuration is the flake in the nearest
directory that holds a `flake.nix`, the current directory or one
above it. Where no directory up to the root holds one, the top configuration
is the current directory's `default.nix`, which topside evaluates as
`--file` does.
topside refuses `--flake` and `--file` together, refuses `--attr`
with a flake, and refuses `--override-input` with a file.

### Global options

`<global options>` stands for the options every command takes:

- `--json` prints the data the command gathered as JSON instead of text.
  The output is an object, and the section of each command names its
  fields. Where a command's object holds `manifest`, it says where the
  manifest stands, as `configuration tree` gives it. Where it holds
  `projects`, it lists the projects that a file of the output may lie
  in: the root, each pinned dependency, and each input of each project
  that the library lists. Each has its `name` and `prefix`, the store
  path of its tree. The text
  prints a file under a prefix as that project and the file within it.
- `--override-input <input> <ref>` replaces an input of the flake for
  the evaluation. It goes with a flake. topside passes it to each
  `nix` call that evaluates the top configuration or reads its flake
  metadata, as `nixos-rebuild` passes it. It may be repeated. topside
  refuses it with `--file`, and when no `flake.nix` is found and the
  top configuration is the current directory's `default.nix`, since a file
  has no flake lock that an override could change: `topside:
  --override-input replaces an input of a flake, and the top configuration
  is the file <path>; drop --override-input, or name a flake with
  --flake`. It refuses a name that is not an input of the flake before
  it evaluates anything: `topside: --override-input <name> names no
  input of the flake <reference>; its inputs are <inputs>`, with the
  flake's inputs sorted. For a nested name such as `caisson/nixpkgs`,
  the refusal names the segment that is missing: ``topside:
  --override-input <name> names no input of the flake <reference>: the
  input `<input>` has no input `<segment>`; its inputs are <inputs of
  input>``, with the inputs of `<input>` sorted. When the first segment
  is missing, that part says ``the flake <reference> has no input
  `<segment>` `` and the flake's inputs follow.
  `dependency upgrade` refuses it, since that command writes the pin
  files and an override replaces an input for one evaluation alone.
- `--discover-deferred` runs the discovery program of a deferred
  configuration first, as [Deferred
  configurations](#deferred-configurations) describes.

### Attribute paths

A `<path>` is the attribute path of a manifest under the manifest
of the top configuration. The path follows `caisson.manifest` in the
expression, so `topside history show
children.system.x86_64-linux.children.nixos.laptop` evaluates
`.#caisson.manifest.children.system.x86_64-linux.children.nixos.laptop`.
A configuration evaluated per system is nested in its system, so a
NixOS configuration of a flake-parts top configuration is under
`children.system.<system>`. The manifest of a package config is under
`pkgSets.<name>`, and the manifest of its package set for a system is
under `pkgSets.<name>.children.nixpkgs.<system>`.

A name the top configuration publishes is an attribute path too:
`configurations.nixos.laptop` names the configuration published under
that name, through the top configuration's export record.
`nixosConfigurations.laptop`, which is derived from it, names the same
configuration. The names after a published name are the names of the
published configuration's child configurations, a name per level of
nesting. A system does not count as a level.
`configurations.nixos.laptop.alice` is the configuration `alice` that
the configuration published as `configurations.nixos.laptop`
declares. `configuration tree` prints such a name for a configuration
that is not published itself, and the name it continues is the
configuration's name in `configurations`. A path
whose first name is a field of the manifest of the top configuration
is a manifest path. No path, or `.`, is the top configuration.

### Output

The output is Nix syntax. A name that is not an identifier is quoted
the way `lib.strings.escapeNixIdentifier` quotes it. An attribute path
topside prints can be given back to it, except a path with a name that
contains a control character other than newline, carriage return, and
tab. The top configuration prints as the flake reference Nix locked it to,
such as `path:/home/alice/homelab?lastModified=…&narHash=…`, or as the
flags that named the file, such as `--file ./default.nix`. A file
prints as the project that holds it and the file within that project,
such as `nixpkgs: nixos/modules/module-list.nix`. A position in a file
adds its line number after a colon, and its column after another colon
where the position records one. A parenthesis beside a column is an
annotation and not data. topside aligns columns by counting
characters, so a name with characters that a terminal draws two
columns wide, such as `"日本語"`, shifts the rest of its row.

The samples on this page are the output of topside on the
[example projects](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples)
that the guides include. This site's examples check runs each of
these commands on its example, with the pins in
`tests/examples/flake.lock` and caisson's main branch, and compares
the output with the sample. It also runs each command that prints
fields with `--json` on an example, and requires each field of the
output to be named in the command's section of this page, or in
[Global options](#global-options) for `manifest` and `projects`. In the
samples, the example's directory,
its `lastModified` and `narHash`, the hashes of store paths,
revisions, narHashes, and the line numbers of positions in caisson's
`lib-overlays/` are cut to `…`.

### Deferred configurations

A deferred configuration waits for args, values that a deployment
tool supplies after the flake is evaluated. Its parent holds it as an
entry, and its child configurations are left unevaluated when the
flake is evaluated. When a command's attribute path goes through a
deferred configuration, topside finalizes it by calling the entry's
`finalize` with the args topside has. `configuration tree` finalizes
each deferred configuration it draws. The manifest that `finalize`
returns says in `argsNeeded` which args the configuration needs. Like
any manifest, it holds the configuration's child configurations. A
finalized configuration gives its children their part of its args.

topside merges the args it cached earlier with the args that the
configuration's discovery program prints when `--discover-deferred`
is given. The discovered args win. caisson-core fills each arg
topside lacks with an error that names the arg, so an evaluation that
needs the arg stops, and topside says which arg the evaluation waits
for.

`--discover-deferred` runs the discovery program that the manifest's
`discoverArgs` gives for the system topside runs on, in the directory of
the top configuration. The program may read the state of the deployment and
use the network. topside keeps the args that the configuration marks
cacheable in a file only the user can read, under
`$XDG_CACHE_HOME/topside/deferred`. It passes the args to `nix eval`
inline, so none of them goes into the Nix store. topside prints where
the args came from and when the cached ones were found, and does not
print their values. `manifest show` of a finalized configuration
lists the args it needs and where each came from.

### Exit status

topside exits with status 0 when the command did what it was asked.
It exits with status 1 in these cases:

- a usage error, such as an unknown command, flag, or argument count,
  a flag of another command, or a noun given without a verb; the
  message names the flag or argument at fault;
- no manifest for an attribute path, or no value for a path under a
  value;
- an evaluation that waits for an arg of a deferred configuration
  that topside lacks;
- a failure of `nix`, with the error `nix` printed;
- a check that failed under `check build`, or, under
  `check build --no-run`, a check that needs a build;
- a check name, category, stage, or system given to `check build` that
  the check record does not hold;
- under `dependency upgrade`, a dependency the top configuration lacks, a
  named dependency without a pin, a dependency that was refused, or a
  writer's tool that failed.

Every other error prints a message that topside writes.

## Manifests and configurations

### configuration tree

`configuration tree [<path>] [--paths]` draws the configurations
nested in the configuration that the path names, as a tree, the way
coreutils `tree` draws directories. With no path, it draws the
configurations nested in the top configuration.

The first line is the root. For the top configuration, the root is its
name, its integration in parentheses, and the flake reference or
`--file` flags that name it. An integration is the attribute set under
`lib.caisson`, such as `lib.caisson.nixos`, whose `mkConfiguration`
declares and evaluates one tool's configurations. The root names it by
its attribute name, such as `nixos` or `home-manager`. A top configuration that is a flake-parts configuration
shows `flake-parts`, and a top configuration of caisson's `structural`
integration shows `structural`. With a path, the root is the
configuration that the path names.

Each configuration is a line under its parent, joined to it by the
connectors `├──`, `└──`, and `│`. A line holds the configuration's
name, then its integration and the system it is evaluated for, in
parentheses. A configuration evaluated for no system, such as a
structural or flake-parts configuration, shows its integration alone.
A system is not drawn: the configurations evaluated for it carry it
in their parentheses. A path that names a system draws that system as
the root, and the configurations evaluated for it carry it in their
parentheses. The names the configuration is published under,
taken from the export record of the top configuration, follow in a column aligned
across the tree. Its name in `configurations.<integration>.<name>`
comes first, then the names in the outputs derived from it, such as
`nixosConfigurations.<name>`. A configuration that is not published
but is nested under a published configuration shows the name that
[Attribute paths](#attribute-paths) gives it, which continues the
first name of the nearest published configuration above it. A
configuration with neither a published name nor a published ancestor
leaves the column empty.

For the project of [Nested
configurations](../concepts/nested-configurations.md):

```console
$ topside configuration tree
{{#include ../../tests/examples/topside/nested-configuration-tree.txt}}
```

`--paths` adds the attribute path of each manifest, which the other
commands take, as a further aligned column:

```console
$ topside configuration tree --paths
{{#include ../../tests/examples/topside/nested-configuration-tree-paths.txt}}
```

With a path, the tree starts with the configuration it names:

```console
$ topside configuration tree nixosConfigurations.laptop --paths
{{#include ../../tests/examples/topside/nested-configuration-tree-laptop.txt}}
```

A deferred configuration ends its line with where its args came
from, such as `(deferred: args cached 2026-10-27 05:41 UTC)`, and the
lines of its child configurations follow. A configuration whose
evaluation needs an arg topside lacks ends its line with
`(blocked on <arg>)`. A configuration that fails for another reason
ends its line with `(failed: <message>)`, and so does a configuration
that caisson refuses, with the refusal its manifest records as
`refusal`. topside still draws the
branches beside a configuration that stopped. The state comes after
the path when `--paths` is given.

`configuration tree` draws no package configs; `pkgset list` prints
them. With `--json`, it prints an object with these fields:

- `manifest` says where the root manifest stands. It is an object with
  `kind`, `path`, and `type`. `kind` is `lib` for a library that
  `--file` names, `system` for a system that topside is given, `top`
  for another manifest that topside is given, and `path` for any other
  manifest. `path` is its attribute path relative to the manifest
  topside is given, as a list of names, such as `[ "parent" ]` for the
  library above a top configuration. `type` is its integration. `at`
  says where the manifest stands in its project, the position that
  `manifest show` names it by. It is an object with `kind` and `path`.
  Its `kind` is `lib` for a library, `system` for a system above a top
  configuration, `top` for the top configuration, and `path` for any
  other manifest. Its `path` is the manifest's attribute path under
  the top configuration, or under `pkgSets` for a package config.
- `root`: the root node. A node holds `type`, `name`, `system`,
  `path`, and `children`, a list of nodes. A system is a node of type
  `system`. A deferred configuration holds `deferred`, what
  topside needs of it, and `status`, its state as the text
  prints it. A configuration whose evaluation stopped holds `stopped`
  and `status`.
- `pkgSets`: for the top configuration, each package config by name, with
  its `systems` and `sets`, the systems it has a package set for.
- `exportRecord`: the entries of the top configuration's export record,
  each with `path`, the published name as a list, `from`, whose
  `namePath` lists the `type` and `name` of each configuration from
  the top configuration down to the one it came from, and `derivedFrom`.
  For a name in an output derived from `configurations`, `derivedFrom`
  is the path in `configurations` that it is derived from, as a list.
  For a name in `configurations`, it is null.

For the laptop with alice's home-manager configuration in
[colmena, NixOS, and home-manager](../guides/nixos-home-manager-colmena.md):

```console
$ topside --json configuration tree
{{#include ../../tests/examples/topside/nixos-home-manager-configuration-tree-json.txt}}
```

### manifest show

`manifest show [<path>]` prints the manifest's short name, its full
attribute path, and every field of its record on a separate line.
Manifests in a field are named in short, by their integration and
name, the system they are evaluated for, and the configuration they
sit inside. A field that another command prints in full is cut to its
names or a count and marked with that command in parentheses. A
function prints as `«lambda»`. For the NixOS configuration of
[Hardware and disks](../guides/hardware-and-disks.md), the first
lines are:

```console
$ topside manifest show nixosConfigurations.box-1
{{#include ../../tests/examples/topside/hardware-disks-manifest-show.txt}}
```

With `--json`, it prints an object with `manifest` and `fields`.
`manifest` is where the manifest stands, as `configuration tree`
gives it. `fields` holds each field by name with `summary`, the short
account the text prints, and `special`, true for a field that the
text prints with a format made for that field. The `summary` of
`history` holds `total`, `own`, `inherited`, and `nested`: the events
in the list, those of the configuration, those it inherits, and those
that the configurations nested in it add, which end the list.

### ancestor list

`ancestor list [<path>]` prints the chain of manifests above the
manifest that the path names, outermost first, from the library down
to its parent, and the nearest ancestor of each integration, as the record holds
them. For alice's home-manager configuration in the NixOS
configuration `laptop`:

```console
$ topside ancestor list nixosConfigurations.laptop.alice
{{#include ../../tests/examples/topside/nested-ancestor-list.txt}}
```

With `--json`, it prints `manifest`, `ancestors`, and `nearest`.
`ancestors` is the chain as a list, and `nearest` holds the nearest
ancestor by integration. Each manifest is given as
`configuration tree` gives where a manifest stands.

### export list

`export list [<path>]` prints the export record of the manifest that
the path names, or of the top configuration when no path is given. It
prints each published name and the manifest it came from. The names
in `configurations` come first, each with the notes the integrations
wrote and the positions of the code that named it. The names in the
outputs derived from `configurations` follow. Each of them prints a
`derived from <path>` line, with the name in `configurations` that it
is derived from. A position prints as `<project>: <file>:<line>`, with the project that
the manifest records for the file. A position whose project is null
prints its file alone. For a manifest from a version of caisson that
records no project, topside finds the project of a file
in the Nix store from the store paths of the root, the dependencies,
and the inputs of the listed projects. For the colmena project
of [colmena, NixOS, and
home-manager](../guides/nixos-home-manager-colmena.md):

```console
$ topside export list
{{#include ../../tests/examples/topside/colmena-export-list.txt}}
```

With `--json`, it prints `manifest`, `projects`, and `exportRecord`.
`exportRecord` is a list of the export record's entries, or null
for a manifest that holds no export record. Each entry holds its published `path` and `from` with
the `namePath` of the configuration it came from. An entry in
`configurations` also holds `notes` and `code`, the positions of its
code. An entry in a derived output holds `derivedFrom`, the path in
`configurations` that it is derived from, and no `notes` or `code`.

### history show

`history show [<path>] [--ancestors] [--recursive] [--operation
<registry|layer|declaration>]` prints the events of the manifest's
history: the operation, the key in the syntax of what it names, and
the origin. Each block is headed by its manifest in short, as
`manifest show` names manifests. `--ancestors` prints the blocks of
the ancestors first, from the outermost manifest down. `--recursive` adds a
block for each configuration nested in the configuration, at any
depth. `--operation` keeps the events of the given operation. For a
configuration that caisson refuses, the command fails with the refusal
and exits with status 1, since the history of such a configuration
comes from an evaluation of the options under `caisson` alone.

A `declaration` event records a module that the evaluation received.
`(one unit)` marks the module list of an ecosystem, such as the NixOS
module list of nixpkgs, which is recorded as a single event and not as
an event per module. `(class default)` marks a module registered under
the name `default` for its module class, which a configuration gets
when it selects no other modules.

```console
$ topside history show nixosConfigurations.laptop --operation declaration
{{#include ../../tests/examples/topside/nested-history-show.txt}}
```

With `--json`, it prints `self`, `ancestors`, and `events`. `self`
and `ancestors` are where the manifest and each of its ancestors
stand, with their name paths. `events` holds every event of the
history with its `operation`, `key`, `origin`, and the name path of
its manifest. The flags `--ancestors`,
`--recursive`, and `--operation` shape the text alone.

### selection show

`selection show [<path>]` prints which registered modules the
configuration was evaluated with. A configuration selects modules
from the registry with the `moduleImports` argument of its
constructor. A configuration that passes no `moduleImports` gets the
default selection: the modules registered under the name `default`
for its class, followed by the modules that the configurations above
it add for their descendants, as [Modules and default
selections](../guides/modules.md) describes. The command prints the
applied `moduleImports` and whether it is the default selection, the
default selection appended to, or a replacement. It then prints the
default selection, with the configuration and file that added each
entry, each file with its project, and what the configuration adds to
the defaults of its descendants. Each of those rows ends with the
option that adds it: `through caisson.forChildren`, `through
caisson.forNearestChildren`, or `through caisson.forDirectChildren`.
For a configuration that caisson refuses, the command fails with the
refusal and exits with status 1, since the selection record of such a
configuration comes from an evaluation of the options under `caisson`
alone. For the installer nested in the modules example's laptop:

```console
$ topside selection show nixosConfigurations.laptop.laptop-installer
{{#include ../../tests/examples/topside/modules-selection-show-installer.txt}}
```

For a library's manifest, such as the one that `--file` finds
in a library that caisson composed, the first row is
`libOverlayImports`: how the composition selected its library
overlays, as the library manifest records it. It holds `act`
(`default`, `appended`, or `reset`), `core` and `default`, the
entries named `core` and `default`, and `selected`, the keys that the
selection names. A manifest that records no library overlay
selection, such as a configuration's manifest, prints no such
row.

With `--json`, it prints these fields:

- `manifest`: where the manifest stands.
- `moduleImports`: the applied selection with how it came to be, or
  null for a manifest that selects no modules from a class.
- `libOverlayImports`: the library overlay selection that the
  manifest records, or null.
- `defaultModuleImports`: by class, the entries that the
  configurations above add to the default selection, each with its
  `level`, its `file`, the `project` of the file where caisson records
  one, and `nearest` or `direct`.
- `addedForChildren`, `addedForNearestChildren`, and
  `addedForDirectChildren`: by class, the modules that the
  configuration adds to the defaults of its descendants through
  `caisson.forChildren`, `caisson.forNearestChildren`, and
  `caisson.forDirectChildren`. Each module is given by its `file`,
  with the `project` of the file where caisson records one.

### ecosystem list

`ecosystem list [<path>]` lists the source of each ecosystem that the
configuration is built from, such as nixpkgs, NixOS, home-manager,
and the nixpkgs library, with the source's pinned revision and how
the source was chosen, as [Ecosystem
sources](../concepts/ecosystem-sources.md) describes.

```console
$ topside ecosystem list nixosConfigurations.laptop
{{#include ../../tests/examples/topside/nested-ecosystem-list.txt}}
```

For nixpkgs, it also prints the names of the package set's libraries
that come from the nixpkgs source, as many as fit on the line, with
their count. A pin field that does not evaluate prints as `«error»`,
as in `dependency list`.

With `--json`, it prints `manifest`, `ecosystems`, and `pins`.
`ecosystems` holds each ecosystem by name with its source, how the
source was chosen, and, for nixpkgs, `libraries`, the names of those
libraries. `pins` holds the url, revision, and overridden flag of each
pinned dependency by name. A pin field that does not evaluate is
`{ "__topside": "error" }`.

### tag list

`tag list [<path>]` lists the child configurations that the
configuration declares, by integration and name, with the tags of
each, as [Tags](../guides/modules.md#tags) describes. It takes the
tags from `childDeclarations`, the declarations that the
configuration's manifest records, so it evaluates no child. A path
that names a system lists the children evaluated for that system,
with their declarations from the configuration the system stands
under. A child evaluated per system has a line for each system. A
child that its parent declares as a deferred configuration, such as a
NixOps4 composite or a member of one, shows as `(no declaration)`: the
parent records no declaration for it. So does a child whose manifest
records none. For the top configuration of the modules example:

```console
$ topside tag list
{{#include ../../tests/examples/topside/modules-tag-list.txt}}
```

With `--json`, it prints `manifest` and `children`, by integration and then name,
each child with its `tags`, its tags by system under `systems`, or
`declared`, false for a child that the text shows as `(no declaration)`:
a child that its parent declares as a deferred configuration, or a child
whose manifest records no declaration.
A system with no declaration has null tags.

### pkgset list

`pkgset list [<path>]` prints the package configs that the
configuration can select, with their systems and overlays. A package
config declares a nixpkgs package set, with its overlays and nixpkgs
configuration, and gives a set for each system, as [Package
configs](../guides/package-configs.md) describes. The command also
prints the package config whose package set the configuration runs
on, and the configuration that selected that package config.

```console
$ topside pkgset list
{{#include ../../tests/examples/topside/package-configs-pkgset-list.txt}}
```

With `--json`, it prints `manifest`, `pkgSets`, and `pkgSet`.
`pkgSets` holds each visible package config by name, with its
`manifest`, its `systems`, and its `overlays`. `pkgSet` holds `name`
and `level`. `name` is the package config the configuration runs on.
It is null for a configuration evaluated once for every system, and
for a set that the selection builds without a package config. `level`
is the name path of the configuration whose `defaultPkgs` selected
the set, and it is null where nothing selects. `pkgSet` is null for a
manifest that records no selection, such as a package config.

### namespace show

`namespace show [<path>]` prints the names of `lib.caisson` in the
library that the manifest runs on. It also prints the names of
`lib.caisson-core`, which `lib.caisson` mirrors under the same names. The
record holds the names alone, so nothing past them is evaluated.
Module configurations, package sets, and the library record the
names, so the path may name any of them, and `--file` may name a
library that caisson composed. A manifest that records no names, such
as one from an older caisson, is refused with ``topside: the manifest
at `<path>` (<type>) records no namespaces; module configurations,
package sets, and the lib record them``. For the laptop's NixOS
configuration, the first lines are:

```console
$ topside namespace show nixosConfigurations.laptop
{{#include ../../tests/examples/topside/nested-namespace-show.txt}}
```

With `--json`, it prints `manifest` and `namespaces`. Its `caisson` is an object
from each name of `lib.caisson` to the list of names under it, or to
null for a name that holds no attribute set. Its `caisson-core` is the
list of the names of `lib.caisson-core`. A library's record also
holds the namespace of the composition and of each project it lists,
in the shape of `caisson`, as [the library
manifest](lib.md#manifest) describes.

### value show

`value show <path> <value path>` prints a path under the manifest's
`value` as `nix eval --json` prints it. The value of a module system
evaluation result holds `config` and `options`, and the value of a
package set is the set. The path `.` is the top configuration. For a
configuration that caisson refuses, the command fails with the refusal
and exits with status 1.

```console
$ topside value show nixosConfigurations.laptop config.networking.hostName
{{#include ../../tests/examples/topside/nested-value-show.txt}}
```

With `--json`, it prints the same value indented.

### option list

`option list <path> [<substring>] [--describe]` lists the options of
the evaluation result whose path holds the substring, each with its
type, the file and line number that declare it, and the declaration
event whose module, with its imports, holds that file. `--describe`
matches descriptions too. The search forces names, types, and
declarations, and no option value. For a configuration that caisson
refuses, the command fails with the refusal and exits with status 1.

```console
$ topside option list nixosConfigurations.laptop networking.host
{{#include ../../tests/examples/topside/nested-option-list.txt}}
```

With `--json`, it prints `manifest`, `projects`, `options`, `events`,
and `holders`. `options` holds each option with `loc`, its path as a
list, its type, and its declarations. `events` holds the
configuration's declaration events, from which the text picks each
option's event. `holders` holds each module of the import graph that
is keyed `caisson.<…>`, as a declaration event is keyed, with its key
and the files that it and its imports hold. A file that no event's
file or directory holds takes the event of the module that imports it,
of such modules the one with the fewest files. A configuration whose
evaluation records no import graph, such as a terranix configuration,
has no `holders`, and such a file takes no event.

### option show

`option show <path> <option path>` prints one option: its type,
default, example, and description, its merged value, where it is
declared, and where it is defined. The highest priority is printed
with the name that the evaluation result's library gives it. For a
configuration that caisson refuses, the command fails with the refusal
and exits with status 1.

```console
$ topside option show nixosConfigurations.laptop networking.hostName
{{#include ../../tests/examples/topside/nested-option-show.txt}}
```

With `--json`, it prints the same fields as an object:

- `manifest` and `projects`, as [Global options](#global-options)
  describes them;
- `path`, the option path as given, and `loc`, the option's path as a
  list;
- `crossed`, the option paths of the submodule options that the path
  goes through, empty for an option that no submodule declares;
- `type`, `default`, `example`, and `description`;
- `value`, the merged value, or null where it does not evaluate;
- `isDefined`, `definitions`, each with its `file` and `value`, and
  `highestPrio`, each null for an option under a submodule,
  whose definitions the declaration does not hold;
- `declarations`, the positions that declare the option;
- `priorityNames`, the names that the library gives to priorities,
  each with its `name` and `priority`;
- `events`, the configuration's declaration events;
- `holders`, the files of each module of the import graph keyed
  `caisson.<…>`, as `option list` gives them.

### package show

`package show pkgSets.<config>.children.nixpkgs.<system> <package>`
prints how the package that the attribute path `<package>` names in a
package set was made. It prints the steps from the last override down
to the `callPackage`, with the names each step touched and its
position. At the bottom it prints the function's file, the package
set it was called in, and the arguments it took from the call's
scope: the package set, or a scope in it such as `python3Packages`.
The text labels those arguments `from its scope`. A package
config keeps a second, traced copy of each of its sets, `traced` on
the package config's manifest. The traced copy records the
`callPackage` and override steps that made each package, and topside
takes the chain from it. topside compares the package's `drvPath` in
the set and in its traced copy, and refuses to print a chain when
they differ.

```console
$ topside package show pkgSets.default.children.nixpkgs.x86_64-linux hello
{{#include ../../tests/examples/topside/getting-started-package-show.txt}}
```

With `--json`, it prints these fields:

- `manifest` and `projects`, as [Global options](#global-options)
  describes them;
- `name`, the name of the package's derivation;
- `drvPath` and `tracedDrvPath`, the package's `drvPath` in the set
  and in its traced copy;
- `chain`, the steps from the last override down to the
  `callPackage`. Each step holds `step`, its `drvPath`, `from`, the
  `drvPath` it was applied to, `touched`, and `position`. The
  `callPackage` at the bottom also holds `file`, `set`, the package
  set the call was made in, and `resolved`, the names that the
  function took from the call's scope.

### profile list

`profile list [<path>]` prints the Nix profiles of a configuration. A
configuration's integration can record a profile adapter on the
manifest as `activation.profileAdapter`. The profile adapter is a
function of the manifest that returns the program that activates the
configuration and, for each Nix profile the configuration sets, the
profile's path, the store path it holds, and whether the
activation or a switch sets it. caisson's home-manager integration
records a profile adapter for each home-manager configuration.

The command prints the program that activates the configuration, and
for each profile what sets it, its path, and the store path it holds
once the configuration is applied. A profile set by the activation
changes when that program runs. A profile set by a switch is part of
the system of the nearest NixOS, nix-darwin, or system-manager
configuration above the configuration, so a switch to that
configuration changes it. A home-manager configuration that sets
`caisson.useUserPackages` and is nested in a NixOS configuration has
its packages set by a switch to that NixOS configuration, in
`/etc/profiles/per-user/<user>`. A path may name shell variables such
as `$HOME`, which the activation expands for the user.

```console
$ topside profile list nixosConfigurations.laptop.alice
{{#include ../../tests/examples/topside/nixos-home-manager-profile-list.txt}}
```

topside refuses a configuration whose integration records no profile
adapter. For a configuration that caisson refuses, the command fails
with the refusal and exits with status 1. With `--json`, it prints
these fields:

- `manifest`: where the manifest stands.
- `activate`: the program that activates the configuration.
- `profiles`: each profile by name, with its `path`, `setBy`, what
  sets it, and `holds`, the store path it holds.
- `systemConfiguration`: where the nearest NixOS, nix-darwin, or
  system-manager configuration above the configuration stands, whose
  switch sets the profiles that a switch sets, or null where there is
  none.

## Checks

A check is a derivation that the top configuration gathers under
`checks.<system>.<name>` of its outputs, and its entry in the check
record says what it checks. [Checks, upgrades, and
topside](../guides/checks-and-topside.md#checks) describes the checks
caisson declares.

### check list

`check list [--system <system>]` lists the checks that the check
record of the top configuration holds for a system, the system topside runs on
unless `--system` names another. Each line holds the name, the
category, the system features the derivation requires, the stages
that select the check, and its description. The configuration that
declares each check and the positions of the code that declare it
follow. Then come the categories declared for the checks the top
configuration gathers, with the volatile ones marked, and the top configuration's
stages, with the number of checks each selects.
[Checks, upgrades, and topside](../guides/checks-and-topside.md#checks)
shows the output for the project of [Hardware and
disks](../guides/hardware-and-disks.md). With `--json`, it prints
`system`, `systems` (the systems the record holds checks for),
`recorded` (whether the top configuration has a check record), `checks`
(each check's entry of the record), `categories`, `stages`, and
`manifest`, the top configuration it evaluated.

### check build

`check build [<name>...] [--stage <stage>]... [--category
<category>]... [--system <system>] [--rerun-volatile | --no-run]
[--require-features]` builds the selected checks with `nix build`,
from the derivations under `caisson.manifest.outputs.checks.<system>`,
so it depends on nothing the flake publishes under `checks`. A check
is selected when, for each of the names, `--category`, and `--stage`
that is given, it matches a value given: its name, its category, or a
stage whose `select` returns true for its entry of the check record.
With no selector, every check the record holds for the system is
selected. A name, a category, a stage, or a `--system` that the record
does not hold is refused. topside evaluates the record without evaluating
any derivation, selects the checks, and evaluates the derivations of
the selected checks alone. A check whose entry caisson refuses, as
`check list` shows, cannot be built. When the selection holds such a
check, or a stage given whose `select` throws for it, the command
builds nothing, prints the refusal of each such check by name, and
exits with status 1.

Each check is reported as present, when its outputs were in the local
store already, as built, or as failed, with the `nix log` command that
shows why. The command exits with status 1 when a check failed.
`--stage` also says whether the stage is certified: whether every
check the stage selects passed in this run. A check of the stage that
the other selectors leave out keeps the stage uncertified. For the
project of [Hardware and disks](../guides/hardware-and-disks.md), with
the check in the store from an earlier run:

```console
$ topside check build registries
path:…/examples/hardware-disks?lastModified=…&narHash=…   1 of 4 checks for x86_64-linux selected   (name registries)

registries   eval   present   /nix/store/…-registries

every selected check passed
```

The flags change what topside runs:

| Flags | What topside runs |
| --- | --- |
| none | `nix build --no-link --keep-going` on the checks whose outputs the local store lacks |
| `--no-run` | `nix build --no-link --max-jobs 0 --builders '' --keep-going`: Nix substitutes from the caches and builds nothing, locally or on a remote builder |
| `--rerun-volatile` | for each selected volatile check, `nix build --no-link --keep-going` on its inputs, then `nix build --no-link --option substitute false` on the check, with `--rebuild` when its output is valid in the local store; the other checks as with no flag |
| `--require-features` | nothing more: a check whose features the local Nix lacks fails instead of being skipped |

topside checks the validity of the outputs in the local store before
and after the builds with `nix-store --check-validity
--print-invalid`, and the system features of the local Nix with
`nix config show system-features`.

A check of a volatile category depends on something outside the
build, such as a network or a service. It is a fixed-output derivation
whose output is a pass marker. Its name carries the hash of the store
path of the program it runs, so Nix keeps a pass until the program
changes and caches no failure. Without `--rerun-volatile`, a pass
from an earlier run counts. With it, the check runs again and must
pass in this run. A pass writes the marker or leaves the marker that
was there. A failure writes nothing, so the earlier pass's marker
stays in the store, and the run counts the check as failed.

`--no-run` answers whether the selection already passes. Each check
is reported as present, fetched from a cache, or needing a build, and
the selection is certifiable when no check needs a build. The command
exits with status 1 when a check needs a build. A volatile check whose
marker neither the local store nor a cache holds needs a build.
`--no-run` refuses `--rerun-volatile`.

A check whose derivation requires a system feature the local Nix
lacks, as a NixOS test requires `kvm`, is skipped with a warning and
does not fail the run. `--require-features` counts it as failed.
`--no-run` fetches it like any other check, since fetching needs no
feature.

With `--json`, it prints `system`, `mode` (`build`,
`rerun-volatile`, or `no-run`), `ok`, `checks`, and `stages`. `ok`
says whether the run passed. `checks` holds each selected check with
its `outcome`. `stages` holds each stage given, with whether it is
`certified` and the checks that keep it from being certified.

## Dependencies

### dependency list

`dependency list [<path>]` prints the pin system and its files, the
root, and each pinned dependency with its default updater, url,
revision, and narHash. The root is the project's source tree, as one
of caisson's root readers gives it, such as `roots.flake inputs ./.` in
a flake. topside prints the root as the location its `path` records,
or as its store path when the root records no location. For a library
built without a `root`, such as one composed inside a test, the root
row prints `(no root)`. The project's call to `mkLib` declares the dependencies and the root, and its
argument `upgrades.<name>` can name a default updater for a
dependency. Such a default is followed by its arguments and the
project, file, and line number that declared it.

A dependency without a pin, such as a path or a string that names a
store path, prints as `(no pin)`, and the first line leaves it out of
the pin systems and their files. No pin system moves it. A pin that
records no revision prints `no revision`, and a pin that records no
narHash prints `no narHash`.

A pin overridden for this evaluation carries a note that says what
replaced it. For a flake input, such as one that `--override-input`
replaced, the note says `overridden for this evaluation: the source
differs from the lock`. For an npins pin, it says `overridden for
this evaluation: NPINS_OVERRIDE_<name> replaced the pin`. In the
variable's name, each byte of the pin's name that is not an ASCII
letter or digit is written as `_`, as npins reads the variable.

```console
$ topside dependency list
{{#include ../../tests/examples/topside/nested-dependency-list.txt}}
```

A url or `follows` of a pin that does not evaluate, such as the url
of a pin whose reader was called with the wrong arguments, prints as
`«error»`, and an `overridden` that does not evaluate adds the note
`overridden «error»`. Under the table, topside then prints each
distinct error once, as ``topside: the pin of `<name>` does not
evaluate: <message>``. Where several dependencies share the message,
the line names each of them, as ``topside: the pins of `<name>`,
`<name>`, and `<name>` do not evaluate: <message>``.

With `--json`, it prints `manifest`, the `name` of the project, the
`root`, and `dependencies`, each dependency by name with `pin` and
`upgrade`, and `errors`, a list of the distinct errors, empty when
every pin evaluates. Each error holds `dependencies`, the names of the
dependencies that share it, `fields`, the pin fields that fail with
it, and `message`. The `root` is `null` for a library built without
one. Otherwise it holds the fields the root reader records. Its `path` is the
location of the tree, as a string or `null`, and its `storePath` is
the store path of the tree. The `pin` holds the pin system and its
files, the url, the revision, the narHash, and what the dependency
follows. The `upgrade` holds the default updater, its arguments, and
the position that declared it.

### dependency upgrade

`dependency upgrade [<dependency>...] [--updater <name> [--arg <key>
<value>]...] [--dry-run]` moves the named pinned dependencies of the
top configuration, or every pinned dependency when none is named. It leaves
out a dependency without a pin, and refuses a run that names one with
`topside: the dependency <name> has no pin, so no pin system moves
it`. It takes each dependency's pin system and pin files from the
record, as `dependency list` prints them, and prints the pin system
with the file that holds the refs and the file that holds the
revisions. Then it prints the plan, a row per dependency: the
updater, where the pin stands, where it goes, and the route of the
writer that moves it. Then the writers change the pin files and print
each change and the command that made it. `--dry-run` stops after the
plan and writes nothing.

An updater decides where a dependency goes next. `--updater` names the
updater of every dependency the command moves. `--arg` passes that
updater an argument, may be repeated, and is refused without
`--updater`. The updater `native` moves a dependency the way its pin
system's tool does, along whatever the pin tracks: the flake writer
runs `nix flake update <name>`, and the npins writer runs
`npins update <name>`. Without `--updater`, a dependency moves by the
default that `upgrades.<name>` of `mkLib` names for it, an updater
name and its arguments. The record holds that default as
`dependencies.<name>.upgrade`, with the position that declared it. A
dependency that `upgrades` leaves out moves natively. A row whose
updater or arguments the command line chose over a different default
ends with `(command line; the default in mkLib is <updater>)`. The
default's arguments, when it has any, follow `<updater>` inside the
parentheses, separated by commas and written as the row writes
arguments. The plan finds where a native move goes by running the
same tool on a copy of the lock: `nix flake update --output-lock-file`
into a temporary file, and npins in lockfile mode on a copy of
`sources.json`. The plan shows a native move of a flake input as
`(unchanged)` when its revision and its narHash stay the same. A pin
with no revision, such as a `path` flake input, shows its narHash, as
`narHash sha256-yRFA…`. A dependency named twice is moved once.

For a copy of the project of [Hardware and
disks](../guides/hardware-and-disks.md), locked with `nix flake lock`,
whose `upgrades.disko` names the `release` updater:

```console
$ topside dependency upgrade --dry-run
path:…/hardware-disks?lastModified=…&narHash=…   pins from flake   (refs in flake.nix, revisions in flake.lock)

source        updater   from                        to                          by
caisson       native    rev 7282…                   rev 7282…                   (unchanged)
disko         release   rev 2e99…                   v1.13.0  rev de57…          release  (shipped with topside 0.1.0)
flake-parts   native    rev 63bf…                   rev 63bf…                   (unchanged)
nixpkgs       native    nixos-unstable  rev 0818…   nixos-unstable  rev 0818…   (unchanged)
nixpkgs-lib   native    follows nixpkgs             (not run)                   no lock entry; it moves with the input it follows
```

The examples check does not run this command or `check build`, since
their output depends on the revisions upstream and on the local
store.

`dependency upgrade` refuses `--override-input`, and refuses a flake
on this machine that has no flake.lock. It writes a flake's
pin files only when the flake is a directory on this machine outside
the Nix store. A pin that a reader given a directory made,
`pins.flake-compat` or `pins.npins`, records that directory, and
topside writes its files there. Otherwise it writes the pin files of a top
configuration evaluated with `--file` under the location its root
records. When the root
records no location, or a location in the Nix store, topside writes
them under the file's directory.

A top configuration evaluated with `--file` can pin flake inputs, such as a
`default.nix` that reads a flake.lock with `pins.flake-compat`. The
flake writer moves those inputs in the directory that holds the lock,
as a `path:` flake: it runs `nix flake update <name> --flake
path:<directory>`, and `nix flake lock path:<directory>` for a move of
the ref. A pin that `pins.flake` made records no directory, since
`pins.flake` gets the inputs of a flake and not its directory. topside
refuses to move it when the directory it takes for the root holds no
flake.lock; move it through its flake with `--flake`.

With `--json`, it prints `top`, `dependencies`, and `written`. `top`
is the top configuration as the text names it, `dependencies` holds the
rows of the plan, and `written` holds the lines of the writers. A row
holds `name`, `updater`, `from` and `to` with their
`ref`, `rev`, and `narHash`, `by`, `notes`, and whether it was
`refused`.

#### The updaters topside ships

`tag` picks the greatest tag of the dependency's git remote whose name
matches the argument `pattern`. The pattern is a regular expression as
`builtins.match` interprets it, matched against the whole name, and
greatest is `builtins.compareVersions` order, so what a pattern
selects is what Nix calls the newest. It runs `git ls-remote --tags`
on the remote that the dependency's url names, and answers with the
commit a tag names. For an annotated tag, that is the commit inside
the tag.

`release` picks the newest release of a `github:`, `gitlab:`, or
`sourcehut:` repository that is not a preview. It fetches the releases
from the API of GitHub and GitLab, newest first. SourceHut has no releases API,
so it reads the tags of a SourceHut repository with
`git ls-remote --tags`, greatest version first. A release is a preview
when the forge flags it as a prerelease, a draft, or an upcoming
release, or when its tag, in lower case, matches the preview pattern.
The default preview pattern matches `rc`, `alpha`, `beta`, `pre`,
`dev`, or `nightly` where no other letter is next to it, and the
argument `previewPattern` replaces it. The arguments `prefix` and
`upperBound` mean what npins' `--release-prefix` and `--upper-bound`
mean: a tag must start with the prefix, and the version after the
prefix and a leading `v` must be lower than the bound. The token for
the forge's API comes from `$TOPSIDE_PASSWORD`.

Every argument of a shipped updater is data interpreted in a fixed
way; none names a program, a file to run, or a host. The host comes
from the dependency's url. The package installs the updaters as
programs under `libexec/topside`, with git, curl, and nix appended to
their `PATH`.

#### The updater contract

An updater is a program. It reads a JSON request on its standard
input:

```json
{
  "name": "colmena",
  "identity": {
    "url": "github:zhaofengli/colmena/v0.4.0",
    "ref": "v0.4.0",
    "rev": "0c9a…",
    "hash": "sha256-…"
  },
  "args": { "pattern": "^v[0-9]+\\.[0-9]+\\.[0-9]+$" }
}
```

It writes a JSON answer on its standard output with the ref it chose
and the full revision that ref resolves to, such as
`{ "ref": "v0.5.1", "rev": "6b21…" }`. Otherwise it exits nonzero
with its reason on its standard error, which the plan prints. It does
not write the repository, compute hashes, or build anything. It runs
in a cleared environment that holds `PATH`, `TOPSIDE_HOST` (the host
the dependency is fetched from), the credential for that host, and
the caller's network variables. The network variables are the proxies
(`https_proxy` and its kin) and the certificate bundles
(`SSL_CERT_FILE`, `NIX_SSL_CERT_FILE`, `CURL_CA_BUNDLE`, and
`GIT_SSL_CAINFO`).

#### Installed updaters

An updater name resolves against the updaters file first, then
against `tag` and `release`; `native` runs no program. The updaters
file is `$XDG_CONFIG_HOME/topside/updaters`, by default
`~/.config/topside/updaters`. It is a JSON object from each updater
name to the absolute path of the program that runs under that name:

```json
{ "hydra": "/nix/store/…-hydra-updater/bin/hydra-updater" }
```

A name in the file replaces a shipped updater of the same name, and
the file cannot map `native`. A dependency whose updater no name
resolves to is refused with the entry that would install it:

```console
source    updater   from                        to          by
nixpkgs   hydra     nixos-unstable  rev 8a1c…   (not run)   no updater named hydra is installed here
  programs.topside.updaters.hydra = <package>;   in the home-manager configuration, or the same name in ~/.config/topside/updaters
```

The home-manager module writes the updaters file from
`programs.topside.updaters`, an attribute set of packages. Each
package's main program, `lib.getExe`, is the program the file maps the
name to:

```nix
programs.topside = {
  enable = true;
  updaters.hydra = pkgs.callPackage ./hydra-updater { };
};
```

A user without home-manager writes the file by hand.

#### Credentials

topside gives an updater the credential Nix would use to fetch its
dependency, for the host of that dependency alone, and keeps no
credentials. It reads the credential when the updater runs:

| Dependency url | Credential |
| --- | --- |
| `github:`, `gitlab:`, `sourcehut:` | the entry for the host in the `access-tokens` setting, as `nix config show access-tokens` reports it |
| an https url that is not a git repository | the entry for the host in the file the `netrc-file` setting names |
| `git+https`, an https git remote | what `git credential fill` returns for the host |
| `git+ssh`, an ssh git remote | the ssh agent |

Beside `PATH`, the network variables, and `TOPSIDE_HOST`, an
updater's environment holds these variables:

- `TOPSIDE_USERNAME` and `TOPSIDE_PASSWORD`, the credential: for a
  forge token, the username `x-access-token` (`oauth2` for GitLab) and
  the token;
- `GIT_CONFIG_COUNT` with a git configuration that resets every
  credential helper and sets one for `https://<host>` alone, which
  prints `TOPSIDE_USERNAME` and `TOPSIDE_PASSWORD`, so a plain
  `git ls-remote` authenticates to that host and no other;
- `GIT_CONFIG_NOSYSTEM=1` and `GIT_TERMINAL_PROMPT=0`;
- `SSH_AUTH_SOCK` for an ssh remote, which serves whatever keys the
  agent holds.

An updater uses the network the way the caller does. It receives the
proxy variables of the caller's environment (`http_proxy`,
`https_proxy`, `all_proxy`, `no_proxy`, and their upper-case forms)
and the certificate bundles, and the proxy settings git applies for
the caller (`http.proxy`, `http.proxyAuthMethod`, and either of them
for a url, `http.<url>.proxy`) as further `GIT_CONFIG_COUNT` entries.
topside reads those with `git config --get-regexp` and passes no other
git setting, so a credential helper or any other setting in the
caller's git configuration stays out. A proxy url may hold a username
and password. Those are a credential for the proxy, which every
updater needs for any host. Passing them gives an updater no access
to a host it was not named for.

No token or password for another host is in the environment. The
writer's relock runs the pin system's tool in the caller's
environment, where `nix flake lock` reads the same settings.

#### The writers

A move of the revision alone keeps the ref. The flake writer moves a
ref by setting the url of the input in `flake.nix` and running
`nix flake lock`. It renders the url of the input as
`nix flake metadata` records it and as the url with the new ref, each
with `builtins.flakeRefToString`. It replaces the url where
`flake.nix` writes it as that string literal exactly once, and
otherwise refuses, naming the input and the string. An answer that
keeps the ref and names another revision is written into the lock
alone, with `nix flake lock --override-input`. The npins writer adds
the pin again at the chosen tag with `--frozen`, so `npins update`
leaves it alone. Under npins, `release` is npins' release tracking: a
pin that tracks releases with the prefix and bound asked for is
updated with `npins update`, and any other pin is added again as
release-tracked. A writer that finds the lock resolved the ref to a
different revision from the one the updater chose puts the pin files
back as they were and fails: the ref moved between the plan and the
write. npins
records the tag object of an annotated tag as the revision, and the
npins writer counts the tag object of the chosen tag as the commit
the updater chose when `git ls-remote` shows that tag naming it.

A dependency whose updater is not installed, fails, or answers a move
its writer cannot make is refused, and then nothing is written and
the command exits with status 1. A dependency whose record holds no
`upgrade` has no default, and without `--updater` it is refused too. A
flake input that follows another input has no lock entry, so it is
listed and moves with the input it follows.
