# colmena, NixOS, and home-manager

This guide builds a homelab flake in three steps. The first step
declares a NixOS configuration for a laptop. The second step adds a
home-manager configuration for the user `alice`, so that switching
the laptop also activates alice's home-manager configuration. The
third step deploys the laptop and a server with colmena. Each tool
keeps its usual commands: `nixos-rebuild`, `home-manager`, and
`colmena` evaluate the outputs that the flake publishes.

Each step is a complete example in
[`examples/`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples)
(`nixos`, `nixos-home-manager`, and `colmena`), and CI evaluates each
of them against caisson's main branch. The examples are flakes.
[Without flakes](../getting-started.md#without-flakes) shows the same
setup pinned with npins, and every file below except `flake.nix` stays
the same.

## File layout

A configuration, in caisson, is a file that caisson evaluates with
one tool, such as the NixOS configuration for a computer.
[Configurations and modules](../concepts/configurations-and-modules.md)
describes configurations. caisson expects you to keep each
configuration in a separate file, named
`configs/<integration>/<name>/default.nix`. An integration is the
attribute set under `lib.caisson`, such as `lib.caisson.nixos`, whose
`mkConfiguration` declares and evaluates one tool's configurations.
[Integrations](../reference/integrations.md) lists the
integrations. The laptop's NixOS configuration is
`configs/nixos/laptop/default.nix`. The home-manager configuration
for alice is `configs/home-manager/alice/default.nix`.

Each file is a function of the arguments caisson passes in, and it
returns an ordinary module:

```nix
{ closure-lib, mkModule, ... }:   # what caisson passes in; most files ignore it
{ config, lib, pkgs, ... }:       # the usual module arguments
{
  # an ordinary NixOS (or home-manager, or colmena) module
}
```

caisson calls the first argument set the closure. It holds the
project's library and pins.
[Closed-over dependencies](../concepts/closed-over-dependencies.md)
describes it. The files in these examples don't use it, so they write
`{ ... }:`.

The outermost configuration is the flake-parts configuration named
after the project, here `configs/flake-parts/homelab/default.nix`.
caisson calls it the top configuration, as the
[Overview](../overview.md#terms) defines. Every configuration other
than a package config is nested in the top configuration. A package
config is declared in `mkLib`'s `pkgSets`, and its parent is the
library. The call
`lib.caisson.flake-parts.mkTopConfiguration { }` in the last line of
`flake.nix` evaluates it into the flake's outputs.

## Step 1: a NixOS configuration

`flake.nix`:

```nix
{{#include ../../examples/nixos/flake.nix}}
```

This is the `mkLib` call from [Getting started](../getting-started.md)
with `defaultEcosystemSrc` added. An ecosystem source is the upstream
source tree that an integration evaluates, such as nixpkgs for the
package sets. `defaultEcosystemSrc` names the source for each
ecosystem. Here `nixos = dependencies.nixpkgs` says that the NixOS
modules come from the `nixpkgs` input, because a NixOS configuration
needs them.
[Ecosystem sources](../concepts/ecosystem-sources.md) describes how
an integration finds its source.

The top configuration declares a NixOS configuration, `laptop`:

```nix
{{#include ../../examples/nixos/configs/flake-parts/homelab/default.nix}}
```

`mkConfiguration { }` with no arguments uses the file that matches the
attribute name: `caisson.children.nixos.laptop` gets
`configs/nixos/laptop/default.nix`. An attribute name with no file
under `configs/nixos` is refused, and the error lists the names that
have one. The file is an ordinary NixOS module:

```nix
{{#include ../../examples/nixos/configs/nixos/laptop/default.nix}}
```

The flake publishes it as `nixosConfigurations.laptop`, and
`networking.hostName` defaults to `laptop`:

```sh
nixos-rebuild build --flake .#laptop
```

## Step 2: a home-manager configuration

This step deploys a home-manager configuration for alice to the
laptop. Add a `home-manager` input to the flake. caisson's
home-manager support by default finds home-manager through the input
with that name:

```nix
{{#include ../../examples/nixos-home-manager/flake.nix:2:9}}
```

The laptop's NixOS configuration declares alice's home-manager
configuration, the same way the top configuration declared the laptop.
alice's home-manager configuration is then nested in the laptop's
NixOS configuration, and the laptop is its parent:

```nix
{{#include ../../examples/nixos-home-manager/configs/nixos/laptop/default.nix}}
```

Her configuration is in `configs/home-manager/alice/default.nix`:

```nix
{{#include ../../examples/nixos-home-manager/configs/home-manager/alice/default.nix}}
```

Because it's nested in the laptop's NixOS configuration, alice's
home-manager configuration gets values from the laptop
without setting them:

- `home.username` is `alice`, from the attribute name in
  `caisson.children.home-manager.alice`.
- `home.homeDirectory` and `home.uid` come from `users.users.alice` on
  the laptop. A user with no `users.users` entry, such as one that
  systemd-homed manages, sets `home.homeDirectory` in their
  home-manager configuration. The laptop lists that user in
  [`caisson.home-manager.activation.usersDeclaredElsewhere`](../reference/options.md#caissonhome-manageractivationusersdeclaredelsewhere).
  Without that, the laptop's NixOS configuration refuses the
  home-manager configuration, since a user without an account is
  usually a misspelled name.
- `pkgs` is the laptop's package set, and `nix.package` is the
  laptop's `nix.package`.

[Nested configurations](../concepts/nested-configurations.md#parent-settings)
explains how a nested configuration uses settings from its parent.

Switching the laptop activates alice's configuration: caisson adds a
systemd service, `home-manager-alice`, that runs her activation script
as `alice` whenever the laptop's NixOS configuration is switched to.
The flake also publishes her configuration as
`homeConfigurations."alice@laptop"`, so she can switch it separately:

```sh
nixos-rebuild switch --flake .#laptop
home-manager switch --flake .#alice@laptop
```

[topside](../reference/topside.md) is the command-line tool for a
caisson project. `topside configuration tree` shows which
configuration is nested in which, and the flake output each one is
published as:

```console
$ topside configuration tree
{{#include ../../tests/examples/topside/nixos-home-manager-configuration-tree.txt}}
```

## Step 3: a colmena hive

This step manages both the laptop and a server with colmena. Add a
`colmena` input:

```nix
{{#include ../../examples/colmena/flake.nix:2:10}}
```

The top configuration now declares a colmena hive instead of the laptop:

```nix
{{#include ../../examples/colmena/configs/flake-parts/homelab/default.nix}}
```

The hive's file, `configs/caisson-colmena/colmenaHive/default.nix`,
declares the NixOS configurations colmena deploys, its nodes:

```nix
{{#include ../../examples/colmena/configs/caisson-colmena/colmenaHive/default.nix}}
```

By default, every node of the hive gets colmena's `deployment.*`
options. The laptop is the configuration from step 2,
with alice's home-manager configuration still nested in it, plus a
deployment option:

```nix
{{#include ../../examples/colmena/configs/nixos/laptop/default.nix}}
```

`server-1` is deployed over SSH. `deployment.targetHost` defaults to
the node's `networking.fqdnOrHostName`. The node sets no domain, so
that default is `server-1`. `server-1` sets `deployment.targetHost`
to a full hostname:

```nix
{{#include ../../examples/colmena/configs/nixos/server-1/default.nix}}
```

The flake publishes the hive as
`configurations.caisson-colmena.colmenaHive`. It derives
`colmenaHive`, the output colmena evaluates, from that entry. The nodes
are also published as `nixosConfigurations.laptop` and
`nixosConfigurations.server-1`, and alice's configuration as
`homeConfigurations."alice@laptop"`, so `nixos-rebuild` and
`home-manager` build exactly what colmena deploys:

```sh
colmena apply --on server-1
colmena apply-local --sudo
colmena apply --on @servers
```

```console
$ topside configuration tree
{{#include ../../tests/examples/topside/colmena-configuration-tree.txt}}
```

## Checks

caisson adds a flake check for each configuration that builds
something: the system closure for each NixOS configuration, and the
activation package for each home-manager configuration. The hive
builds nothing, so it declares the
[`evaluation`](checks-and-topside.md#the-evaluation-check) check.
That check fails when a module in the hive misspells an option. The
top configuration adds the `registries` check, which forces each entry
the project registers. `nix flake check` builds the checks, and
`topside check list` lists them:

```console
$ topside check list
{{#include ../../tests/examples/topside/colmena-check-list.txt}}
```

## Existing colmena hives

The `caisson-colmena` integration, used above, declares each node as
a NixOS configuration. To bring over a hive written for colmena's
`makeHive`, with `meta` and `defaults`, use the `colmena` integration
instead.
[Integrations](../reference/integrations.md) lists the other tools that
have a caisson-native integration and an integration compatible with
the upstream interface.
