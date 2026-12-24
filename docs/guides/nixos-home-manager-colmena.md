# NixOS, home-manager and colmena

This guide builds a project in three steps:

1. a NixOS configuration;
2. a home-manager configuration declared inside that NixOS
   configuration, which the NixOS configuration activates;
3. that NixOS configuration declared inside a colmena configuration,
   with a second NixOS configuration beside it.

The project of each step is an example in
[`examples/`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples)
of the repository of this site (`nixos`, `nixos-home-manager` and
`colmena`), which CI evaluates against the main branch of caisson. The
examples are flakes. caisson does not require flakes:
[Without flakes](../getting-started.md#without-flakes) sets up the
same `mkLib` call with npins, and the configurations below are the same
files in such a project.

## Step 1: a NixOS configuration

`flake.nix`:

```nix
{{#include ../../examples/nixos/flake.nix}}
```

The `mkLib` call is the one of
[Getting started](../getting-started.md), with the `nixos` ecosystem
added to `defaultEcosystemSrc`: the NixOS integration evaluates the
module collection of the source under the key `nixos`, and this
project takes it from the `nixpkgs` input.

The configuration of the caisson top,
`configs/flake-parts/homelab/default.nix`, declares the NixOS
configuration:

```nix
{{#include ../../examples/nixos/configs/flake-parts/homelab/default.nix}}
```

`lib.caisson.nixos.mkConfiguration { }` evaluates the NixOS
configuration registered in `configs/nixos/laptop/`, the name it is
declared under:

```nix
{{#include ../../examples/nixos/configs/nixos/laptop/default.nix}}
```

The file is a NixOS module under the closure argument set. The NixOS
configuration is published as `nixosConfigurations.laptop`, and
`networking.hostName` defaults to `laptop`.

```sh
nixos-rebuild build --flake .#laptop
```

## Step 2: a home-manager configuration inside it

The flake gets a `home-manager` input. The home-manager integration
resolves the ecosystem `home-manager` to the input of that name.

```nix
{{#include ../../examples/nixos-home-manager/flake.nix:2:7}}
```

The NixOS configuration declares the home-manager configuration of
`alice`:

```nix
{{#include ../../examples/nixos-home-manager/configs/nixos/laptop/default.nix}}
```

The home-manager configuration is registered in
`configs/home-manager/alice/`:

```nix
{{#include ../../examples/nixos-home-manager/configs/home-manager/alice/default.nix}}
```

home-manager evaluates the home-manager configuration on the package
set that the NixOS configuration selects for the configurations
declared inside it. `home.username` is the name the home-manager
configuration is declared under. caisson adds the module
`nixos-parent` to the home-manager configurations declared inside a
NixOS configuration. It sets `home.homeDirectory` and `home.uid` from
`users.users.alice`, and the Nix package from the NixOS configuration.
A home-manager configuration whose user has no account in
`users.users` sets `home.homeDirectory` itself.

The NixOS configuration activates the home-manager configuration: the
default NixOS module of caisson writes a systemd service
`home-manager-alice`, which runs the activation script as `alice` when
the NixOS configuration is switched to. The home-manager configuration
is also published as `homeConfigurations."alice@laptop"`, so
home-manager can activate it alone:

```sh
nixos-rebuild switch --flake .#laptop
home-manager switch --flake .#alice@laptop
```

topside shows the nesting and where each module of the home-manager
configuration comes from:

```console
$ topside tree
...  (flake-parts)   homelab

package configs
  default   x86_64-linux

configurations
  nixos            laptop   x86_64-linux   nixosConfigurations.laptop
    home-manager   alice    x86_64-linux   homeConfigurations."alice@laptop"
$ topside selections nixosConfigurations.laptop.alice
children.system.x86_64-linux.children.nixos.laptop.children.system.x86_64-linux.children.home-manager.alice  (home-manager)
  moduleImports   default   modules.homeManager."caisson/default" modules.homeManager.nixos-parent
  default selection here
    modules.homeManager."caisson/default"   the registry entry named default
    modules.homeManager.nixos-parent        from children.system.x86_64-linux.children.nixos.laptop   modules/nixos/default/caisson
  added above, by class
    hjem          from children.system.x86_64-linux.children.nixos.laptop   modules/nixos/default/caisson
    homeManager   from children.system.x86_64-linux.children.nixos.laptop   modules/nixos/default/caisson
  added to the defaults of the configurations declared inside it
    (none)
```

## Step 3: inside a colmena configuration

The flake gets a `colmena` input, which caisson-colmena resolves as
the ecosystem `colmena`:

```nix
{{#include ../../examples/colmena/flake.nix:2:8}}
```

The configuration of the caisson top declares a colmena configuration
named `colmenaHive`:

```nix
{{#include ../../examples/colmena/configs/flake-parts/homelab/default.nix}}
```

The colmena configuration, `configs/caisson-colmena/colmenaHive/`,
declares the NixOS configurations that colmena deploys, its nodes:

```nix
{{#include ../../examples/colmena/configs/caisson-colmena/colmenaHive/default.nix}}
```

The default module of caisson-colmena adds the NixOS module
`colmena-deployment`, which declares the `deployment` options of
colmena, to the nearest NixOS configurations declared inside it. The
laptop is the NixOS configuration of step 2 with a deployment option:

```nix
{{#include ../../examples/colmena/configs/nixos/laptop/default.nix}}
```

`server-1` is deployed over SSH. `deployment.targetHost` defaults to
the name of the node, and this one sets it:

```nix
{{#include ../../examples/colmena/configs/nixos/server-1/default.nix}}
```

The colmena configuration named `colmenaHive` is published as the
`colmenaHive` output, the hive colmena reads from a flake. The nodes
are published as `nixosConfigurations` as well, and the home-manager
configuration of `alice` as `homeConfigurations."alice@laptop"`, so
`nixos-rebuild` and `home-manager` build what colmena deploys.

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

The integrations declare a check for each configuration that has an
artifact to build. `nix flake check` builds them, and topside lists
them:

```console
$ topside checks
...   4 checks for x86_64-linux

name                category   needs   stages   description
activation          build                       the activation package of the home-manager configuration builds
laptop/toplevel     build                       the system closure of the NixOS configuration builds
registries          eval                        every registry entry that defines an option under `caisson` imports a module that declares it
server-1/toplevel   build                       the system closure of the NixOS configuration builds
```

## The other colmena integration

caisson-colmena, used here, declares the nodes as NixOS configurations,
and we recommend it for new configurations. The integration `colmena` takes a hive written for the
`makeHive` function of colmena, with `meta` and `defaults`, and is for
porting an existing hive. [Choosing an integration](integrations.md)
lists the other tools with a native and an upstream-compatible
integration.
