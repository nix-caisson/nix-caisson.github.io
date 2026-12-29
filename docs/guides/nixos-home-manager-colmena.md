# colmena, NixOS, and home-manager

This guide builds a homelab flake in three steps. The first step
declares a NixOS configuration for a laptop. The second step adds a
home-manager configuration for the user `alice`, so that switching
the laptop also activates alice's home-manager configuration. The
third step deploys the laptop and a server with colmena. Each tool
keeps its usual commands: `nixos-rebuild`, `home-manager`, and
`colmena` read the outputs that the flake publishes.

The guide uses these caisson terms:

- A configuration is one file that caisson evaluates with one tool,
  such as the NixOS configuration for a computer or the home-manager
  configuration for a user.
  [Configurations and modules](../concepts/configurations-and-modules.md)
  describes configurations.
- An integration is the part of caisson that evaluates one kind of
  configuration. The `nixos` integration evaluates NixOS
  configurations. [Choosing an integration](integrations.md) lists
  the integrations.
- The caisson top is the outermost configuration. caisson evaluates
  it into the flake's outputs, as
  [Getting started](../getting-started.md#the-caisson-top-configsflake-partsmy-project)
  shows.
- A nested configuration is a configuration that another
  configuration declares. It takes settings from that configuration,
  its parent.
  [Nested configurations](../concepts/nested-configurations.md)
  describes what a parent gives.

Each step is a complete example in
[`examples/`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples)
(`nixos`, `nixos-home-manager`, and `colmena`), and CI evaluates each
of them against caisson's main branch. The examples are flakes.
[Without flakes](../getting-started.md#without-flakes) shows the same
setup pinned with npins, and every file below except `flake.nix` stays
the same.

## How the files are organized

caisson expects you to keep each configuration in a separate file,
named `configs/<integration>/<name>/default.nix`. The laptop's NixOS
configuration is `configs/nixos/laptop/default.nix`. The home-manager
configuration for alice is `configs/home-manager/alice/default.nix`.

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

The caisson top is the flake-parts configuration named after the
project, here `configs/flake-parts/homelab/default.nix`. Every other
configuration is declared in it, or in a configuration declared in
it. The call `lib.caisson.flake-parts.mkTopConfiguration { }` in the
last line of `flake.nix` evaluates it into the flake's outputs.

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

The caisson top declares a NixOS configuration, `laptop`:

```nix
{{#include ../../examples/nixos/configs/flake-parts/homelab/default.nix}}
```

`mkConfiguration { }` with no arguments uses the file that matches the
attribute name: `caisson.nixos.configurations.laptop` gets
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

## Step 2: deploy a home-manager configuration to the laptop

Add a `home-manager` input to the flake. caisson's home-manager support
by default finds home-manager through the input with that name:

```nix
{{#include ../../examples/nixos-home-manager/flake.nix:2:9}}
```

The laptop's NixOS configuration declares alice's home-manager
configuration, the same way the caisson top declared the laptop:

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
  `caisson.home-manager.configurations.alice`.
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

[Nested configurations](../concepts/nested-configurations.md#using-settings-from-the-parent)
explains how a nested configuration uses settings from the
configuration it is nested in.

Switching the laptop activates alice's configuration: caisson adds a
systemd service, `home-manager-alice`, that runs her activation script
as `alice` whenever the laptop's NixOS configuration is switched to.
The flake also publishes her configuration as
`homeConfigurations."alice@laptop"`, so she can switch it separately:

```sh
nixos-rebuild switch --flake .#laptop
home-manager switch --flake .#alice@laptop
```

[topside](checks-and-topside.md) is the command-line tool for a
caisson project. `topside tree` shows which configuration is nested
in which, and the flake output each one is published as:

```console
$ topside tree
...  (flake-parts)   homelab

package configs
  default   x86_64-linux

configurations
  nixos            laptop   x86_64-linux   nixosConfigurations.laptop
    home-manager   alice    x86_64-linux   homeConfigurations."alice@laptop"
```

## Step 3: manage both the laptop and a server with colmena

Add a `colmena` input:

```nix
{{#include ../../examples/colmena/flake.nix:2:10}}
```

The caisson top now declares a colmena hive instead of the laptop:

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

The flake publishes the hive as `colmenaHive`, the output colmena
reads. The nodes are still published as `nixosConfigurations.laptop`
and `nixosConfigurations.server-1`, and alice's configuration as
`homeConfigurations."alice@laptop"`, so `nixos-rebuild` and
`home-manager` build exactly what colmena deploys:

```sh
colmena apply --on server-1
colmena apply-local --sudo
colmena apply --on @servers
```

```console
$ topside tree
...  (flake-parts)   homelab

package configs
  default   x86_64-linux

configurations
  caisson-colmena    colmenaHive                  colmenaHive
    nixos            laptop        x86_64-linux   nixosConfigurations.laptop
      home-manager   alice         x86_64-linux   homeConfigurations."alice@laptop"
    nixos            server-1      x86_64-linux   nixosConfigurations.server-1
```

## Checks

caisson adds a flake check for each configuration that builds
something: the system closure for each NixOS configuration, and the
activation package for each home-manager configuration. The hive
builds nothing, so it declares the
[`evaluation`](checks-and-topside.md#the-evaluation-check) check.
That check fails when a module in the hive misspells an option. The caisson top adds
the `registries` check, which reads each file the project registers.
`nix flake check` builds the checks, and `topside checks` lists them:

```console
$ topside checks
...   5 checks for x86_64-linux

name                category   needs   stages   description
activation          build                       the activation package of the home-manager configuration builds
evaluation          eval                        the configuration defines no option that does not exist, its assertions hold, and caisson refuses none of its arguments
laptop/toplevel     build                       the system closure of the NixOS configuration builds
registries          eval                        every registry entry can be read, and every registry entry that defines an option under `caisson` imports a module that declares it
server-1/toplevel   build                       the system closure of the NixOS configuration builds
```

## If you already have a colmena hive

The `caisson-colmena` integration, used above, declares each node as
a NixOS configuration. To bring over a hive written for colmena's
`makeHive`, with `meta` and `defaults`, use the `colmena` integration
instead.
[Choosing an integration](integrations.md) lists the other tools that
have a caisson-native integration and an integration compatible with
the upstream interface.
