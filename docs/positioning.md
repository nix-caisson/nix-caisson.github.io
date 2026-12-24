# Compared with flake tools

The descriptions of plain flake-parts, flakelight, snowfall-lib, and
the dendritic pattern below follow the documentation of each project. All of them produce working configurations. They
differ in which conventions a tool enforces and which conventions the
author has to keep by discipline.

These tools organize a flake. caisson organizes a flake too, through
its flake-parts integration. It also evaluates NixOS, nix-darwin,
Home Manager, and other configurations, and it nests them in the
configuration of the flake.

## Plain flake-parts

flake-parts is a minimal module system that follows the flake schema:
it splits configuration into modules, handles `perSystem`, and
deliberately avoids broader opinions, positioning itself as "a single
module that other repositories can build upon" with an ecosystem of
independent compatible modules.

The flake-parts integration of caisson calls flake-parts with the
library that `mkLib` builds, and plain flake-parts modules work with
it. caisson adds conventions that its functions enforce:

- Each registered file takes a first argument set from caisson, and
  reads the pinned dependencies of its project from it, instead of
  reading `inputs` from the flake that evaluates it.
- Library overlays add functions under the name of their project and
  declare the overlays they depend on, and caisson-core combines them.
- Modules are registered and exported by module class, such as `nixos`
  or `homeManager`.
- Integrations take the source of each tool, such as nixpkgs, as an
  `ecosystemSrc` argument.
- CI measures the evaluation cost that caisson adds and fails above a
  committed limit.

Use plain flake-parts when you want the module system with your
conventions. Use caisson when you want these conventions enforced by
code, particularly across repositories that use the libraries and
modules of other repositories, or across configurations for different
tools.

## flakelight

flakelight is a module-driven framework emphasizing automation:
sensible defaults, automatic import of nix files from a directory,
and auto-generated outputs (packages, overlays, formatters), with the
stance that what can be done automatically, should be.

caisson leans the other way. Registration is explicit, namespaces are
explicit, dependencies between overlays are declared, and caisson
infers nothing from the file layout. If you value minimal ceremony in
a single project, flakelight gets a working configuration with fewer
lines. caisson is for when you want to trace any attribute of a
library to the registration that added it, especially across
repositories that depend on each other.

## snowfall-lib

snowfall-lib generates systems, packages, modules, and shells from
directory-structure conventions: predictable filesystem hierarchies
in exchange for less boilerplate, targeting multi-system NixOS
and nix-darwin setups. Its repository currently describes it as
seeking new maintainers.

The contrast with flakelight holds here more strongly, since snowfall
infers the most from the layout and caisson infers nothing from it.
caisson's integrations also differ from a generator. Each integration
is a thin adapter that calls the evaluator of a tool. The integration
takes the source of the tool as an argument and pins nothing.

## The dendritic pattern

The dendritic pattern is an organizational discipline over
flake-parts rather than a framework. Each Nix file except the entry
points is a module of the top-level flake-parts configuration. Each
file implements a feature across the configurations it touches. NixOS,
home-manager, and nix-darwin modules are stored as `deferredModule`
values in options of the top-level configuration and merged by name.
Files are commonly imported automatically with import-tree, and values
that more than one file uses are read from the shared top-level `config`
instead of being passed through `specialArgs`.

caisson agrees with more of this than with the generators above. Dendritic
and caisson build on flake-parts. They avoid passing values through
`specialArgs`: dendritic reads them from the shared top-level
`config`, and caisson reads them from the arguments it passes to each
file and from the library. They group modules by the
module system they belong to: dendritic by option path, and caisson by
module class.

The differences are scope and mechanism. Dendritic organizes the
configurations of a repository by feature, and with import-tree it
derives the imports from the file tree. caisson registers modules and
overlays explicitly and infers nothing from the layout. Dendritic
keeps everything in a single module evaluation. caisson builds the
library before any module is evaluated, and it can export modules and
overlays, so that a repository can publish them and import the modules
and overlays of other repositories. Use dendritic to structure the
configurations of a flake by aspect with almost no machinery. Use
caisson when the unit of reuse is a repository and the conventions
need to hold across repositories.

## What is caisson-specific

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
- **Explicit ecosystem sources**: the integrations pin no version of
  the tools they evaluate. The project passes in each source, so a
  caisson revision works with any nixpkgs, home-manager, or colmena
  revision whose evaluator takes the same arguments.
- **Configurations for different tools nest**: the integrations for
  NixOS, nix-darwin, Home Manager, hjem, colmena, disko, terranix,
  system-manager, microvm.nix, NixOps4, and others take the same
  arguments, select from the same module registry, use the same
  package configs, and record the same manifest. A NixOS configuration
  can declare home-manager configurations nested in it, a colmena
  configuration can declare NixOS configurations as its nodes, and the
  caisson top, the outermost configuration of the project, publishes
  them.
- **Evaluation-weight gates** ([guide](eval-weight.md)): CI measures
  the evaluation cost that caisson adds and fails when it exceeds the
  committed limits.

## The relationship to flakes

Flakes do acquisition: fetching, pinning, and checking the
integrity of dependencies. They also do composition: deciding which
copy of each dependency an evaluation uses, through `follows`. caisson
separates acquisition from composition. Flakes keep acquisition, and composition happens
during evaluation. An overlay that two projects import is applied
once, because each overlay entry has a key, a string such as
`"example.base"`, and an import of the overlay is recognized by that
key. A
project overrides an overlay by replacing the entry with that key. A
local patch is an overlay entry with `key = null`. It cannot be
imported, and it is applied after the overlays that have a key. The sources of tools such as nixpkgs and
home-manager are passed in as `ecosystemSrc` arguments, instead of
being pinned again and wired through `follows`.

caisson publishes what it adds through `lib`, the flake output that
the flake schema leaves freeform. The built libraries, the module
registry, and the manifest all live there. The manifest records the
configurations of the project and how they were built. The other flake
outputs, such as `modules.<class>`, `overlays`, and the per-system
outputs, are derived from `lib` and keep the addresses of the standard
schema. A flake built this way uses a small, regular subset of the
flake schema, and evaluating it needs no changes to Nix.
