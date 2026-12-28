#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Evaluates the examples under examples/, which the guides include.
#
#   tests/examples/check.sh [<example>...]
#
# With no argument, the examples in the tables below are evaluated, and
# the arguments of the constructors of caisson are compared with the
# signatures in docs/reference/lib.md.
#
# A flake example is evaluated with its inputs overridden by the pins
# of the same names in tests/examples/flake.lock, and caisson by
# CAISSON_REF, which defaults to the main branch of caisson. So the
# examples are checked against caisson as it is now, and against the
# upstreams the pin flake records. An example declares some of those
# inputs, and the script overrides the inputs its flake.nix names. The
# examples carry no flake.lock, so a reader who copies an example locks
# it on first use.
#
# The example without flakes pins its dependencies with npins. It is
# copied to a temporary directory, its caisson pin is moved to the head
# of the branch CAISSON_REF names (main when CAISSON_REF names none),
# and it is evaluated with `nix eval --file`.
#
# After the expressions of an example, topside reads it with the verbs
# listed for it, which shows that its manifest is readable. With
# EXAMPLES_TOPSIDE=skip the script runs no topside verb and says so in
# its last line.
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
lock=$root/tests/examples/flake.lock
caisson_ref=${CAISSON_REF:-github:nix-caisson/caisson}

pin() {
  jq -r --arg n "$1" '
    .nodes[.nodes.root.inputs[$n]].locked
    | if .type == "github" then "github:\(.owner)/\(.repo)/\(.rev)"
      else error("tests/examples/flake.lock: \($n) is not a github pin") end
  ' "$lock"
}

# The --override-input flags for the inputs a flake example declares.
# An input of an example that is another flake of the example, as
# <input>=<directory>. Its inputs are overridden as well, under
# <input>/<name>.
declare -A nested
nested[projects]="acme=provider"

# The example each variant starts from, by variant name. A variant is
# evaluated in a temporary copy of its example, with the files of
# tests/examples/variants/<variant>/ copied over it. A variant checks a
# case the guide describes, while the example the guide includes stays
# without that case.
declare -A variants
variants[git-hooks-unregistered]="git-hooks"

overrides_for() {
  local example=$1 dir=$2 name entry
  overrides=()
  add_overrides "" "$dir"
  for entry in ${nested[$example]:-}; do
    add_overrides "${entry%%=*}/" "$dir/${entry#*=}"
  done
}
add_overrides() {
  local prefix=$1 dir=$2 name
  overrides+=(--override-input "${prefix}caisson" "$caisson_ref")
  for name in nixpkgs nixpkgs-lib flake-parts home-manager colmena disko git-hooks \
    nixops4 nixops4-nixos; do
    if grep -qE "(^|[^a-z-])$name\.url" "$dir/flake.nix"; then
      overrides+=(--override-input "$prefix$name" "$(pin "$name")")
    fi
  done
}
topside=(nix run --no-write-lock-file "$(pin topside)" --)
run_topside=${EXAMPLES_TOPSIDE:-run}

# The expressions each example is evaluated with, as attribute paths of
# the flake, one to a line, and the topside verbs run on it. An expression written
# `<path>==<json>` must evaluate to that JSON value, which holds a
# statement of the guide that includes the example. An expression
# written `<path>|<function>` is the function applied to the value at
# the path, as `nix eval --apply` applies it.
declare -A attrs verbs
attrs[getting-started]="
  packages.x86_64-linux.default.drvPath
  checks.x86_64-linux.greeting.drvPath
  devShells.x86_64-linux.default.drvPath
"
verbs[getting-started]="tree|selections|pkgsets"
attrs[nixos]="
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
  nixosConfigurations.laptop.config.networking.hostName==\"laptop\"
"
verbs[nixos]="tree"
attrs[nixos-home-manager]="
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
  nixosConfigurations.laptop.config.systemd.services.home-manager-alice.serviceConfig.User==\"alice\"
  homeConfigurations.alice@laptop.activationPackage.drvPath
  homeConfigurations.alice@laptop.config.home.homeDirectory==\"/home/alice\"
"
attrs[colmena]="
  colmenaHive.toplevel.laptop.drvPath
  colmenaHive.toplevel.server-1.drvPath
  colmenaHive.deploymentConfig.server-1.targetHost==\"server-1.example.org\"
  colmenaHive.deploymentConfig.laptop.targetHost==\"laptop\"
  colmenaHive.deploymentConfig.laptop.allowLocalDeployment==true
  colmenaHive.deploymentConfig.server-1.tags==[\"servers\"]
  nixosConfigurations.laptop.config.systemd.services.home-manager-alice.serviceConfig.User==\"alice\"
  homeConfigurations.alice@laptop.activationPackage.drvPath
"
verbs[colmena]="tree|exports|checks"
attrs[modules]="
  nixosConfigurations.laptop.config.programs.firefox.enable==true
  nixosConfigurations.laptop-installer.config.programs.firefox.enable==true
  nixosConfigurations.laptop.config.services.restic.backups.home.repository==\"/var/backup/restic\"
  nixosConfigurations.laptop-installer.config.services.restic.backups=={}
  nixosConfigurations.laptop.config.time.timeZone==\"UTC\"
  nixosConfigurations.server-1.config.time.timeZone==null
  nixosConfigurations.server-1.config.programs.firefox.enable==false
  homeConfigurations.alice@laptop.config.programs.bash.enable==true
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
  homeConfigurations.alice@laptop.activationPackage.drvPath
"
verbs[modules]="tree|selections nixosConfigurations.laptop|selections nixosConfigurations.laptop.laptop-installer|selections nixosConfigurations.server-1"
attrs[aspects]="
  nixosConfigurations.laptop.config.programs.gamemode.enable==true
  homeConfigurations.alice@laptop.config.programs.mangohud.enable==true
  homeConfigurations.bob@laptop.config.programs.mangohud.enable==false
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
  homeConfigurations.alice@laptop.activationPackage.drvPath
"
verbs[aspects]="tree|selections nixosConfigurations.laptop|selections nixosConfigurations.laptop.alice|selections nixosConfigurations.laptop.bob"
attrs[projects/provider]="
  checks.x86_64-linux.registries.drvPath
"
verbs[projects/provider]="tree|selections"
attrs[projects]="
  nixosConfigurations.laptop.config.users.motd==\"Welcome to laptop, managed by acme.\"
  nixosConfigurations.laptop.config.environment.systemPackages|ps: builtins.elem \"acme-status\" (map (p: p.name) ps)==true
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
"
verbs[projects]="tree|selections nixosConfigurations.laptop|dependencies"
attrs[package-configs]="
  packages.x86_64-linux.status.name==\"homelab-status\"
  packages.x86_64-linux.tools.name==\"homelab-tools\"
"
verbs[package-configs]="tree|pkgsets"
attrs[hardware-disks]="
  nixosConfigurations.box-1.config.fileSystems./.device==\"/dev/disk/by-partlabel/disk-main-root\"
  nixosConfigurations.box-1.config.fileSystems./boot.fsType==\"vfat\"
  nixosConfigurations.box-1.config.hardware.facter.report.virtualisation==\"kvm\"
  nixosConfigurations.box-1.config.networking.hostName==\"box-1\"
  nixosConfigurations.box-1.config.system.build.toplevel.drvPath
  diskoConfigurations.box-1.disko.devices.disk.main.device==\"/dev/disk/by-id/nvme-EXAMPLE_SSD_0123456789\"
  checks.x86_64-linux.format.drvPath
"
verbs[hardware-disks]="tree|checks|ancestors nixosConfigurations.box-1|dependencies|check registries|record nixosConfigurations.box-1"
attrs[hardware-disks-colmena]="
  colmenaHive.deploymentConfig.box-1.targetHost==\"box-1\"
  colmenaHive.toplevel.box-1.drvPath
  nixosConfigurations.box-1.config.fileSystems./.device==\"/dev/disk/by-partlabel/disk-main-root\"
"
verbs[hardware-disks-colmena]="tree"
verbs[nixos-home-manager]="tree|ancestors nixosConfigurations.laptop.alice|selections nixosConfigurations.laptop.alice"
attrs[nested]="
  homeConfigurations.alice@laptop.config.programs.git.settings.user.name==\"Alice Liddell\"
  homeConfigurations.alice@laptop.config.home.homeDirectory==\"/home/alice\"
  homeConfigurations.alice@laptop.activationPackage.drvPath
  nixosConfigurations.laptop.config.environment.etc.alice-git-name.text==\"Alice Liddell\"
  nixosConfigurations.laptop.config.networking.hostName==\"laptop\"
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
  nixosConfigurations.server-1.config.system.build.toplevel.drvPath
  checks.x86_64-linux.treefmt.drvPath
  caisson.manifest.children.flake-parts.checks.shadowedDependencies.nixpkgs.pin.files.revisions==\"eval-data-dirs/flake-pins/dev-dependencies/flake.lock\"
"
verbs[nested]="tree|dependencies|ancestors nixosConfigurations.laptop.alice"
attrs[git-hooks]="
  caisson.manifest.children.system.x86_64-linux.children.git-hooks.default.value.config.hooks.nixfmt.enable==true
  caisson.manifest.children.system.x86_64-linux.children.git-hooks.default.value.config.hooks.check-merge-conflicts.enable==true
  checks.x86_64-linux.git-hooks.drvPath
  devShells.x86_64-linux.default.drvPath
"
verbs[git-hooks]="tree|checks"
# A git-hooks configuration with no file is refused. The refusal fails
# the check of that configuration and no other output.
attrs[git-hooks-unregistered]="
  checks.x86_64-linux|builtins.attrNames==[\"default/git-hooks\",\"other/git-hooks\",\"registries\"]
  checks.x86_64-linux|c: (builtins.tryEval c.\"other/git-hooks\".drvPath).success==false
  checks.x86_64-linux.\"default/git-hooks\".drvPath
  devShells.x86_64-linux.default.drvPath
"
verbs[git-hooks-unregistered]="tree"
attrs[volatile-checks]="
  checks.x86_64-linux.mirror-answers.drvPath
  checks.x86_64-linux.mirror-answers.drvAttrs.outputHashMode==\"flat\"
  caisson.manifest.checkRecord.x86_64-linux.mirror-answers.category==\"online\"
  caisson.manifest.checkRecord.x86_64-linux.mirror-answers.volatile==true
"
verbs[volatile-checks]="tree|checks"
attrs[testing]="
  checks.x86_64-linux.package.drvPath
  packages.x86_64-linux.default.drvPath
"
verbs[testing]="tree"
# NixOps4 evaluates the root when it deploys, so nothing in the
# deployment is evaluated at flake time. The expressions call the root
# as NixOps4 does. The last expression reads the toplevel that the
# nas-1 resource deploys, which is built with the `apply` module from
# nixops4-nixos.
attrs[nixops4]="
  nixops4._type==\"nixops4Component\"
  nixops4|r: builtins.attrNames (r.rootFunction { outputValues = { nas-1 = { }; }; resourceProviderSystem = \"x86_64-linux\"; }).members==[\"nas-1\"]
  nixops4|r: builtins.elemAt (r.rootFunction { outputValues = { nas-1 = { }; }; resourceProviderSystem = \"x86_64-linux\"; }).members.nas-1.resource.inputs.args 3
"
verbs[nixops4]="tree"

# The examples without flakes: the expressions are attribute paths of
# the value of their default.nix.
declare -A file_attrs
file_attrs[without-flakes]="
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
"
verbs[without-flakes]="tree|ecosystems children.system.x86_64-linux.children.nixos.laptop"

# Runs the command after the expression; for `<path>==<json>`, compares
# its output with the JSON value.
expect() {
  local attr=$1 out
  shift
  out=$("$@") || return 1
  if [[ $attr == *==* ]]; then
    if [ "$(jq -c . <<<"$out")" != "$(jq -c . <<<"${attr#*==}")" ]; then
      echo "expected ${attr#*==}, got $out" >&2
      return 1
    fi
  fi
}

nix_flags=(--no-write-lock-file --extra-experimental-features 'nix-command flakes')
failed=()

check_flake() {
  local example=$1 dir=$root/examples/$1 tmp=
  local attr
  if [ -n "${variants[$example]+set}" ]; then
    tmp=$(mktemp -d)
    cp -r "$root/examples/${variants[$example]}/." "$tmp"
    cp -r "$root/tests/examples/variants/$example/." "$tmp"
    dir=$tmp
  fi
  overrides_for "$example" "$dir"
  mapfile -t attr_list < <(sed 's/^ *//;/^$/d' <<<"${attrs[$example]:-}")
  for attr in "${attr_list[@]}"; do
    echo "== $example: $attr"
    local expr=${attr%%==*} apply=()
    if [[ $expr == *'|'* ]]; then
      apply=(--apply "${expr#*|}")
      expr=${expr%%|*}
    fi
    if ! expect "$attr" nix eval "${nix_flags[@]}" "${overrides[@]}" --json "path:$dir#$expr" "${apply[@]}"; then
      failed+=("$example: $attr")
    fi
  done
  local verb
  verb_list=()
  [ "$run_topside" = skip ] || IFS='|' read -ra verb_list <<<"${verbs[$example]:-}"
  for verb in "${verb_list[@]}"; do
    echo "== $example: topside $verb"
    # shellcheck disable=SC2086
    if ! "${topside[@]}" --flake "path:$dir" "${overrides[@]}" $verb >/dev/null; then
      failed+=("$example: topside $verb")
    fi
  done
  [ -z "$tmp" ] || rm -rf "$tmp"
}

check_file() {
  local example=$1 tmp
  tmp=$(mktemp -d)
  cp -r "$root/examples/$example/." "$tmp"
  # The caisson pin follows the branch CAISSON_REF names, main by default.
  local branch=main
  if [[ $caisson_ref =~ ^github:nix-caisson/caisson/(.+)$ ]]; then
    branch=${BASH_REMATCH[1]}
  fi
  echo "== $example: caisson pin on branch $branch"
  nix run "$(pin nixpkgs)#npins" -- -d "$tmp/npins" add github nix-caisson caisson -b "$branch" >/dev/null
  local attr
  mapfile -t attr_list < <(sed 's/^ *//;/^$/d' <<<"${file_attrs[$example]:-}")
  for attr in "${attr_list[@]}"; do
    echo "== $example: $attr"
    if ! expect "$attr" nix eval --json --file "$tmp/default.nix" "${attr%%==*}"; then
      failed+=("$example: $attr")
    fi
  done
  local verb
  verb_list=()
  [ "$run_topside" = skip ] || IFS='|' read -ra verb_list <<<"${verbs[$example]:-}"
  for verb in "${verb_list[@]}"; do
    echo "== $example: topside $verb"
    # shellcheck disable=SC2086
    if ! "${topside[@]}" --file "$tmp/default.nix" $verb >/dev/null; then
      failed+=("$example: topside $verb")
    fi
  done
  rm -rf "$tmp"
}

examples=("$@")
if [ ${#examples[@]} -eq 0 ]; then
  mapfile -t examples < <(printf '%s\n' "${!attrs[@]}" "${!file_attrs[@]}" | sort)
fi

for example in "${examples[@]}"; do
  if [ -n "${attrs[$example]+set}" ]; then
    check_flake "$example"
  elif [ -n "${file_attrs[$example]+set}" ]; then
    check_file "$example"
  else
    echo "tests/examples/check.sh: no example named $example" >&2
    exit 2
  fi
done

# With no argument, the constructors of every caisson integration are
# compared with the signatures of docs/reference/lib.md
# (tests/constructor-signatures.py). Their arguments are read with
# `functionArgs`, which calls no constructor.
if [ $# -eq 0 ]; then
  echo "== constructor signatures"
  constructor_args=$(mktemp)
  if ! nix eval "${nix_flags[@]}" --impure --json --expr \
    "import $root/tests/constructor-args.nix (builtins.getFlake \"$caisson_ref\").lib" \
    >"$constructor_args" \
    || ! python3 -I "$root/tests/constructor-signatures.py" "$root" "$constructor_args"; then
    failed+=("constructor signatures")
  fi
  rm -f "$constructor_args"
fi

if [ ${#failed[@]} -ne 0 ]; then
  printf 'failed: %s\n' "${failed[@]}" >&2
  exit 1
fi
if [ "$run_topside" = skip ]; then
  echo "the examples evaluated; topside read none of them (EXAMPLES_TOPSIDE=skip)"
else
  echo "the examples evaluated, and topside read them"
fi
