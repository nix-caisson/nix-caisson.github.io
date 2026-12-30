# SPDX-License-Identifier: MIT
#
# For each file that a page of pages.nix lists, the names of the file
# that the composed library `lib` exports under the prefix of the
# page. tests/lib-reference-coverage.py compares them with the names
# that nixdoc finds documented in the file.
#
# A file of `lib-overlays/integrations/` is a function of
# `{ final, closure-lib, h }` that returns an attribute set of
# functions, and the names of that set do not depend on the
# arguments. So the file is applied to empty attribute sets for its
# arguments, and only the names of the result are read.
{
  lib,
  caisson,
  pages,
}:
lib.concatLists (
  lib.mapAttrsToList (
    _: page:
    let
      path = lib.drop 1 (lib.splitString "." page.prefix);
      namespace = lib.attrByPath path { } lib;
    in
    map (
      file:
      let
        function = import "${caisson}/${file}";
        empty = builtins.mapAttrs (_: _: { }) (lib.functionArgs function);
        defined = builtins.attrNames (function empty);
      in
      {
        inherit file;
        inherit (page) prefix handWritten;
        exported = builtins.filter (name: namespace ? ${name}) defined;
      }
    ) page.files
  ) pages
)
