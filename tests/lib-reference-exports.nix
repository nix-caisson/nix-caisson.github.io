# SPDX-License-Identifier: MIT
#
# For each page in pages.nix and each namespace that its sources
# name: the namespace's functions in the evaluated library `library`,
# with the page's `handWritten`, `elsewhere`, and `libMdSection`
# entries for the namespace. tests/lib-reference-coverage.py compares the functions
# with the entries the page shows. A function is a value that
# `lib.isFunction` accepts: a lambda or a set with `__functor`.
{
  lib,
  library,
  pages,
}:
lib.mapAttrs (
  _: page:
  lib.genAttrs (lib.unique (map (source: source.path) page.sources)) (
    path:
    let
      namespace = lib.attrByPath (lib.drop 1 (lib.splitString "." path)) { } library;
    in
    {
      functions = builtins.filter (name: lib.isFunction namespace.${name}) (
        builtins.attrNames namespace
      );
      handWritten = page.handWritten.${path} or [ ];
      elsewhere = page.elsewhere.${path} or { };
      libMdSection = page.libMdSection.${path} or null;
    }
  )
) pages
