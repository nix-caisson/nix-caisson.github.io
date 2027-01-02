#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Evaluates the examples under examples/: those the guides include, and
# volatile-checks, the example of `mkVolatileCheck` in the library
# reference.
#
#   tests/examples/check.sh [<example>...]
#
# With no argument, the examples in the tables below are evaluated, and
# the arguments of the constructors of caisson are compared with the
# `# Inputs` of their doc comments.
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
# After the expressions of an example, topside reads it with the
# commands listed for it, which shows that its manifest is readable.
# Then it runs the commands whose output the docs include, the samples
# below, and compares what each printed with its file under
# tests/examples/topside/. With TOPSIDE_SAMPLES=update the script
# writes those files from the output instead. It also runs the commands
# of json_commands with `--json`, and requires each top-level key of
# the output in the section of docs/reference/topside.md for that
# command, or in its section "Global options" for `manifest` and
# `projects`. topside is the program
# the topside pin of tests/examples/flake.lock builds, or the program
# $TOPSIDE names. With EXAMPLES_TOPSIDE=skip the script runs no topside
# command and says so in its last line.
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
if [ -n "${TOPSIDE:-}" ]; then
  topside=("$TOPSIDE")
else
  topside=(nix run --no-write-lock-file "$(pin topside)" --)
fi
run_topside=${EXAMPLES_TOPSIDE:-run}
update_samples=${TOPSIDE_SAMPLES:-compare}

# The expressions each example is evaluated with, as attribute paths of
# the flake, one to a line, and the topside commands run on it, separated
# by `|`. An expression written
# `<path>==<json>` must evaluate to that JSON value, which holds a
# statement of the guide that includes the example. An expression
# written `<path>|<function>` is the function applied to the value at
# the path, as `nix eval --apply` applies it.
declare -A attrs commands
attrs[getting-started]="
  packages.x86_64-linux.default.drvPath
  packages.x86_64-linux.greet.name==\"greet\"
  checks.x86_64-linux.greeting.drvPath
  devShells.x86_64-linux.default.drvPath
"
commands[getting-started]="configuration tree|selection show|pkgset list"
attrs[nixos]="
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
  nixosConfigurations.laptop.config.networking.hostName==\"laptop\"
"
commands[nixos]="configuration tree"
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
commands[colmena]="configuration tree|export list|check list"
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
commands[modules]="configuration tree|selection show nixosConfigurations.laptop|selection show nixosConfigurations.laptop.laptop-installer|selection show nixosConfigurations.server-1"
attrs[projects/provider]="
  checks.x86_64-linux.registries.drvPath
"
commands[projects/provider]="configuration tree|selection show"
attrs[projects]="
  nixosConfigurations.laptop.config.users.motd==\"Welcome to laptop, managed by acme.\"
  nixosConfigurations.laptop.config.environment.systemPackages|ps: builtins.elem \"acme-status\" (map (p: p.name) ps)==true
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
"
commands[projects]="configuration tree|selection show nixosConfigurations.laptop|dependency list"
attrs[package-configs]="
  packages.x86_64-linux.status.name==\"homelab-status\"
  lib.caisson.nixpkgs.pkgSets.default.children.nixpkgs.x86_64-linux.value.homelab.tools.name==\"homelab-tools\"
"
commands[package-configs]="configuration tree|pkgset list"
attrs[hardware-disks]="
  nixosConfigurations.box-1.config.fileSystems./.device==\"/dev/disk/by-partlabel/disk-main-root\"
  nixosConfigurations.box-1.config.fileSystems./boot.fsType==\"vfat\"
  nixosConfigurations.box-1.config.hardware.facter.report.virtualisation==\"kvm\"
  nixosConfigurations.box-1.config.networking.hostName==\"box-1\"
  nixosConfigurations.box-1.config.system.build.toplevel.drvPath
  diskoConfigurations.box-1.disko.devices.disk.main.device==\"/dev/disk/by-id/nvme-EXAMPLE_SSD_0123456789\"
  checks.x86_64-linux.format.drvPath
"
commands[hardware-disks]="configuration tree|check list|ancestor list nixosConfigurations.box-1|dependency list|check build registries|manifest show nixosConfigurations.box-1"
attrs[hardware-disks-colmena]="
  colmenaHive.deploymentConfig.box-1.targetHost==\"box-1\"
  colmenaHive.toplevel.box-1.drvPath
  nixosConfigurations.box-1.config.fileSystems./.device==\"/dev/disk/by-partlabel/disk-main-root\"
"
commands[hardware-disks-colmena]="configuration tree"
commands[nixos-home-manager]="configuration tree|ancestor list nixosConfigurations.laptop.alice|selection show nixosConfigurations.laptop.alice"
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
commands[nested]="configuration tree|dependency list|ancestor list nixosConfigurations.laptop.alice"
attrs[git-hooks]="
  caisson.manifest.children.system.x86_64-linux.children.git-hooks.default.value.config.hooks.nixfmt.enable==true
  caisson.manifest.children.system.x86_64-linux.children.git-hooks.default.value.config.hooks.check-merge-conflicts.enable==true
  checks.x86_64-linux.git-hooks.drvPath
  devShells.x86_64-linux.default.drvPath
"
commands[git-hooks]="configuration tree|check list"
# A git-hooks configuration with no file is refused. The refusal fails
# the check of that configuration and no other output.
attrs[git-hooks-unregistered]="
  checks.x86_64-linux|builtins.attrNames==[\"default/git-hooks\",\"other/git-hooks\",\"registries\"]
  checks.x86_64-linux|c: (builtins.tryEval c.\"other/git-hooks\".drvPath).success==false
  checks.x86_64-linux.\"default/git-hooks\".drvPath
  devShells.x86_64-linux.default.drvPath
"
commands[git-hooks-unregistered]="configuration tree"
attrs[volatile-checks]="
  checks.x86_64-linux.mirror-answers.drvPath
  checks.x86_64-linux.mirror-answers.drvAttrs.outputHashMode==\"flat\"
  caisson.manifest.checkRecord.x86_64-linux.mirror-answers.category==\"online\"
  caisson.manifest.checkRecord.x86_64-linux.mirror-answers.volatile==true
"
commands[volatile-checks]="configuration tree|check list"
attrs[testing]="
  checks.x86_64-linux|builtins.attrNames==[\"default-package\",\"package\",\"registries\"]
  checks.x86_64-linux.package.drvPath
  packages.x86_64-linux.default.drvPath
"
commands[testing]="configuration tree|check list"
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
commands[nixops4]="configuration tree"

# The examples without flakes: the expressions are attribute paths of
# the value of their default.nix.
declare -A file_attrs
file_attrs[without-flakes]="
  nixosConfigurations.laptop.config.system.build.toplevel.drvPath
"
commands[without-flakes]="configuration tree|ecosystem list children.system.x86_64-linux.children.nixos.laptop"

# The samples of topside's output that the docs include, by the name of
# their file under tests/examples/topside/ less `.txt`: the example and
# the command, separated by `|`. A sample in samples_lines keeps the
# first lines of the output, as many as it gives.
declare -A samples samples_lines
samples[colmena-check-list]="colmena|check list"
samples[colmena-configuration-tree]="colmena|configuration tree"
samples[colmena-export-list]="colmena|export list"
samples[getting-started-configuration-tree]="getting-started|configuration tree"
samples[getting-started-package-show]="getting-started|package show pkgSets.default.children.nixpkgs.x86_64-linux hello"
samples[getting-started-selection-show]="getting-started|selection show"
samples[git-hooks-check-list]="git-hooks|check list"
samples[git-hooks-configuration-tree]="git-hooks|configuration tree"
samples[hardware-disks-ancestor-list]="hardware-disks|ancestor list nixosConfigurations.box-1"
samples[hardware-disks-check-list]="hardware-disks|check list"
samples[hardware-disks-configuration-tree]="hardware-disks|configuration tree"
samples[hardware-disks-dependency-list]="hardware-disks|dependency list"
samples[hardware-disks-manifest-show]="hardware-disks|manifest show nixosConfigurations.box-1"
samples[modules-selection-show-alice]="modules|selection show nixosConfigurations.laptop.alice"
samples[modules-selection-show-laptop]="modules|selection show nixosConfigurations.laptop"
samples[modules-selection-show-server-1]="modules|selection show nixosConfigurations.server-1"
samples[modules-tag-list]="modules|tag list"
samples[projects-dependency-list]="projects|dependency list"
samples[projects-selection-show-laptop]="projects|selection show nixosConfigurations.laptop"
samples_lines[hardware-disks-manifest-show]=14
samples[nested-ancestor-list]="nested|ancestor list nixosConfigurations.laptop.alice"
samples[nested-configuration-tree]="nested|configuration tree"
samples[nested-configuration-tree-laptop]="nested|configuration tree nixosConfigurations.laptop --paths"
samples[nested-configuration-tree-paths]="nested|configuration tree --paths"
samples[nested-dependency-list]="nested|dependency list"
samples[nested-ecosystem-list]="nested|ecosystem list nixosConfigurations.laptop"
samples[nested-history-show]="nested|history show nixosConfigurations.laptop --operation declaration"
samples[nested-namespace-show]="nested|namespace show nixosConfigurations.laptop"
samples_lines[nested-namespace-show]=3
samples[nested-option-list]="nested|option list nixosConfigurations.laptop networking.host"
samples[nested-option-show]="nested|option show nixosConfigurations.laptop networking.hostName"
samples[nested-value-show]="nested|value show nixosConfigurations.laptop config.networking.hostName"
samples[nixos-home-manager-configuration-tree]="nixos-home-manager|configuration tree"
samples[nixos-home-manager-configuration-tree-json]="nixos-home-manager|--json configuration tree"
samples[nixos-home-manager-profile-list]="nixos-home-manager|profile list nixosConfigurations.laptop.alice"
samples[package-configs-pkgset-list]="package-configs|pkgset list"
samples[modules-selection-show-installer]="modules|selection show nixosConfigurations.laptop.laptop-installer"
samples[without-flakes-configuration-tree]="without-flakes|configuration tree"

# The commands whose `--json` output the check compares with
# docs/reference/topside.md, by command: the example and the command
# with its arguments, separated by `|`. Each top-level key that
# `topside --json <command>` prints must stand, backquoted, in the
# section `### <command>` of the reference. `manifest` and `projects`
# may stand in the section "Global options" instead. `value show`
# prints the value it reads, and `dependency upgrade` writes the pin
# files, so neither is run here.
declare -A json_commands
json_commands["configuration tree"]="nested|configuration tree"
json_commands["manifest show"]="hardware-disks|manifest show nixosConfigurations.box-1"
json_commands["ancestor list"]="nested|ancestor list nixosConfigurations.laptop.alice"
json_commands["export list"]="colmena|export list"
json_commands["history show"]="nested|history show nixosConfigurations.laptop"
json_commands["selection show"]="modules|selection show nixosConfigurations.laptop"
json_commands["ecosystem list"]="nested|ecosystem list nixosConfigurations.laptop"
json_commands["tag list"]="modules|tag list"
json_commands["pkgset list"]="package-configs|pkgset list"
json_commands["namespace show"]="nested|namespace show nixosConfigurations.laptop"
json_commands["option list"]="nested|option list nixosConfigurations.laptop networking.host"
json_commands["option show"]="nested|option show nixosConfigurations.laptop networking.hostName"
json_commands["package show"]="getting-started|package show pkgSets.default.children.nixpkgs.x86_64-linux hello"
json_commands["profile list"]="nixos-home-manager|profile list nixosConfigurations.laptop.alice"
json_commands["check list"]="hardware-disks|check list"
json_commands["check build"]="hardware-disks|check build registries"
json_commands["dependency list"]="nested|dependency list"

# The lines of the section of docs/reference/topside.md headed
# `### <title>`, up to the next heading of level 3 or above.
reference_section() {
  awk -v heading="### $1" '
    $0 == heading { inside = 1; next }
    inside && /^###? / { exit }
    inside { print }
  ' "$root/docs/reference/topside.md"
}

# run_json_keys <example> <program>...: runs the program, which runs
# topside on the example, with `--json` and the command in each
# json_commands entry for the example, and requires each top-level key of
# the output in the command's section of the reference.
run_json_keys() {
  local example=$1 title spec command out key global section
  shift
  [ "$run_topside" = skip ] && return 0
  global=$(reference_section "Global options")
  mapfile -t titles < <(printf '%s\n' "${!json_commands[@]}" | sort)
  for title in "${titles[@]}"; do
    spec=${json_commands[$title]}
    [ "${spec%%|*}" = "$example" ] || continue
    command=${spec#*|}
    echo "== $example: topside --json $command (keys)"
    # shellcheck disable=SC2086
    if ! out=$("$@" --json $command | jq -r 'keys[]'); then
      failed+=("$example: keys of --json $command")
      continue
    fi
    section=$(reference_section "$title")
    if [ -z "$section" ]; then
      echo "docs/reference/topside.md has no section ### $title" >&2
      failed+=("$example: keys of --json $command")
      continue
    fi
    while IFS= read -r key; do
      if grep -qF "\`$key\`" <<<"$section"; then
        continue
      fi
      case "$key" in
      manifest | projects)
        grep -qF "\`$key\`" <<<"$global" && continue
        ;;
      esac
      echo "docs/reference/topside.md: the section ### $title does not name \`$key\`, which topside --json $title prints" >&2
      failed+=("$example: key $key of --json $command")
    done <<<"$out"
  done
}

# What changes from one checkout, pin, or caisson revision to the next
# is cut to `…` before a sample is written or compared: the directory of
# a flake example and its lastModified and narHash in a flake
# reference, the hashes of store paths, revisions, narHashes, and the
# line numbers of positions in the lib-overlays/ of caisson. A row
# without a revision loses the padding that kept it aligned with the
# full revisions.
normalize() {
  sed -E \
    -e 's#path:[^?" ]*/examples/([A-Za-z0-9/_-]+)\?lastModified=[0-9]+&narHash=[^ "]*#path:…/examples/\1?lastModified=…\&narHash=…#g' \
    -e 's#/nix/store/[0-9a-z]{32}-#/nix/store/…-#g' \
    -e 's#\b[0-9a-f]{40}\b#…#g' \
    -e 's#rev null +narHash null#rev null narHash null#g' \
    -e 's#rev [0-9a-f]{4,}…#rev …#g' \
    -e 's#sha256-[A-Za-z0-9+/=]+…?#sha256-…#g' \
    -e 's#(lib-overlays/[A-Za-z0-9_./-]+\.nix):[0-9]+(:[0-9]+)?#\1:…#g'
}

# run_samples <example> <program>...: runs the program, which runs
# topside on the example, with the command of each sample of the
# example, and compares the normalized output with the sample's file,
# or writes the file under TOPSIDE_SAMPLES=update.
run_samples() {
  local example=$1 name spec command out file errfile
  shift
  [ "$run_topside" = skip ] && return 0
  for name in $(printf '%s\n' "${!samples[@]}" | sort); do
    spec=${samples[$name]}
    [ "${spec%%|*}" = "$example" ] || continue
    command=${spec#*|}
    file=$root/tests/examples/topside/$name.txt
    echo "== $example: topside $command (sample $name)"
    errfile=$(mktemp)
    # shellcheck disable=SC2086
    if ! out=$("$@" $command 2>"$errfile"); then
      cat "$errfile" >&2
      rm -f "$errfile"
      failed+=("$example: sample $name")
      continue
    fi
    rm -f "$errfile"
    out=$(normalize <<<"$out")
    if [ -n "${samples_lines[$name]:-}" ]; then
      out=$(head -n "${samples_lines[$name]}" <<<"$out")
    fi
    if [ "$update_samples" = update ]; then
      mkdir -p "$(dirname "$file")"
      printf '%s\n' "$out" >"$file"
    elif ! diff -u "$file" <(printf '%s\n' "$out"); then
      echo "the output differs from $file; TOPSIDE_SAMPLES=update writes it" >&2
      failed+=("$example: sample $name")
    fi
  done
}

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
  local command
  command_list=()
  [ "$run_topside" = skip ] || IFS='|' read -ra command_list <<<"${commands[$example]:-}"
  for command in "${command_list[@]}"; do
    echo "== $example: topside $command"
    # shellcheck disable=SC2086
    if ! "${topside[@]}" --flake "path:$dir" "${overrides[@]}" $command >/dev/null; then
      failed+=("$example: topside $command")
    fi
  done
  run_samples "$example" "${topside[@]}" --flake "path:$dir" "${overrides[@]}"
  run_json_keys "$example" "${topside[@]}" --flake "path:$dir" "${overrides[@]}"
  [ -z "$tmp" ] || rm -rf "$tmp"
}

# topside on the example without flakes in the temporary directory
# $tmp, read as `--file ./default.nix` from that directory.
topside_in_tmp() {
  (cd "$tmp" && "${topside[@]}" --file ./default.nix "$@")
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
  local command
  command_list=()
  [ "$run_topside" = skip ] || IFS='|' read -ra command_list <<<"${commands[$example]:-}"
  for command in "${command_list[@]}"; do
    echo "== $example: topside $command"
    # shellcheck disable=SC2086
    if ! topside_in_tmp $command >/dev/null; then
      failed+=("$example: topside $command")
    fi
  done
  run_samples "$example" topside_in_tmp
  run_json_keys "$example" topside_in_tmp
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
# compared with the `# Inputs` of their doc comments
# (tests/constructor-inputs.py), in the library reference that the
# site generates from that caisson. Their arguments are read with
# `functionArgs`, which calls no constructor.
if [ $# -eq 0 ]; then
  echo "== constructor inputs"
  constructor_args=$(mktemp)
  if ! reference=$(nix build "${nix_flags[@]}" --no-link --print-out-paths \
    --override-input caisson "$caisson_ref" "$root#lib-reference") \
    || ! nix eval "${nix_flags[@]}" --impure --json --expr \
      "import $root/tests/constructor-args.nix (builtins.getFlake \"$caisson_ref\").lib" \
      >"$constructor_args" \
    || ! python3 -I "$root/tests/constructor-inputs.py" "$reference/entries.json" "$constructor_args"; then
    failed+=("constructor inputs")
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
