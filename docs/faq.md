# FAQ

### What goes wrong without caisson that this fixes?

Caisson addresses major failure patterns seen in poly-flake
setups:

First, input explosion: a flake-parts module that uses `inputs.foo`
works only if every downstream flake also pulls in `foo`.  This ends
up meaning that each level of a dependency tree has to re-mention all
of its transitive dependencies, either directly or in the form of a
bunch of "follow" pins, or else you get an explosion of flake
versions.

Second, collisions: Overlays that write top-level attributes tend to
fight over the same flat namespace.

Third, configuration composition: a NixOS configuration, a
home-manager configuration, a nix-darwin configuration, and the
configurations of other tools are each evaluated by a separate
function, and each of those functions takes a module list and a
package set. A flake that puts a home-manager configuration in a NixOS
configuration calls each function by hand, and decides which modules
and which package set each one gets. caisson has an integration for
each of these tools. The integrations take the same arguments, read
the same module registry and package configs, and record the
configurations they evaluate in the same manifest, the record that
topside prints. Because of this, a NixOS configuration can declare
home-manager configurations nested in it, and the caisson top, the
outermost configuration of the project, publishes both.

### Where does a registered file find the dependencies of its flake?

A registered file reads them as `closure-lib.caisson.dependencies.<name>`:

```nix
{ closure-lib, ... }:
{ ... }:
{
  imports = [ "${closure-lib.caisson.dependencies.disko}/module.nix" ];
}
```

The dependencies are the pinned trees that a flake passes to `mkLib`,
under their input names and without `self`. The line
`inherit (caisson.lib.caisson.pins.flake inputs) dependencies root;`
in the `mkLib` call passes them. `closure-lib` is part of the closure,
the first argument set that `mkLibOverlay` and `mkModule` pass to each
registered file. caisson-core records the arguments given to `mkLib`,
such as `dependencies` and `systems`, in
`closure-lib.caisson-core.libManifest`, and
`closure-lib.caisson.dependencies` is read from its `dependencies`
field.

A file always reads the dependencies of the flake that registered it.
When another flake imports the overlay or module, the file still sees
the dependencies of the flake it came from, and the importing flake
needs no matching inputs.
[Closed-over Dependencies](concepts/closed-over-dependencies.md)
describes the convention in full.

### What happens when two overlays define the same thing?

caisson applies the overlays in order. It walks the imports depth
first and applies each overlay after the overlays it imports. An
overlay that adds to an attribute set or a list from an earlier
overlay writes `prev.<name> // { … }` or `prev.<name> ++ [ … ]`, and
then the definitions of both overlays are kept. For any other value,
the definition of the later overlay wins. These are conventions, not
rules that caisson enforces: an overlay reads the result of the
overlays before it as `prev`, so it can combine the values in any way
it needs.


### Can I adopt this incrementally in an existing flake-parts flake?

Yes. `lib.caisson.flake-parts.mkTopConfiguration` wraps the
`mkFlake` of flake-parts, and plain
flake-parts modules work unchanged. We recommend starting by
composing a library with `lib.caisson.mkLib`. You can hand your
existing top-level module to `mkTopConfiguration` and let the conventions
spread file by file from there.

### What does `lib.caisson.flake-parts.mkModule` do to my module?

It does the following:

- passes the closure, so the module can use `closure-lib`, including
  `closure-lib.caisson.dependencies`;
- records the path of the file as `_file`, so error messages name the
  file;
- gives a module registered by path a `key`, so the module system
  imports it at most once.

### Do I pin nixpkgs, home-manager, and the rest myself?

Yes. You pin nixpkgs, home-manager, and the other tools in your
flake. A caisson integration calls the evaluator of the tool from
whatever source you give it. caisson itself pins none of these tools,
so two projects that use the same caisson revision can use different
nixpkgs revisions. The versions of the tools are in your locks, where
you can see and change them.

A flake whose configurations all use the same nixpkgs can set a
default in `mkLib`, as a function of `dependencies`:

```nix
defaultEcosystemSrc = dependencies: { nixos = dependencies.nixpkgs; };
```

A single caisson call can also take `ecosystemSrc`, a function of
`dependencies` of the same shape, and that argument wins over the
default. When neither names a tool, caisson uses the dependency with
the name of the tool, such as the input `home-manager` for
home-manager. [Ecosystem sources](concepts/ecosystem-sources.md)
covers these sources.


### What does this cost at evaluation time?

Measurements show: relatively little. The eval-weight harness runs in
CI and holds caisson's overhead (a minimal caisson consumer minus a
raw flake-parts flake) to ceilings on deterministic counters:
thunks, values, allocations, and full nixpkgs, nixpkgs-lib, and
module-system evaluation counts. The overhead is orders of magnitude
below a single nixpkgs evaluation.  [Evaluation
weight](eval-weight.md) documents the harness and the current numbers.

### How mature is this?

caisson is pre-release. Its author uses it heavily, and nobody else
uses it yet.
