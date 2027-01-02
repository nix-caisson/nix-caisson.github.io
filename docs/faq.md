# FAQ

### What goes wrong without caisson that this fixes?

caisson addresses three problems that come up in projects made of
several flakes.

A flake-parts module that uses `inputs.foo` works only if every flake
that imports it also has an input named `foo`. Each flake in a chain
of dependencies then has to name the inputs of the flakes below it,
as inputs or as `follows` lines. Without the `follows` lines, the
lock holds a separate copy of each shared input for each flake that
pins it.

Overlays that write top-level attributes collide when two of them
write the same name.

A NixOS configuration, a
home-manager configuration, a nix-darwin configuration, and
configurations for other tools are each evaluated by a separate
function, and each of those functions takes a module list and a
package set. A flake that puts a home-manager configuration in a NixOS
configuration calls each function by hand, and decides which modules
and which package set each one gets. caisson has an integration for
each of these tools. The integrations take the same arguments, use
the same module registry and package configs, and record the
configurations they evaluate in the same manifest, which
[topside](reference/topside.md) prints. Because of this, a NixOS
configuration can declare home-manager configurations nested in it,
and the top configuration publishes them.

### Where does a registered file find its dependencies?

A registered file refers to them as
`closure-lib.caisson.dependencies.<name>`:

```nix
{ closure-lib, ... }:
{ ... }:
{
  imports = [ "${closure-lib.caisson.dependencies.disko}/module.nix" ];
}
```

The dependencies are the pinned trees that a flake passes to `mkLib`,
under their input names and without `self`. The line
`dependencies = caisson.lib.caisson.pins.flake inputs;`
in the `mkLib` call passes them. `closure-lib` is part of the closure,
the first argument set that `mkLibOverlay` and `mkModule` pass to each
registered file. caisson records the arguments given to `mkLib`,
such as `dependencies` and `systems`, in
`closure-lib.caisson.libManifest`, and
`closure-lib.caisson.dependencies` is taken from its `dependencies`
field.

A file always gets the dependencies pinned by the flake that
registered it. When another flake imports the overlay or module, the
file still gets those dependencies, and the importing flake needs no
matching inputs.
[Closed-over Dependencies](concepts/closed-over-dependencies.md)
describes the convention in full.

### What happens when two overlays define the same thing?

caisson applies the overlays in order. It walks the imports depth
first and applies each overlay after the overlays it imports. An
overlay that adds to an attribute set or a list from an earlier
overlay writes `prev.<name> // { … }` or `prev.<name> ++ [ … ]`, and
then both definitions are kept. For any other value, the later
definition wins. These are conventions, not rules that caisson
enforces: an overlay gets what the overlays before it returned as
`prev`, so it can combine the values in any way it needs.


### Can I adopt this incrementally in an existing flake-parts flake?

Yes. `lib.caisson.flake-parts.mkTopConfiguration` wraps `mkFlake`
from flake-parts, and plain flake-parts modules work unchanged. We
recommend starting by composing a library with `lib.caisson.mkLib`.
You can hand your existing top-level module to `mkTopConfiguration`
and let the conventions spread file by file from there. By default,
a `mkLib` call that gives a `root` fills each registry from the
directory under it named after the registry, such as `modules`. An existing flake
whose `modules` directory is laid out another way opts out of this
default, as [`conventions`](reference/lib-caisson.md#lib.caisson.conventions) describes.

### What does `lib.caisson.flake-parts.mkModule` do to my module?

It does the following:

- passes the closure, so the module can use `closure-lib`, including
  `closure-lib.caisson.dependencies`;
- records the file path as `_file`, so error messages name the file;
- gives a module registered by path a `key`, so the module system
  imports it at most once.

### Do I pin nixpkgs, home-manager, and the rest myself?

Yes. You pin nixpkgs, home-manager, and the other tools in your
flake. A caisson integration calls the evaluator for its tool from
whatever source you give it. caisson itself pins none of these tools,
so two projects that use the same caisson revision can use different
nixpkgs revisions. The tool versions are in your locks, where you can
see and change them.

A flake whose configurations all use the same nixpkgs can set a
default in `mkLib`, as a function of `dependencies`:

```nix
defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };
```

A caisson call can also take `ecosystemSrc`, a function of
`dependencies` that returns a single source for that call, such as
`dependencies: dependencies.nixpkgs`. That argument wins over the
default. When neither names a tool, caisson uses the dependency named
after the tool, such as the `home-manager` input for home-manager.
[Ecosystem sources](concepts/ecosystem-sources.md) covers these
sources.


### What does this cost at evaluation time?

caisson's overhead adds no nixpkgs or nixpkgs-lib evaluation. The
overhead is a minimal caisson project's evaluation minus the
evaluation of a plain flake-parts flake. The check in the caisson
repository's `tests/eval-weight` caps it. The check fails when a
deterministic counter rises above its committed baseline by more than
its allowed growth, or when an evaluation count rises at all. The
counters are thunks, values, environments, function and primop calls,
total allocations, and the number of nixpkgs, nixpkgs-lib, and
module-system evaluations.
[Evaluation weight](eval-weight.md) documents the check.

### How mature is this?

caisson is pre-release. Its author uses it heavily, and nobody else
uses it yet.
