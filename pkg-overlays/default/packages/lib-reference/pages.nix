# SPDX-License-Identifier: MIT
#
# The library reference pages that nixdoc generates from doc
# comments, keyed by page name. A page named `<page>` is written to
# docs/reference/generated/<page>.md, and a page of the docs includes
# it from there.
#
# - `level` is the heading level of each entry on the page.
# - `sources` lists the files that can define the page's functions,
#   in the order the page shows them. Each source names the repository
#   that has the file, and the file path in that repository. Its
#   `path` is the attribute path of the namespace that the file can
#   define. A file that can define several namespaces is listed for
#   each of them. nixdoc finds the doc comments on bindings nested to
#   any depth in the file. The page keeps the comments whose attribute
#   path exists in the evaluated library. A source may list names in
#   `exclude`: the page shows no comment from the file under those
#   names. caisson-core's files are listed under `lib.caisson`, which
#   mirrors every caisson-core name. `lib.caisson.mkLib` is caisson's
#   shadow, so the lifecycle file of caisson-core excludes `mkLib`.
# - `handWritten` lists the functions that docs/reference/lib.md
#   documents, for each namespace on the page. A heading in the
#   namespace's lib.md section names each of these functions.
# - `elsewhere` maps, for each namespace on the page, a function that
#   another entry documents to the attribute path of that entry. The
#   entry points that `mkIntegration` builds for every integration are
#   documented once, in its entry.
# - `libMdSection` gives, for each namespace on the page, the
#   namespace's section heading in docs/reference/lib.md. No heading in
#   that section names a function that has a doc comment.
#
# Each other function in a namespace on a page has a doc comment.
let
  caisson = path: file: {
    repository = "caisson";
    file = "lib-overlays/${file}";
    inherit path;
  };
  core = path: file: {
    repository = "caisson-core";
    inherit file path;
  };

  # Each integration, with the files of its declaration and the
  # heading of its section in lib.md.
  integrations = {
    structural = {
      files = [ "default.nix" ];
      class = "module class `structural`";
    };
    flake-parts = {
      files = [ "default.nix" ];
      class = "module class `flake`";
    };
    nixos = {
      files = [
        "default.nix"
        "compose.nix"
      ];
      class = "module class `nixos`";
    };
    nixos-minimal = {
      files = [ "default.nix" ];
      class = "module class `nixos`, owned by `caisson.nixos`";
    };
    nix-darwin = {
      files = [ "default.nix" ];
      class = "module class `darwin`";
    };
    home-manager = {
      files = [ "default.nix" ];
      class = "module class `homeManager`";
    };
    hjem = {
      files = [ "default.nix" ];
      class = "module class `hjem`";
    };
    home-manager-minimal = {
      files = [ "default.nix" ];
      class = "module class `homeManager`, owned by `caisson.home-manager`";
    };
    nixpkgs = {
      files = [
        "default.nix"
        "trace.nix"
      ];
      class = "module class `nixpkgsConfig`";
    };
    caisson-colmena = {
      files = [ "default.nix" ];
      class = "module class `caisson-colmena`";
    };
    colmena = {
      files = [ "default.nix" ];
      class = "module class `colmena`";
    };
    caisson-nixops4-composite = {
      files = [ "default.nix" ];
      class = "module class `caisson-nixops4-composite`";
    };
    caisson-nixops4-resource = {
      files = [ "default.nix" ];
      class = "module class `caisson-nixops4-resource`";
    };
    nixops4 = {
      files = [ "default.nix" ];
      class = "module class `nixops4Component`";
    };
    caisson-disko = {
      files = [ "default.nix" ];
      class = "module class `caisson-disko`";
    };
    disko = {
      files = [ "default.nix" ];
      class = "module class `disko`";
    };
    caisson-facter = {
      files = [ "default.nix" ];
      class = "module class `caisson-facter`";
    };
    caisson-microvm = {
      files = [ "default.nix" ];
      class = "module class `caisson-microvm`";
    };
    microvm = {
      files = [ "default.nix" ];
      class = "module class `nixos`, owned by `caisson.nixos`";
    };
    nixos-test = {
      files = [ "default.nix" ];
      class = "module class `nixosTest`";
    };
    nix-unit = {
      files = [
        "default.nix"
        "sandbox.nix"
      ];
      class = "module class `nixUnit`";
    };
    terranix = {
      files = [ "default.nix" ];
      class = "module class `terranix`";
    };
    treefmt-nix = {
      files = [ "default.nix" ];
      class = "module class `treefmt`";
    };
    nvf = {
      files = [ "default.nix" ];
      class = "module class `nvf`";
    };
    nixvim = {
      files = [ "default.nix" ];
      class = "module class `nixvim`";
    };
    nemacs = {
      files = [ "default.nix" ];
      class = "module class `nemacs`";
    };
    nix-topology = {
      files = [ "default.nix" ];
      class = "module class `topology`";
    };
    kubenix = {
      files = [ "default.nix" ];
      class = "module class `kubenix`";
    };
    nixidy = {
      files = [ "default.nix" ];
      class = "module class `nixidy`";
    };
    system-manager = {
      files = [ "default.nix" ];
      class = "module class `systemManager`";
    };
  };

  # The page of an integration's namespace. lib.md includes it at the
  # end of the integration's section, so its entries are level-4
  # headings.
  integrationPage =
    name: integration:
    let
      path = "lib.caisson.${name}";
    in
    {
      level = 4;
      sources = map (file: caisson path "${name}/${file}") integration.files;
      handWritten = { };
      elsewhere.${path} = {
        mkConfigurations = "lib.caisson.integrations.mkIntegration";
        mkTopConfiguration = "lib.caisson.integrations.mkIntegration";
        mkModule = "lib.caisson.integrations.mkIntegration";
      };
      libMdSection.${path} = "### `caisson.${name}` (${integration.class})";
    };
in
{
  lib-caisson = {
    level = 2;
    sources = [
      (
        core "lib.caisson" "lib-overlays/lifecycle/default.nix"
        // {
          exclude = [ "mkLib" ];
        }
      )
      (core "lib.caisson" "lib-overlays/readers/default.nix")
      (core "lib.caisson" "lib/default.nix")
      (core "lib.caisson" "lib-overlays/compose/default.nix")
      (core "lib.caisson" "lib-overlays/resolve/default.nix")
      (core "lib.caisson" "lib-overlays/resolve/resolve.nix")
      (core "lib.caisson" "lib-overlays/resolve/source-names.nix")
      (caisson "lib.caisson" "framework/default.nix")
      (caisson "lib.caisson.pins" "framework/pins/default.nix")
      (caisson "lib.caisson.pins" "framework/pins/flake-lock.nix")
      (caisson "lib.caisson.pins" "framework/pins/npins.nix")
      (caisson "lib.caisson.roots" "framework/roots.nix")
      (caisson "lib.caisson" "tooling/default.nix")
      (caisson "lib.caisson.eval-weight" "tooling/eval-weight/default.nix")
      (core "lib.caisson.lists" "lib-overlays/lists/default.nix")
      (core "lib.caisson.attrsets" "lib-overlays/attrsets/default.nix")
      (core "lib.caisson.strings" "lib-overlays/strings/default.nix")
      (core "lib.caisson.functions" "lib-overlays/functions/default.nix")
    ];
    handWritten = {
      "lib.caisson" = [
        "callConsumerFlake"
        "callFlake"
        "conventions"
        "mkLib"
        "realizeInputs"
      ];
    };
    elsewhere = { };
    libMdSection = {
      "lib.caisson" = "## The caisson namespace";
    };
  };

  lib-caisson-integrations = {
    level = 2;
    sources = map (caisson "lib.caisson.integrations") [
      "integrations/evaluator-args.nix"
      "integrations/ecosystem-sources.nix"
      "integrations/activation.nix"
      "integrations/check-ecosystem-src.nix"
      "integrations/checks.nix"
      "integrations/default.nix"
      "integrations/dependency-record.nix"
      "integrations/display.nix"
      "integrations/integration.nix"
      "integrations/module-configuration.nix"
      "integrations/pkg-sets.nix"
      "integrations/publication.nix"
      "integrations/record.nix"
      "integrations/refusals.nix"
      "integrations/registries-check.nix"
      "integrations/selection.nix"
    ];
    handWritten = {
      "lib.caisson.integrations" = [
        "ecosystemUnit"
        "frameworkModules"
        "inEcosystem"
        "mkModuleConfiguration"
        "moduleImportsOf"
        "selectionAccountOf"
      ];
    };
    elsewhere = { };
    libMdSection = {
      "lib.caisson.integrations" = "### `integrations`";
    };
  };
}
// builtins.listToAttrs (
  map (name: {
    name = "lib-caisson-${name}";
    value = integrationPage name integrations.${name};
  }) (builtins.attrNames integrations)
)
