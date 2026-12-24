# Hardware and disks

This guide declares a computer as configurations declared inside each
other:

1. its hardware, a caisson-facter configuration holding the report of
   nixos-facter;
2. its disk layout, a caisson-disko configuration;
3. the NixOS configuration installed onto that layout.

The NixOS configuration gets the hardware settings from the report and
its file systems from the layout. A layout can hold several NixOS
configurations, and a computer can have several layouts.

The example is
[`examples/hardware-disks`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/hardware-disks)
of the repository of this site, which CI evaluates against the main
branch of caisson. It is a flake. caisson does not require flakes, and
[Without flakes](../getting-started.md#without-flakes) sets up the same
`mkLib` call with npins.

## The flake

```nix
{{#include ../../examples/hardware-disks/flake.nix}}
```

The `disko` input is the source caisson-disko types `disko.devices`
with and builds the scripts from. caisson-facter needs no source: the
NixOS module that reads the report is part of nixpkgs. The
`upgrades.disko` entry is described in
[Checks, upgrades and topside](checks-and-topside.md).

## The hardware

The configuration of the caisson top declares the hardware of the
computer `box-1`:

```nix
{{#include ../../examples/hardware-disks/configs/flake-parts/homelab/default.nix}}
```

`configs/caisson-facter/box-1/default.nix` names the report and
declares the disk layout:

```nix
{{#include ../../examples/hardware-disks/configs/caisson-facter/box-1/default.nix}}
```

`facter.json` is the report `nixos-facter` writes on the computer,
here the report of the facter test of nixpkgs. caisson-facter refuses a
report whose `version` it does not know. Each value in the file is a
default of `facter.report` at its attribute path, so a module that
defines one value, such as `facter.report.uefi.supported = true;`,
replaces it and keeps the rest. A definition of a list replaces the
list whole. The nearest NixOS configurations declared inside get the
NixOS module `caisson-facter-hardware`, which defines each value of
`hardware.facter.report` from the report at `mkDefault` priority. The
nearest disk layouts declared inside get the caisson-disko module of
the same name, which gives the layout the report as `facter.report`.

`lib.caisson-core.evalManifest.name` is the name the configuration is
declared under, `box-1`. Declaring the layout under that name selects
the layout registered as `configs/caisson-disko/box-1`.

## The disk layout

```nix
{{#include ../../examples/hardware-disks/configs/caisson-disko/box-1/default.nix}}
```

`disko.devices` is the grammar of disko. The NixOS configurations
declared inside the layout get the module `caisson-disko-layout`,
which defines `fileSystems`, `boot` and `swapDevices` from the layout.
The layout is published as `diskoConfigurations.box-1`, which the
command of disko formats and mounts:

```sh
sudo nix run github:nix-community/disko -- --mode destroy,format,mount --flake .#box-1
```

## The NixOS configuration

```nix
{{#include ../../examples/hardware-disks/configs/nixos/box-1/default.nix}}
```

It sets no `fileSystems` and no hardware options. It is published as
`nixosConfigurations.box-1`, and its `networking.hostName` is `box-1`:

```sh
nixos-install --flake .#box-1
```

topside shows the three configurations and the checks the layout and
the NixOS configuration declare:

```console
$ topside tree
...  (flake-parts)   homelab

package configs
  default   x86_64-linux

configurations
  caisson-facter    box-1
    caisson-disko   box-1                  diskoConfigurations.box-1
      nixos         box-1   x86_64-linux   nixosConfigurations.box-1
$ topside checks
...   3 checks for x86_64-linux

name         category   needs   stages   description
format       build                       the format script of the disk layout, which disko's command runs, builds
registries   eval                        every registry entry that defines an option under `caisson` imports a module that declares it
toplevel     build                       the system closure of the NixOS configuration builds
```

A module of the NixOS configuration that needs more of the hardware or
the layout reads the configuration above it through its manifest:
`lib.caisson-core.evalManifest.nearest.caisson-facter` and
`lib.caisson-core.evalManifest.nearest.caisson-disko`. `topside
ancestors` lists them:

```console
$ topside ancestors nixosConfigurations.box-1
children.caisson-facter.box-1.children.caisson-disko.box-1.children.system.x86_64-linux.children.nixos.box-1  (nixos)
  ancestors, from the caisson top
    lib              ...
    flake-parts      ...
    caisson-facter   children.caisson-facter.box-1
    caisson-disko    children.caisson-facter.box-1.children.caisson-disko.box-1
    system           children.caisson-facter.box-1.children.caisson-disko.box-1.children.system.x86_64-linux
```

## Deploying with colmena

A colmena configuration declares the hardware configuration where the
caisson top declared it. The nearest NixOS configurations declared
inside the colmena configuration are its nodes, and `box-1`, declared
inside the layout, is a node. The example
[`examples/hardware-disks-colmena`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/hardware-disks-colmena)
adds the `colmena` input and changes two files. The configuration of
the caisson top:

```nix
{{#include ../../examples/hardware-disks-colmena/configs/flake-parts/homelab/default.nix}}
```

`configs/caisson-colmena/colmenaHive/default.nix`:

```nix
{{#include ../../examples/hardware-disks-colmena/configs/caisson-colmena/colmenaHive/default.nix}}
```

`colmena apply --on box-1` deploys the NixOS configuration, and
`deployment.targetHost` defaults to `box-1`.
