# Compared with flake tools

The descriptions of plain flake-parts, flakelight, snowfall-lib, the
dendritic pattern, and Den below follow the documentation for each
project.
All of them produce working configurations. They differ in which
conventions a tool enforces and which conventions the author has to
keep by discipline.

caisson organizes a flake through its flake-parts integration, and it
also runs without flakes. It evaluates NixOS, nix-darwin, Home
Manager, and other configurations, and it nests them in the top
configuration, which publishes the outputs. Den also runs
without flakes, and it builds NixOS, nix-darwin, system-manager, and
Home Manager configurations.

## Plain flake-parts

flake-parts is a minimal module system that follows the flake schema:
it splits configuration into modules, handles `perSystem`, and
deliberately avoids broader opinions, positioning itself as "a single
module that other repositories can build upon" with an ecosystem of
independent compatible modules.

caisson's flake-parts integration calls flake-parts with the library
that `mkLib` builds, and plain flake-parts modules work with it.
caisson adds conventions that its functions enforce:

- Each file registered with a constructor such as `mkModule` takes a
  first argument set from caisson, and takes from it the dependencies
  its project pins, instead of taking `inputs` from the flake that
  evaluates it.
- Library overlays add functions under the project name by convention
  and declare the overlays they depend on, and caisson-core combines
  them.
- Modules are registered and exported by module class, such as `nixos`
  or `homeManager`.
- Integrations can select the source for each tool, such as nixpkgs,
  from the dependencies with an `ecosystemSrc` argument.
- CI measures the evaluation cost that caisson adds and fails above a
  committed limit.

Use plain flake-parts when you want the module system with your
conventions. Use caisson when you want these conventions enforced by
code, particularly across repositories that use libraries and modules
from other repositories, or across configurations for different
tools.

## flakelight

flakelight is a module-driven framework emphasizing automation:
sensible defaults, automatic import of nix files from a directory,
and auto-generated outputs (packages, overlays, formatters), with the
stance that what can be done automatically, should be.

caisson leans the other way. Namespaces are explicit, and
dependencies between overlays are declared. By default, caisson fills
each registry from one directory, and a project can name each
registration by path instead. caisson generates no packages or
configurations from the files. A package is published because a
module defines it, and a configuration is evaluated because another
configuration declares it. The modules registered from the layout are
published in the `modules` output by default, and
`caisson.modules.<class>.exported` and `caisson.flakeOutputs.modules`
choose which are published. If you value minimal ceremony in a single
project, flakelight
gets a working configuration with fewer lines. caisson is for when
you want to trace any library attribute to the registration that
added it, especially across repositories that depend on each other.

## snowfall-lib

snowfall-lib generates systems, packages, modules, and shells from
directory-structure conventions: predictable filesystem hierarchies
in exchange for less boilerplate, targeting multi-system NixOS
and nix-darwin setups. Its repository currently describes it as
seeking new maintainers.

The contrast with flakelight holds here more strongly, since snowfall
generates the most from the layout and caisson generates no packages
or configurations from it. caisson's integrations also differ from a
generator. Each
integration is a thin adapter that calls the evaluator for a tool. The
integration takes the source as an argument and pins nothing.

## The dendritic pattern

The dendritic pattern is an organizational discipline over
flake-parts rather than a framework. Each Nix file except the entry
points is a module in the top-level flake-parts configuration. Each
file implements a feature across the configurations it touches. NixOS,
home-manager, and nix-darwin modules are stored as `deferredModule`
values in options on the top-level configuration and merged by name.
Files are commonly imported automatically with import-tree, and values
that more than one file uses are taken from the shared top-level `config`
instead of being passed through `specialArgs`.

caisson agrees with more of this than with the generators above.
Dendritic builds on flake-parts. caisson's flake-parts integration
calls flake-parts, and its structural integration evaluates a
configuration without it. Both avoid passing values
through `specialArgs`: in dendritic a module takes them from the shared
top-level `config`, and in caisson a file gets them in the arguments
caisson passes to it and in the library. They group modules by the
module system they belong to: dendritic by option path, and caisson by
module class.

The differences are scope and mechanism. Dendritic organizes
configurations by feature, and with import-tree it derives the
imports from the file tree. caisson registers modules and overlays in
registries, and a configuration imports the ones it selects by name.
Dendritic keeps everything in a single module evaluation. caisson
builds the library before any module is evaluated. It can export
modules and overlays, so that a repository can publish them and
import modules and overlays from other repositories. Use dendritic
to structure the configurations in a flake by aspect with almost no
machinery. Use caisson when the unit of reuse is a repository and
the conventions need to hold across repositories.

## Den

[Den](https://github.com/denful/den) is a framework that organizes a
Nix configuration by feature. Its unit is the aspect. An aspect
defines a module in place for each class it configures, such as
`nixos`, `darwin`, `homeManager`, `hjem`, or `maid`. An aspect also
lists the aspects it includes. An include can be a function of the
context that Den resolves it in, such as `{ host, user }`. Such an
include contributes nothing where that context is absent. When a
shared include is included through more than one path in the same
scope, Den removes the duplicate contributions.

Hosts are declared as data under `den.hosts.<system>.<name>`. A
host's users are declared under the host's `users`. Standalone
home-manager configurations are declared under `den.homes`. Each of
them is built on its own and not inside a host. By default, a host
takes the aspect with its name, so a host named `igloo` takes
`den.aspects.igloo`. Entity schemas give hosts, users, and the
entries of `den.homes` typed options. Policies decide which entities
Den resolves, what context Den passes on, and where content goes.
Den attributes share data between aspects. Den builds hosts into
`nixosConfigurations`, `darwinConfigurations`, or `systemConfigs`,
and the entries of `den.homes` into `homeConfigurations`. A user of a
host lists in `classes` the classes Den configures for that user, and
the default is `[ "user" ]`. When a user lists `homeManager`, Den
imports Home Manager into the host and puts the `homeManager` module
of the user's aspect into the host's `home-manager.users.<user>`. Den
takes nixpkgs, home-manager, and the other tools it builds with from
the `inputs` the user passes. These are a flake's inputs, or sources
pinned with a tool such as npins when Den runs without flakes. Den's
flake has no inputs. Den takes nix-effects and gen from the user's
inputs when the inputs include them. Otherwise it fetches the
revisions that its repository locks with `builtins.fetchTarball`
during evaluation. Den runs with or without
flakes and with or without flake-parts.

caisson's registry groups each class's modules by name. A feature
such as gaming is a module of the same name in each class it
configures, such as `modules/nixos/gaming` and
`modules/homeManager/gaming`. A module passes its counterpart in
another class to the configurations nested in its configuration
through `caisson.forDirectChildren`, `caisson.forNearestChildren`, or
`caisson.forChildren`. `modules/nixos/gaming/default.nix` adds the
home-manager module to the default selection in each home-manager
configuration that its NixOS configuration declares:

```nix
{ closure-lib, ... }:
{ ... }:
{
  programs.gamemode.enable = true;
  caisson.forDirectChildren.extraDefaultModuleImports.homeManager = _lib: [
    closure-lib.caisson.modules.homeManager.gaming
  ];
}
```

The function receives the library of each home-manager configuration
that gets the module. The module names its counterpart through
`closure-lib`, the library of the project that registers the module,
so the reference resolves in a project that lists the registering
project too. A home-manager configuration that passes `moduleImports`
selects its modules itself and does not get the module.
`caisson.forDirectChildren` gives the module only to the direct
children of the NixOS configuration: the configurations it declares,
and those declared in a structural group it declares.
`caisson.forNearestChildren` also passes through configurations of
other classes in between, such as a structural group or a NixOS
configuration nested in it. It gives the module to the nearest
home-manager configurations on each path down.
[Nested configurations](concepts/nested-configurations.md#modules-for-nested-configurations)
compares the options.

caisson has no includes that take a context such as a host or a
user. caisson has nothing that corresponds to Den's entity schemas.
Den attributes share data between aspects. In caisson, one
configuration's modules share data through options. A module gets
the settings of a configuration above it with `nearestOf`. A parent
gets a child's settings from the child's manifest in the parent's
full evaluation. These two routes cover part of what Den attributes
are used for. `caisson.forChildren`, `caisson.forNearestChildren`, and
`caisson.forDirectChildren` do part of what Den's policies do.

Den derives configurations from the declared hosts, the entries of
`den.homes`, and the entities of custom kinds, which a policy such as
`policy.instantiate` collects into an output. A custom class can
produce an output too, as the `vim` class of Den's nvf-standalone
template produces a Neovim package. Den nests other configurations
through policies, as its MicroVM template does for guest machines
inside a host. A caisson configuration is declared in its parent's
module, as
`caisson.children.<integration>.<name>`. The integrations for NixOS,
home-manager, colmena, and others nest in one another the same way.
The top configuration publishes each exported configuration under
`configurations.<integration>.<name>`. When a configuration's
integration names an upstream output, such as `nixosConfigurations`,
the top configuration also publishes the configuration under that output.

Den publishes a collection of aspects as the `denful.<name>` flake
output. Another flake imports the collection and extends it. caisson
exports modules, overlays, and configurations. A project that lists
another project in `projects` selects that project's modules by name,
such as `modules.nixos."acme/gaming"`. Den's template for use
without flakes pins its inputs with npins and evaluates its modules
with `lib.evalModules`. caisson's example without flakes reads its
npins pins with `pins.npins` and gets its repository's revision
with `roots.git`. The example is evaluated with `--file`.

## caisson-specific features

These features are distinctive to caisson, apart from the trade-offs
in conventions above:

- **Library composition with identity**
  ([deep dive](deep-dives/how-lib-is-composed.md)): each library
  overlay has a key. An overlay that two projects import is applied
  once, and a project can replace an overlay wholesale by its key. A
  polyfill, an overlay that adds a function missing from an older
  version of a library, imports the overlay it patches, so it always
  applies after that overlay. caisson-core implements this, and it is a
  flake without dependencies that works without caisson.
- **Checked and recorded ecosystem sources**
  ([concept](concepts/ecosystem-sources.md)): the project passes in the
  source of each tool that an integration evaluates. caisson resolves
  each source in a fixed order: the configuration's selection, then
  mkLib's `defaultEcosystemSrc`, then the dependency pinned under the
  ecosystem's name. It refuses the resolved source, whichever of the
  three supplied it, when the source lacks a file listed in the
  integration's `holds` or an attribute listed in its `publishes`. The
  refusal comes before the evaluator loads anything from the source. The
  configuration's manifest records where each source came from and,
  when the source is a pinned dependency, which one.
- **Configurations for different tools nest**: the integrations for
  NixOS, nix-darwin, Home Manager, hjem, colmena, disko, terranix,
  system-manager, microvm.nix, NixOps4, and others take the same
  arguments, select from the same module registry, use the same
  package configs, and record the same manifest. A NixOS configuration
  can declare home-manager configurations nested in it, a colmena
  configuration can declare NixOS configurations as its nodes, and the
  top configuration publishes them.
- **Uniform integration interface**: a configuration nested in the
  top configuration behaves the same way whether an integration that caisson
  provides evaluates it or an integration written by following
  [Writing an integration](guides/writing-an-integration.md) does.
  - A configuration given no module takes the one registered in
    `configs/<integration>/<name>`.
  - In the conventional layout, a module is registered in
    `modules/<class>/<name>`.
  - A configuration imports the modules named `core` in its class, and
    the modules named `default` unless it passes `moduleImports`.
  - `caisson.forChildren`, `caisson.forNearestChildren`, and
    `caisson.forDirectChildren` add modules to what nested
    configurations of any class select by default.
  - A configuration declares checks in `caisson.checks`, which a
    flake-parts or structural configuration sets under `perSystem`.
  - A configuration declares the `evaluation` check for a system where
    no other check is enabled.
  - The top configuration gathers the checks under `checks.<system>`.
  - A misspelled option or a failed assertion in a nested configuration
    fails only the outputs built from that configuration. The
    integration in the guide gets this behavior by returning its
    evaluation through `deferOptionCheck`.
  - `caisson.exported.<integration>` selects the configurations that a
    configuration exports.
  - Where their integration has an output, the top configuration publishes
    the exported configurations under names made from their paths. It
    refuses two configurations whose paths give the same name.

  An integration written by following the guide follows the same
  rules. The [Overview](overview.md) lists what a user gets from these
  rules, such as moving NixOS configurations from colmena to NixOps4
  without moving their files or their modules.
- **Evaluation-weight gates** ([guide](eval-weight.md)): CI measures
  the evaluation cost that caisson adds and fails when it exceeds the
  committed limits.

## The relationship to flakes

Flakes do acquisition: fetching, pinning, and checking dependency
integrity. They also do composition: deciding which copy of each
dependency an evaluation uses, through `follows`. caisson separates
acquisition from composition. Flakes keep acquisition, and
composition happens during evaluation. An overlay that two projects
import is applied once, because each overlay entry has a key, a
string such as `"example.base"`, and an import of the overlay is
recognized by that key. A project overrides an overlay by replacing
the entry with that key. A local patch is an overlay entry with
`key = null`. It cannot be imported, and it is applied after the
overlays that have a key. Sources for tools such as nixpkgs and
home-manager are selected from the dependencies with `ecosystemSrc`
arguments, instead of
being pinned again and wired through `follows`.

caisson publishes what it adds through `lib`, the flake output that
the flake schema leaves freeform. The built libraries, the module
registry, and the manifest all live there. The manifest records the
configurations and how they were built. The other flake outputs,
such as `modules.<class>`, `overlays`, and the per-system outputs,
are derived from `lib` and keep the addresses that the standard
schema gives them. A flake built this way uses a small, regular
subset of the flake schema, and evaluating it needs no changes to
Nix.
