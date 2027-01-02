# SPDX-License-Identifier: MIT
#
# The nixdoc manifest for the pages in pages.nix, and the filter that
# keeps the extracted entries whose attribute path exists. `library`
# is the evaluated library: the `lib` whose attribute paths the pages
# name.
{ lib }:
let
  # The names that lead from `lib` to an attribute path, such as
  # `[ "a" "b" ]` for "lib.a.b".
  pathOf = attrPath: lib.drop 1 (lib.splitString "." attrPath);

  # The names of the attribute set at `attrPath` in `library`, or
  # the empty list when there is none.
  namesAt =
    library: attrPath:
    let
      value = lib.attrByPath (pathOf attrPath) null library;
    in
    if builtins.isAttrs value then builtins.attrNames value else [ ];
in
{
  # The manifest for nixdoc's export mode. Each source is a page file,
  # listed under the attribute path of a namespace that the file can
  # define. Each source uses `deep` mode, so nixdoc finds a doc
  # comment on a binding nested to any depth in the file. nixdoc
  # requires an `include` list in `deep` mode. A file's list has every
  # name in every namespace that the file is listed under. So a
  # binding in the file that one of those namespaces has is extracted
  # under each of them. The list leaves out the names in the source's
  # `exclude`. A source with an empty list is left out, since nixdoc
  # refuses an empty list.
  manifestOf =
    library: pages:
    let
      sources = lib.concatMap (page: page.sources) (lib.attrValues pages);
      fileOf = source: "${source.repository}/${source.file}";
      byFile = lib.groupBy fileOf sources;
      includeOf =
        source:
        lib.subtractLists (source.exclude or [ ]) (
          lib.unique (
            lib.concatMap (listed: namesAt library listed.path) byFile.${fileOf source}
          )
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

  # For each attribute path that an entry extracted with `manifest`
  # can have, whether `library` has the path. For the path
  # "lib.a.b.c", the value is what `library ? a.b.c` answers. An entry
  # is kept when its path exists.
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
