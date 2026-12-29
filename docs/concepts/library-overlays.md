# Library Overlays

A flake that publishes Nix functions usually publishes them as a `lib`
output, separate from the nixpkgs library. A consumer calls them as
`inputs.<flake>.lib.<name>`. A function that calls functions from
another flake has to be handed the `lib` output of that flake. In a
caisson project, the project's functions and those of the projects it
lists are in one library, `lib`, which the project composes from
library overlays.

A library overlay is a `final: prev:` function that adds functions to
`lib`, as a nixpkgs overlay adds packages to `pkgs`. `mkLib` composes
the library from the library overlays that the project and the
projects it lists register. A module receives that library as its
`lib` argument, so `lib.my-project.greeting` works in every
configuration of the project.

## What goes wrong with overlays, and what caisson does about it

Package overlays in nixpkgs caused attribute collisions, silent
shadowing, and unpredictable evaluation order. That led to skepticism
of library overlays, from fear of a worse version of the same
problems. The problems came from how overlays were used. Overlays
changed shared names globally, had no convention for scoping
additions, had no way to declare dependencies on other overlays, and
had no isolation between unrelated consumers.

caisson addresses the collision and ordering risks for library
overlays with four rules applied together: namespacing, merging with
`prev`, closed-over dependencies, and declared dependencies. Flakes
can then add functions to a composed `lib` in layers without
colliding.

### Namespacing

By convention, every overlay adds its functions under a dedicated
attribute path rather than directly in `lib`. A project called
`myProject` puts its functions under `lib.myProject`:

```nix
overlay = final: prev: {
  myProject = (prev.myProject or {}) // {
    helper = x: x + 1;
  };
};
```

Two independent projects collide only when their names do.
`lib.projectA.helper` and `lib.projectB.helper` exist side by side. A
project can declare its name as the `name` argument to `mkLib`, and
by convention its library overlays add functions under `lib.<name>`.
Choose a distinctive name for a flake. Generic names like `utils` or
`helpers` invite collisions, and project-specific names like `caisson`
or `acme-infra` make them rare. caisson does not enforce the
convention. If upstream flakes choose the same `name`, their functions
are merged into the same attribute set.

### Merging with prev

With the `(prev.myProject or {}) // { ... }` pattern, overlays can add
functions to `lib.myProject`, such as a base overlay and an extension
overlay from the same project. The functions that each overlay adds
are merged with those that the earlier overlays added, and none
replaces another. This is the standard Nix overlay contract.

### Closed-over dependencies

`mkLibOverlay` passes the registering flake's dependencies to the
overlay when it registers the overlay, through the closure. Each
overlay reads the pinned sources it was written against, whichever
flake composes the final `lib`. Overlays from different upstream
flakes each read the dependencies that their flake pins, even when
they are composed into the same `lib`.
[Closed-over Dependencies](./closed-over-dependencies.md) describes
the mechanism.

### Declared dependencies

A library overlay sometimes calls functions that another library
overlay defines. Without declared dependencies, the overlays have to
be listed in the right order by hand, and the order breaks when
overlays are reorganized or added.

A registered overlay returns an attribute set
`{ imports ? [ ], overlay }`, and `imports` lists the overlays it
depends on. An `imports` entry is the name of a registered overlay,
such as `"base"` or `"caisson/nixpkgs-lib"`, or a built overlay. A
name is looked up in the registry of the flake that registers the
importer. The closure has `mkLibOverlay`, so a dependency can also be
built in place:

```nix
{ mkLibOverlay, ... }:
{
  overlay = final: prev: {
    myProject = (prev.myProject or {}) // {
      fullName = person: "${prev.myProject.greet person} (${person})";
    };
  };
  imports = [ (mkLibOverlay ./greet-overlay.nix) ];
}
```

`mkLib` applies the overlays in `imports` before it applies `overlay`.
So `prev.myProject.greet` exists when `fullName` is evaluated,
whatever order the overlays have in `libOverlays`.

An imported overlay can declare further imports, and `mkLib` applies
the whole dependency graph in order.

## Writing library overlays

### A simple library overlay

The simplest overlay adds namespaced functions to `lib`.

```nix
# lib-overlays/default/default.nix
{ closure-lib, ... }:
{
  imports = [ ];
  overlay = final: prev: {
    myProject = (prev.myProject or {}) // {
      greet = name: "Hello, ${name}!";
      double = x: x * 2;
      upstreamVersion = closure-lib.caisson.dependencies.some-flake.lib.version;
    };
  };
}
```

The closure is the first argument set. `closure-lib` here is the
composed library of the flake that defines the overlay. So
`closure-lib.caisson.dependencies.some-flake` is the `some-flake` that
this flake pins, whichever downstream flake composes the overlay. An
overlay that needs nothing from the closure still takes the argument
set, as `{ ... }:`.

Register it in the `mkLib` call:

```nix
libOverlays = lib: {
  default = lib.caisson.mkLibOverlay ./lib-overlays/default;
};
```

After composition, `lib.myProject.greet "world"` returns
`"Hello, world!"`.

### An overlay with dependencies

When one overlay needs functions from another, declare the dependency:

```nix
# lib-overlays/extended/default.nix
{ mkLibOverlay, ... }:
{
  overlay = final: prev: {
    myProject = (prev.myProject or {}) // {
      greetLoud = name: final.toUpper (prev.myProject.greet name);
    };
  };
  imports = [ (mkLibOverlay ../default) ];
}
```

The `imports` list makes `mkLib` apply `default` first, so
`prev.myProject.greet` exists. Register the extended overlay the same
way:

```nix
libOverlays = lib: {
  default = lib.caisson.mkLibOverlay ./lib-overlays/default;
  extended = lib.caisson.mkLibOverlay ./lib-overlays/extended;
};
```

An entry named `default` composes when the `mkLib` call gives no
`libOverlayImports`. The `extended` entry composes when the `mkLib`
call names it in `libOverlayImports` or `extraLibOverlayImports`:

```nix
extraLibOverlayImports = lib: [
  lib.caisson-core.libManifest.libOverlays.extended
];
```

To put `extended` in the library of a consumer whose `mkLib` call
gives no `libOverlayImports`, a project has its `default` entry import
`extended`.

### Common mistakes

- **Additions directly in lib.** An overlay that adds attributes
  directly to `lib`, such as `{ helper = ...; }`, can collide with any
  other project. Namespace them under a project-specific attribute.
- **No merge with prev.** Writing `myProject = { helper = ...; }`
  instead of `myProject = (prev.myProject or {}) // { helper = ...; }`
  discards any functions that earlier overlays added to `myProject`,
  with no error.
- **Implicit ordering.** If overlay B uses a function from overlay A,
  declare the dependency with `{ overlay = ...; imports = [...]; }`
  rather than relying on the registration order.

## Package overlays and library overlays

Namespacing, the closure, and declared dependencies apply to package
overlays as well as library overlays. Each is a `final: prev:`
function that extends an attribute set.

For package overlays, the `pkgOverlays` registry on `mkLib` declares
what each entry imports, and a package config selects entries from the
registry. See the [library reference](../reference/lib.md) for
`pkgOverlays` and `mkPkgOverlay`.

## Tradeoffs

These conventions cost evaluation time. caisson-core walks the import
chains depth-first, and applies what an overlay imports before the
overlay. A registered overlay has a key, its registry name, and is
applied once, where its key first occurs, however many overlays import
it. An overlay built in place in `imports` gets a key made from its
importer and its position, so it is applied once for each overlay that
imports it. caisson-core then folds the ordered overlays into the
library. The evaluation cost rises with the number of overlays and the
depth of the dependency graph.

The base library is added to the composition as an opaque attribute
set. An overlay that overrides an attribute in the base library
changes what readers of the composed library see. The functions inside
the base library keep calling the original attribute.

For most flakes the overhead is small. It is larger when a flake
composes many upstream library overlays. The
[eval-weight harness](../eval-weight.md) measures the cost and holds it
to a ceiling.

## Further reading

- [How `lib` is composed](../deep-dives/how-lib-is-composed.md): the
  whole composition pass
- [Closed-over Dependencies](./closed-over-dependencies.md): how
  dependencies are closed over in overlays and modules
- `examples/literate-flake/`: a working example with a custom library
  overlay
