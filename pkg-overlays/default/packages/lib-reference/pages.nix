# SPDX-License-Identifier: MIT
#
# The pages of the library reference that nixdoc generates from the
# doc comments in caisson, by page name. `prefix` is the attribute
# path of the library that holds the functions of the page, and
# `files` lists the files of caisson that define them, in the order
# the page shows them. nixdoc documents each binding of the top-level
# attribute set of a file that has a `/** */` doc comment.
# `handWritten` lists the functions of those files that
# docs/reference/lib.md documents, which have no doc comment.
{
  lib-caisson-integrations = {
    prefix = "lib.caisson.integrations";
    files = [
      "lib-overlays/integrations/evaluator-args.nix"
      "lib-overlays/integrations/ecosystem-sources.nix"
    ];
    handWritten = [
      "ecosystemAccountOf"
      "ecosystemUnit"
      "inEcosystem"
    ];
  };
}
