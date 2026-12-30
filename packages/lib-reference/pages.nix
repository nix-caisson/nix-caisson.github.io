# SPDX-License-Identifier: MIT
#
# The library reference pages that nixdoc generates from doc
# comments, keyed by page name.
#
# - `sources` lists the files that can define the page's functions,
#   in the order the page shows them. Each source names the repository
#   that has the file, and the file path in that repository. Its
#   `path` is the attribute path of the namespace that the file can
#   define. A file that can define several namespaces is listed for
#   each of them. nixdoc finds the doc comments on bindings nested to
#   any depth in the file. The page keeps the comments whose attribute
#   path exists in the evaluated library.
# - `handWritten` lists the functions that docs/reference/lib.md
#   documents, for each namespace on the page. A heading in the
#   namespace's lib.md section names each of these functions. Each
#   other function in the namespace has a doc comment.
# - `libMdSection` gives, for each namespace on the page, the
#   namespace's section heading in docs/reference/lib.md. No heading in
#   that section names a function that has a doc comment.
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
