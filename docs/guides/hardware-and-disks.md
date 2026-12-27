# Hardware and disks

In this example, a flake describes the computer `box-1` with
these configurations:

1. the hardware of `box-1`, a caisson-facter configuration that reads
   the report `nixos-facter` wrote on the computer;
2. the disk layout of `box-1`, a caisson-disko configuration nested in
   the hardware configuration;
3. the NixOS configuration of `box-1`, nested in the disk layout and
   installed onto it.

The NixOS configuration gets its hardware settings from the
nixos-facter report and its file systems from the disk layout, so its
file sets neither. A disk layout can have more than one NixOS configuration
nested in it, and a hardware configuration can have more than one disk
layout.

The example is
[`examples/hardware-disks`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/hardware-disks),
and CI evaluates it against caisson's main branch. It is a flake, but
caisson works without flakes too:
[Without flakes](../getting-started.md#without-flakes) shows the same
`mkLib` call pinned with npins.

## The flake

```nix
{{#include ../../examples/hardware-disks/flake.nix}}
```

caisson-disko uses the `disko` input for the type of `disko.devices`
and to build the disko scripts. caisson-facter needs no input, because
the NixOS module that reads a nixos-facter report is part of nixpkgs.
[Checks, upgrades, and topside](checks-and-topside.md) describes the
`upgrades.disko` entry.

## The hardware

The project's
[caisson top](../getting-started.md#the-caisson-top-configsflake-partsmy-project),
`configs/flake-parts/homelab/default.nix`, declares the hardware
configuration `box-1`:

```nix
{{#include ../../examples/hardware-disks/configs/flake-parts/homelab/default.nix}}
```

`configs/caisson-facter/box-1/default.nix` points to the report and
declares the disk layout:

```nix
{{#include ../../examples/hardware-disks/configs/caisson-facter/box-1/default.nix}}
```

`facter.json` is the report that `nixos-facter` writes on the computer.
In this example it is the report from the nixos-facter test of
nixpkgs. caisson-facter refuses a report whose `version` it does not
know.

Each value in the report becomes the default of the option with the
same attribute path under `facter.report`. A module that defines a
value, such as `facter.report.uefi.supported = true;`, replaces that
value and keeps the rest of the report. A definition of a list
replaces the whole list.

caisson-facter passes the report on to the configurations nested in
the hardware configuration:

- The nearest NixOS configurations nested in the hardware
  configuration get the NixOS module `caisson-facter-hardware`. The
  module defines each value of `hardware.facter.report` from the
  report, with `mkDefault` priority.
- The nearest disk layouts nested in the hardware configuration get
  the caisson-disko module `caisson-facter-hardware`. The module sets
  `facter.report` of the disk layout to the report.

In a module, `lib.caisson-core.evalManifest` describes the
configuration that is being evaluated, such as its name and the
configurations it is nested in. In the file of the hardware
configuration, `lib.caisson-core.evalManifest.name` is the attribute
name of the hardware configuration: `box-1` for
`caisson.caisson-facter.configurations.box-1`. The disk
layout is declared under that attribute name too, so
`mkConfiguration { }` uses the disk layout registered as
`configs/caisson-disko/box-1`.

## The disk layout

```nix
{{#include ../../examples/hardware-disks/configs/caisson-disko/box-1/default.nix}}
```

`disko.devices` uses the format of disko for describing disks. The
NixOS configurations nested in the disk layout get the module
`caisson-disko-layout`, which defines `fileSystems`, `boot`, and
`swapDevices` from the disk layout. The flake publishes the disk
layout as `diskoConfigurations.box-1`, and the disko command formats
and mounts it:

```sh
sudo nix run github:nix-community/disko -- \
  --mode destroy,format,mount --flake .#box-1
```

## The NixOS configuration

```nix
{{#include ../../examples/hardware-disks/configs/nixos/box-1/default.nix}}
```

The file sets no `fileSystems` and no hardware options. The flake
publishes the NixOS configuration as `nixosConfigurations.box-1`, and
its `networking.hostName` is `box-1`:

```sh
nixos-install --flake .#box-1
```

`topside tree` shows the disk layout under the hardware configuration
and the NixOS configuration under the disk layout. `topside checks`
lists the checks that the disk layout and the NixOS configuration
declare. The hardware configuration declares no check, so caisson
gives it the check [`evaluation`](checks-and-topside.md#checks):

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
...   4 checks for x86_64-linux

name         category   needs   stages   description
evaluation   eval                        the configuration defines no option that does not exist, its assertions hold, and caisson refuses none of its arguments
format       build                       the format script of the disk layout, which disko's command runs, builds
registries   eval                        every registry entry can be read, and every registry entry that defines an option under `caisson` imports a module that declares it
toplevel     build                       the system closure of the NixOS configuration builds
```

A module of the NixOS configuration that needs more of the hardware
report or the disk layout reads the configurations above the NixOS
configuration through the manifest, the data caisson keeps about each
configuration:
`lib.caisson-core.evalManifest.nearest.caisson-facter` and
`lib.caisson-core.evalManifest.nearest.caisson-disko`.
`topside ancestors` lists the configurations above the NixOS
configuration:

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

To deploy `box-1` with colmena, nest the hardware configuration in a
colmena configuration instead of declaring it in the caisson top. The
nearest NixOS configurations nested in a colmena configuration are its
nodes. The NixOS configuration `box-1` is nested in the disk layout,
the disk layout is nested in the hardware configuration, and the NixOS
configuration is still a node.

The example
[`examples/hardware-disks-colmena`](https://github.com/nix-caisson/nix-caisson.github.io/tree/main/examples/hardware-disks-colmena)
adds the `colmena` input and changes these files. The caisson top,
`configs/flake-parts/homelab/default.nix`, declares the colmena
configuration:

```nix
{{#include ../../examples/hardware-disks-colmena/configs/flake-parts/homelab/default.nix}}
```

The colmena configuration,
`configs/caisson-colmena/colmenaHive/default.nix`, declares the
hardware configuration:

```nix
{{#include ../../examples/hardware-disks-colmena/configs/caisson-colmena/colmenaHive/default.nix}}
```

`colmena apply --on box-1` deploys the NixOS configuration.
`deployment.targetHost` defaults to `box-1`.
