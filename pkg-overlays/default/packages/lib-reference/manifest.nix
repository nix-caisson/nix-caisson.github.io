# SPDX-License-Identifier: MIT
#
# The nixdoc manifest of the pages of pages.nix, and the existence
# filter of the entries that nixdoc extracts with it. `library` is the
# evaluated library, the `lib` whose attribute paths the pages name.
{ lib }:
let
  # The names that lead from `lib` to an attribute path, such as
  # `[ "a" "b" ]` for "lib.a.b".
  pathOf = attrPath: lib.drop 1 (lib.splitString "." attrPath);

  # The names of the attribute set at `attrPath` in `library`, or
  # the empty list where there is none.
  namesAt =
    library: attrPath:
    let
      value = lib.attrByPath (pathOf attrPath) null library;
    in
    if builtins.isAttrs value then builtins.attrNames value else [ ];
in
{
  # The manifest of nixdoc's export mode. Each source is a file of a
  # page under the attribute path of one namespace it can define, in
  # `deep` mode, so nixdoc finds a doc comment on a binding at any
  # depth of the file. nixdoc requires an `include` list in `deep`
  # mode. A file's list is every name of every namespace it is listed
  # under, so a binding of the file that one of those namespaces has
  # is extracted under each of them. A source whose list is empty is
  # left out, since nixdoc refuses an empty list.
  manifestOf =
    library: pages:
    let
      sources = lib.concatMap (page: page.sources) (lib.attrValues pages);
      fileOf = source: "${source.repository}/${source.file}";
      byFile = lib.groupBy fileOf sources;
      includeOf =
        source:
        lib.unique (
          lib.concatMap (listed: namesAt library listed.path) byFile.${fileOf source}
        );
      item = source: {
        inherit (source) path;
        file = fileOf source;
        mode = "deep";
        include = includeOf source;
      };
    in
    {
      version = 1;
      sources = builtins.filter (item: item.include != [ ]) (map item sources);
    };

  # The existence filter: for each attribute path that an entry
  # extracted with `manifest` can have, whether `library` has it, as
  # `library ? a.b.c` answers for the path "lib.a.b.c". An entry is
  # kept when its path exists.
  existingOf =
    library: manifest:
    builtins.listToAttrs (
      lib.concatMap (
        source:
        map (name: {
          name = "${source.path}.${name}";
          value = lib.hasAttrByPath (pathOf source.path ++ [ name ]) library;
        }) source.include
      ) manifest.sources
    );
}
