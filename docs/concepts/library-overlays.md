# Library Overlays

## The Problem

Nix overlays have a reputation problem. Package overlays in nixpkgs caused attribute collisions, silent shadowing, and unpredictable evaluation order, and the community learned to be cautious. That caution turned into a skepticism of library overlays, out of fear that a worse version of the same problems might occur.

The problems were not inherent to overlays as a mechanism. They came from how overlays were used: global modifications to shared namespaces, no convention for scoping additions, no way to declare dependencies between overlays, and no isolation between unrelated consumers. With those problems fixed, overlays extend an attribute set safely and compose.

caisson fixes those problems for library overlays. Flakes can then add functions to a composed `lib` in layers without colliding.

## What Makes Overlays Safe

Applied together, namespacing, merging with `prev`, closed-over dependencies, and declared dependencies address the collision and ordering risks.

### Namespacing

By convention, every overlay adds its functions under a dedicated attribute path rather than mixing into the top-level `lib`. A project called `myProject` puts its functions at `lib.myProject.*`:

```nix
overlay = final: prev: {
  myProject = (prev.myProject or {}) // {
    helper = x: x + 1;
  };
};
```

Two independent projects collide only when their names do: `lib.projectA.helper` and `lib.projectB.helper` exist side by side. A project can declare its name as the `name` argument to `mkLib`, and by convention its library overlays add functions under `lib.<name>`. Choose a distinctive name for a flake. Generic names like `utils` or `helpers` invite collisions, and project-specific names like `caisson` or `acme-infra` make them rare. caisson does not enforce the convention: if upstream flakes choose the same `name`, their functions are merged into the same attribute set.

### prev-Based Merging

With the `(prev.myProject or {}) // { ... }` pattern, overlays can add functions to `lib.myProject`, such as a base overlay and an extension overlay from the same project. The functions that each overlay adds are merged with those that the earlier overlays added, and none replaces another. This is the standard Nix overlay contract.

### Dependency Closure

`mkLibOverlay` passes the registering flake's dependencies to the overlay when it registers the overlay, through an argument set called the closure. Each overlay reads the pinned sources it was written against, whichever flake composes the final `lib`. Overlays from different upstream flakes each read the dependencies that their flake pins, even when they are composed into the same `lib`.

See [Closed-over Dependencies](./closed-over-dependencies.md) for the full mechanism.

### Dependency Tracking

A library overlay sometimes calls functions that another library overlay defines. Without declared dependencies, the overlays have to be listed in the right order by hand, and the order breaks when overlays are reorganized or added.

A registered overlay returns an attribute set `{ imports ? [ ], overlay }`, and `imports` lists the overlays it depends on. An `imports` entry is the name of a registered overlay, such as `"base"` or `"caisson/nixpkgs-lib"`, or a built overlay. A name is looked up in the registry of the flake that registers the importer. The closure has `mkLibOverlay` so that a dependency can also be built in place:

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

`mkLib` applies the overlays in `imports` before it applies `overlay`. So `prev.myProject.greet` exists when `fullName` is evaluated, whatever order the overlays have in `libOverlays`.

An imported overlay can declare further imports, and `mkLib` applies the whole dependency graph in order.

## Package Overlays and Library Overlays

Namespacing, the closure, and declared dependencies apply to package overlays as well as library overlays. Each is a `final: prev:` function that extends an attribute set.

For package overlays, the `pkgOverlays` registry on `mkLib` declares what each entry imports, and a package config selects entries from the registry. See the [library reference](../reference/lib.md) for `pkgOverlays` and `mkPkgOverlay`.

## Tradeoffs

These conventions cost evaluation time. caisson-core walks the import chains depth-first, and applies what an overlay imports before the overlay. A registered overlay has a key, its registry name, and is applied once, where its key first occurs, however many overlays import it. An overlay built in place in `imports` gets a key made from its importer and its position, so it is applied once for each overlay that imports it. caisson-core then folds the ordered overlays into the library. The evaluation cost rises with the number of overlays and the depth of the dependency graph.

The base library is added to the composition as an opaque attribute set. An overlay that overrides an attribute in the base library changes what readers of the composed library see. The functions inside the base library keep calling the original attribute.

For most flakes the overhead is small. It is larger when a flake composes many upstream library overlays. The [eval-weight harness](../eval-weight.md) measures the cost and holds it to a ceiling.

## Practical Patterns

### A Simple Library Overlay

The most common overlay adds namespaced functions to `lib`.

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

After composition, `lib.myProject.greet "world"` returns `"Hello, world!"`.

### An Overlay With Dependencies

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

The `imports` list ensures `default` is applied first, so `prev.myProject.greet` is available. Register the extended overlay normally:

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

### Common Mistakes to Avoid

- **Top-level additions.** Don't add attributes directly to `lib` (e.g., `{ helper = ...; }`). Always namespace under a project-specific attribute.
- **Forgetting `prev` merge.** Writing `myProject = { helper = ...; }` instead of `myProject = (prev.myProject or {}) // { helper = ...; }` will silently discard any functions added to `myProject` by earlier overlays.
- **Implicit ordering assumptions.** If overlay B uses a function from overlay A, declare the dependency with `{ overlay = ...; imports = [...]; }` rather than hoping the registration order is correct.

## Further Reading

- [How `lib` is composed](../deep-dives/how-lib-is-composed.md): the whole composition pass
- [Closed-over Dependencies](./closed-over-dependencies.md): how dependencies are closed over in overlays and modules
- `examples/literate-flake/`: a working example with a custom library overlay
