# SPDX-License-Identifier: MIT
#
# The pages of the library reference that nixdoc generates from doc
# comments, by page name.
#
# - `sources` lists, in the order the page shows them, the files that
#   can define the functions of the page. Each source names the
#   repository the file is in, the path of the file in it, and `path`,
#   the attribute path of the namespace the file can define. A file
#   that can define several namespaces is listed once for each of
#   them. nixdoc finds the doc comments on bindings at any depth of the
#   file, and the page keeps those whose attribute path exists in the
#   evaluated library.
# - `handWritten` lists, for each namespace of the page, the functions
#   that docs/reference/lib.md documents. A heading of the namespace's
#   section in lib.md names each of them. Each other function of the
#   namespace has a doc comment.
# - `libMdSection` gives, for each namespace of the page, the heading
#   of its section in docs/reference/lib.md. No heading in that section
#   names a function that has a doc comment.
let
  integrations = file: {
    repository = "caisson";
    file = "lib-overlays/integrations/${file}";
    path = "lib.caisson.integrations";
  };
in
{
  lib-caisson-integrations = {
    sources = map integrations [
      "evaluator-args.nix"
      "ecosystem-sources.nix"
      "activation.nix"
      "check-ecosystem-src.nix"
      "checks.nix"
      "default.nix"
      "dependency-record.nix"
      "display.nix"
      "integration.nix"
      "module-configuration.nix"
      "pkg-sets.nix"
      "publication.nix"
      "record.nix"
      "refusals.nix"
      "registries-check.nix"
      "selection.nix"
    ];
    handWritten = {
      "lib.caisson.integrations" = [
        "activatedApartOf"
        "activatedByOf"
        "activatingAncestorOf"
        "belongsHere"
        "caissonModule"
        "checkCategoryRecordOf"
        "checkDeclarationsOf"
        "checkNodesOf"
        "checkRecordOf"
        "checkedAncestorsOf"
        "checksMarkerOf"
        "checksOf"
        "checksOutputOf"
        "childrenModuleFor"
        "childrenOf"
        "classOfModule"
        "configModuleOf"
        "configurationsOf"
        "coreModules"
        "declarationEventsOf"
        "defaultModuleImports"
        "deferOptionCheck"
        "deferOptionCheckBeside"
        "deferOptionCheckFollowing"
        "deferOptionCheckOf"
        "definitionCodeOf"
        "definitionFileOf"
        "definitionPositionOf"
        "displayName"
        "driftCheckOf"
        "ecosystemAccountOf"
        "ecosystemUnit"
        "entriesOf"
        "exportedSelectionOf"
        "exportsOf"
        "findsModuleByName"
        "frameworkModules"
        "inEcosystem"
        "inlineModuleFile"
        "integrationsDeclaringIn"
        "integrationsIn"
        "integrationsOfLib"
        "isCaissonTop"
        "isRefusalModule"
        "markerFileName"
        "markerOf"
        "mkAltIntegration"
        "mkIntegration"
        "mkModuleConfiguration"
        "moduleImportsOf"
        "moduleOverPkgSetPlaceholder"
        "modulesOverPkgSetPlaceholder"
        "named"
        "namedByPath"
        "namespacesOf"
        "nearestOf"
        "pkgSetAccountOf"
        "pkgSetOf"
        "pkgSetPlaceholderWithLib"
        "pkgSetsForSystem"
        "pkgsArgumentModule"
        "positionAt"
        "positionOf"
        "profileClashAssertionOf"
        "profileFontDirsOf"
        "profileFontsConfOf"
        "profileOf"
        "profileTopValue"
        "profilesActivatedBy"
        "profilesSetBySystemConfiguration"
        "projectOfFile"
        "publicationOf"
        "publish"
        "raiseRefusal"
        "recordOf"
        "refusalModule"
        "refusalModuleRaising"
        "rootChecksOf"
        "safeName"
        "select"
        "selectionAccountOf"
        "showCode"
        "showDefinitionFile"
        "showNamePath"
        "showPath"
        "standaloneActivationOf"
        "topValue"
        "typeOfFinalized"
        "typesOf"
      ];
    };
    libMdSection = {
      "lib.caisson.integrations" = "### `integrations`";
    };
  };
}
