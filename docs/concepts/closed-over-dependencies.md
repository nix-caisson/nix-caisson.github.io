# Closed-over Dependencies

## Overview

A module that a flake publishes often needs that flake's inputs, such as a package from another flake that the module enables. In flake-parts, a module reads the `inputs` of the flake that evaluates it, and for a published module that is the consuming flake. Without help, the publishing flake's inputs have to be passed to each module and library overlay by hand, through each place that calls it.

caisson passes them in an argument set called the **closure**. A file registered with `mkModule` or `mkLibOverlay` is a function that takes the closure and returns the module or the overlay:

```nix
{ closure-lib, mkModule, ... }:   # the closure
{ config, lib, pkgs, ... }:       # the usual module arguments
{
  # an ordinary module
}
```

The sources a project pins are its **dependencies**: the `dependencies` argument that the project passes to `mkLib`. A registered file reads a dependency as `closure-lib.caisson.dependencies.<name>`. A plain module, or an overlay that is already a `final: prev:` function, is registered without `mkModule` or `mkLibOverlay`.

## The Problem

In a standard flake-parts setup, a module that needs inputs gets them in one of these ways:

- Passing them via `specialArgs` (fragile, global)
- Using `config._module.args` (implicit, hard to trace)
- Threading them manually through every import

None of these compose well when modules are re-exported for downstream consumption.

## How caisson Handles It

### mkModule

A flake registers a module with the `mkModule` from the integration that
evaluates its class, such as `lib.caisson.nixos.mkModule` or
`lib.caisson.flake-parts.mkModule`. In each integration, `mkModule` is
`lib.caisson.mkModule`, a function of the registry key, applied to
the class that the integration evaluates:

```nix
mkModule = registryKey: freeformModule: ...
lib.caisson.flake-parts.mkModule = mkModule "flake"
```

A file passed to `mkModule` for a class is a function that takes the closure and returns an ordinary module:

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
| `closure-lib` | The composed `lib` of the project that registered the file. It is a different value from the `lib` module argument. A module imports another module from the same project by name from `closure-lib.caisson.modules.<class>`. A module reads a dependency that project pins from `closure-lib.caisson.dependencies.<name>`. |
| `mkModule` | The `mkModule` function bound to the same registry key, for a module that registers further modules |

`closure-lib.caisson.dependencies` is read from `closure-lib.caisson-core.libManifest.dependencies`. It holds the registering project's pinned sources under their names, without `self`. The flake-parts `inputs` module argument is a different value: it holds the consuming flake's inputs. A module reads a dependency in its body:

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

`mkModule` wraps a path module with `_file`, for error locations, and with `key = toString path`. Because of the key, a file passed through `mkModule` in two places is imported once, as when the same path is imported twice.

Passing a value that is not a function, such as an attribute set, a path to a plain module, or `null`, is an error. A plain module is imported or registered directly, without `mkModule`.

### mkLibOverlay

`mkLibOverlay` follows the same convention. A registered overlay is a function that takes `{ closure-lib, mkLibOverlay, mkModule, ... }` and returns an attribute set `{ imports ? [ ], overlay }`:

- `overlay` is the `final: prev:` function.
- `imports` lists the overlays that this overlay depends on.

`closure-lib` is the composed library of the project that registered the overlay, and it is bound lazily. Read `closure-lib` inside the `overlay` function. While the overlay is being registered, `closure-lib` does not exist yet, so `imports` cannot read it. An integration reads the registry of the project that registered it through `closure-lib`:

```nix
{ closure-lib, ... }:
{
  imports = [ "some-flake/default" ];
  overlay = final: prev: {
    upstreamVersion = closure-lib.caisson.dependencies.some-flake.lib.version;
  };
}
```

The string in `imports` names a registry entry. `some-flake/default` is the `default` lib overlay that the `some-flake` project exports. The entry is in the registry when `projects` lists `some-flake`.

## Key Functions

| Function | Purpose |
|---|---|
| `mkModule` | Creates `mkModule` for a registry key, which applies the registering project's closure to a module file |
| `mkLibOverlay` | Applies the closure to registered library overlays |
| `mkModules`, `mkLibOverlays` | Derive the registrations from `modules/<class>/<name>` (also `configs/<integration>/<name>`) and `lib-overlays/<name>`, applying `mkModule` and `mkLibOverlay` |
| `conventions` | Gives those registrations for the conventional directories under a root, and a package config for each configuration in `configs/nixpkgs` |
| `importApply` | Applies static arguments to a module through the import chain |
| `mkLib` | Composes a library from the overlays a project registers |
| `lib.caisson.flake-parts.mkTopConfiguration` | Evaluates the caisson top into the flake outputs |

## Further Reading

- [How dependencies are closed over](../deep-dives/how-dependencies-are-closed-over.md): the mechanism behind this convention
- [How `lib` is composed](../deep-dives/how-lib-is-composed.md): the whole composition pass
- [Module Classes](./module-classes.md): class-keyed module registration and export
- `examples/literate-flake/`: a working example demonstrating closed-over dependency wiring
