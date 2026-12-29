# How dependencies are closed over

A file registered through caisson is a function whose first argument
set is the closure, such as `{ closure-lib, mkModule, ... }:` for a
module.
[Closed-over Dependencies](../concepts/closed-over-dependencies.md)
says why caisson passes it. This page follows the pinned dependencies
from `mkLib` to a registered file. It also covers what each kind of
registered file receives, and which values come from which flake.

## The convention

A registered file is a function that takes the closure first, then the
arguments that the file ordinarily takes:

```nix
{ closure-lib, ... }:            # the closure
{ config, lib, pkgs, ... }:      # the ordinary module arguments
let
  foo-flake = closure-lib.caisson.dependencies.foo-flake;
  system = pkgs.stdenv.hostPlatform.system;
in
{
  services.foo.package = foo-flake.packages.${system}.default;
}
```

A file that needs nothing from the closure still takes the argument
set, as `{ ... }:`. So each registered file has the same shape, and a
reader knows what the first line is.

## Where the closure comes from

The flake defines the closure by calling `mkLib`:

```nix
lib = caisson.lib.caisson.mkLib {
  dependencies = caisson.lib.caisson.pins.flake inputs;
  root = caisson.lib.caisson.roots.flake inputs ./.;
  libOverlays = lib: { ... };
  modules = lib: { ... };
};
```

`dependencies` holds the sources the flake pins, as the flake pin
reader returns them. `mkLib` builds the registration helpers with
these `dependencies` bound in. It builds the library in stages. Each
stage is a library that a later argument of `mkLib` receives
([How `lib` is composed](how-lib-is-composed.md#the-stages)). It
passes each registration argument a lib that contains the helpers:

- `libOverlays` receives the core lib, which contains
  `lib.caisson.mkLibOverlay`.
- `modules` receives the bootstrap lib. Its helpers, such as
  `lib.caisson.flake-parts.mkModule`, `lib.caisson.nixos.mkModule`,
  and `lib.caisson.mkModule` that they are built from, have the
  `dependencies` bound in the same way.

A registration sees the dependencies that the registering flake passed
to `mkLib`, and no others. They do not include `self`. The manifest
records them as `lib.caisson-core.libManifest.dependencies`. A
registration reads them as `closure-lib.caisson.dependencies`, which
is read from that field. A registration reads the flake root from
`closure-lib.caisson.root`, and finds another module from
the same flake in `closure-lib.caisson.modules`.

## When the closure is applied

caisson applies the closure when the file is registered, before any
configuration is evaluated. `mkLibOverlay` and `mkModule` call the
registered function with the closure and keep the result. So the
registry, and what the flake exports, holds an ordinary overlay or
module with the closure already applied. `closure-lib` in the closure
is lazy. It is the registering project's composed library, and a file
reads it in a module body or an overlay function.

Exports work because of this order. A consumer who imports
`my-flake.modules.nixos.my-service` receives a plain NixOS module.
The closure was applied when my-flake registered the file, so the
module uses my-flake's dependencies. The consumer does not
declare them, pin them with `follows`, or know about them.

## What the closure contains

The closure differs by kind of registration, because caisson evaluates
the kinds at different times.

For a library overlay, the closure contains registration helpers and
the library of the project that defines the overlay:

- `closure-lib` is the defining flake's composed library, bound
  lazily. In the `overlay` function, `final` and `prev` are the library
  being composed, which may belong to a consumer. `closure-lib` is the
  defining flake's library. Through `closure-lib`, an integration
  reads the registry of the project that registered it, such as its
  `core` module, in whichever flake it is composed. An overlay reads
  `closure-lib` in the overlay function, or in a function that the
  overlay defines. `closure-lib` does not exist yet while the overlay
  is being registered. caisson reads the `imports` list during
  registration, so `imports` names registry entries as strings such as
  `"some-flake/default"`. The dependencies that flake pins are
  `closure-lib.caisson.dependencies`.
- `mkLibOverlay` is the same helper, for building nested overlays.
- `mkModule` comes from the defining project. The modules that the
  overlay makes get that project's dependencies and library.

For a module, the closure contains the finished library of the
defining project:

- `closure-lib` is the composed library of the defining flake. It is a
  different value from the `lib` module argument, as the next section
  explains. A module imports another module from the same flake by
  name from `closure-lib.caisson.modules.<class>`. The sources that
  flake pins are `closure-lib.caisson.dependencies`.
- `mkModule` is the `mkModule` bound to the same registry key, so a
  module that registers further modules registers them under that key.

For a package overlay, the closure contains `closure-lib` and
`mkPkgOverlay`.

An overlay that is already built, such as an export from another
flake, and a plain module are registered directly. Whoever built them
already applied their closures.

## The registering flake and the evaluating flake

A registered module has access to values from the flake that
registered it and from the flake being evaluated, and they look alike:

| Value | Which flake |
|---|---|
| `closure-lib.caisson.dependencies` | The flake that registered the file |
| `closure-lib` | The flake that registered the file |
| `inputs` module arg | The flake being evaluated |
| `lib` module arg | The flake being evaluated |

When a flake evaluates the files it registered, the registering flake
and the evaluating flake are the same, and the values agree. They
differ once a module is exported. A consumer evaluates the module, so
the `lib` argument is the library the consumer composed, and
`closure-lib` is still the library of the defining flake. A module
that formats a string with a `lib.<name>` helper from the registering
flake reads it from `closure-lib`. A module that inspects the
configuration it is evaluated into reads the ordinary arguments.

The same split decides which nixpkgs a module builds against. An
exported module that uses `closure-lib.caisson.dependencies.nixpkgs`
gets the nixpkgs that the defining flake pins, even when the consumer
pins a different nixpkgs. The files in each flake run against the
pins that the flake was tested with. Each pin is in the lock file of
the flake that holds it, and the repositories upgrade independently.
A consumer that wants to override one of those pins can still use
`follows` on the defining flake's input. The dependencies hold the
inputs as the defining flake's lock resolved them, and `follows`
changes that resolution.

## importApply

`lib.caisson.importApply` applies static arguments to a module in
`imports` and keeps the module file in error messages:

- a path is imported and wrapped with its `_file`;
- the wrapper modules that registration produces are walked, and kept;
- the arguments are applied to the innermost function.

```nix
imports = [
  (closure-lib.caisson.importApply ./listener.nix { port = 8080; })
];
```

Here `listener.nix` begins with `{ port }:` and receives the arguments
as its first argument set. A plain lambda around the module would also
work, but the module system would see an anonymous function, and
error messages would not point at the file.

## Seeing it in the example

`examples/literate-flake/` is a working flake that uses this
convention. Its `flake.nix` passes the dependencies to `mkLib`, and a
comment there explains how a file reads them as
`closure-lib.caisson.dependencies`. Its modules take the closure and
the module arguments.
[Using acme from the homelab](../guides/other-projects.md#using-acme-from-the-homelab)
shows the consuming side. There, a second flake lists the defining
project in `projects` and uses the entries that project exports.
