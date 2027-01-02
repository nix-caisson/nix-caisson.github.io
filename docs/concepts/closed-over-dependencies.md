# Closed-over Dependencies

A module that a flake publishes often needs that flake's inputs, such
as a package from another flake that the module enables. In
flake-parts, a module gets the `inputs` of the flake that evaluates
it. For a published module, that is the consuming flake, not the
publishing one. A module that needs the inputs of the flake that
publishes it gets them in one of these ways:

- The consuming flake passes them in `specialArgs`, which gives them to
  every module in the evaluation.
- A module sets them in `config._module.args`, and the modules that
  take them as arguments do not show where they came from.
- Each place that imports the module passes them by hand.

In each of these, the consuming flake supplies the publishing flake's
inputs through every place that imports the module or a library
overlay.

caisson passes them in an argument set called the closure. The closure
is the first argument of each file that a project registers with a
constructor such as `mkModule`. It comes before the arguments that the
module system or the overlay passes. It holds the library of the
project that registered the file. That library holds the project's
pins. caisson applies the closure when the project registers the file. A
published module therefore carries the pins of the project that
published it. The word is caisson's term for this argument set, not a
Nix store closure.

A file registered with `mkModule` or `mkLibOverlay` is a function that
takes the closure and returns the module or the overlay:

```nix
{ closure-lib, mkModule, ... }:   # the closure
{ config, lib, pkgs, ... }:       # the usual module arguments
{
  # an ordinary module
}
```

The sources a project pins are its dependencies, the `dependencies`
argument that the project passes to `mkLib`. A registered file refers
to a dependency as `closure-lib.caisson.dependencies.<name>`. A plain
module, or an overlay that is already a `final: prev:` function, is
registered without `mkModule` or `mkLibOverlay`.

## mkModule

A flake registers a module with the `mkModule` from the integration
that evaluates its class, such as `lib.caisson.nixos.mkModule` or
`lib.caisson.flake-parts.mkModule`. In each integration, `mkModule` is
`lib.caisson.mkModule` applied to the registry key of the class that
the integration evaluates:

```nix
mkModule = registryKey: freeformModule: ...
lib.caisson.flake-parts.mkModule = mkModule "flake"
```

A file passed to `mkModule` for a class is a function that takes the
closure and returns an ordinary module:

```nix
# Uses closure values
{ closure-lib, mkModule, ... }:
{ config, lib, ... }:
{ ... }

# Ignores the closure but still takes the argument set
{ ... }:
{ config, lib, ... }:
{ ... }
```

The closure contains these attributes:

| Key | Value |
|---|---|
| `closure-lib` | The composed `lib` of the project that registered the file. It is a different value from the `lib` module argument. A module imports another module from the same project by name from `closure-lib.caisson.modules.<class>`. A module refers to a dependency that project pins as `closure-lib.caisson.dependencies.<name>`. |
| `mkModule` | The `mkModule` function bound to the same registry key, for a module that registers further modules |

`closure-lib.caisson.dependencies` is taken from
`closure-lib.caisson.libManifest.dependencies`. It holds the
registering project's pinned sources under their names, without
`self`. The flake-parts `inputs` module argument is a different value.
It holds the consuming flake's inputs. A module refers to a dependency
in its body:

```nix
{ closure-lib, ... }:
{ config, lib, pkgs, ... }:
let
  foo-flake = closure-lib.caisson.dependencies.foo-flake;
  system = pkgs.stdenv.hostPlatform.system;
in
{
  services.foo.package = foo-flake.packages.${system}.default;
}
```

`mkModule` wraps a path module with `_file`, for error locations, and
with `key = toString path`. Because of the key, a file passed through
`mkModule` in two places is imported once, as when the same path is
imported twice.

Passing a value that is neither a function nor a wrapper, such as
`null`, a path to a plain module, or another attribute set, is an
error. A wrapper is `{ _file; imports = [ <function> ]; }`, and the
function in its `imports` gets the closure. A plain module is imported or registered directly,
without `mkModule`.

## mkLibOverlay

A library overlay adds functions to `lib`
([Library overlays](library-overlays.md)). `mkLibOverlay` registers
one with the same convention. A registered overlay is a function that
takes `{ closure-lib, mkLibOverlay, mkModule, ... }` and returns an
attribute set `{ imports ? [ ], overlay }`:

- `overlay` is the `final: prev:` function.
- `imports` lists the overlays that this overlay depends on.

`closure-lib` is the composed library of the project that registered
the overlay, and it is bound lazily. An overlay uses `closure-lib`
inside the `overlay` function. While the overlay is being registered,
`closure-lib` does not exist yet, so `imports` cannot use it. An
integration refers, through `closure-lib`, to the registry of the
project that registered the integration:

```nix
{ closure-lib, ... }:
{
  imports = [ "some-flake/default" ];
  overlay = final: prev: {
    upstreamVersion = closure-lib.caisson.dependencies.some-flake.lib.version;
  };
}
```

The string in `imports` names a registry entry. `some-flake/default`
is the `default` library overlay that the `some-flake` project
exports. The entry is in the registry when `projects` lists
`some-flake`.

## Key functions

| Function | Purpose |
|---|---|
| `mkModule` | Creates `mkModule` for a registry key, which applies the registering project's closure to a module file |
| `mkLibOverlay` | Applies the closure to registered library overlays |
| `mkModules`, `mkLibOverlays` | Derive the registrations from `modules/<class>/<name>` (also `configs/<integration>/<name>`) and `lib-overlays/<name>`, applying `mkModule` and `mkLibOverlay` |
| `conventions` | Gives those registrations for the conventional directories under a root, and a package config for each configuration in `configs/nixpkgs` |
| `importApply` | Applies static arguments to a module through the import chain |
| `mkLib` | Composes a library from the overlays a project registers |
| `lib.caisson.flake-parts.mkTopConfiguration` | Evaluates the top configuration into the flake outputs |

## Related pages and examples

- [Closing over dependencies](../deep-dives/how-dependencies-are-closed-over.md):
  when caisson applies the closure, and what each kind of registered
  file receives
- [Composing `lib`](../deep-dives/how-lib-is-composed.md): the
  whole composition pass
- [Module classes](./module-classes.md): class-keyed module
  registration and export
- `examples/literate-flake/`: a working flake that passes its
  dependencies to its modules through the closure
