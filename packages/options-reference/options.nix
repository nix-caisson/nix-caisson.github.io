# SPDX-License-Identifier: MIT
#
# The options under `caisson` that caisson declares, taken from one
# module evaluation for each module class, without any module of the
# upstream tool that the class belongs to.
#
# `library` is caisson's composed library. Each class with entries in
# its module registry, `library.caisson.modules.<class>`, is evaluated
# with `lib.evalModules` over the entries of the class. An entry whose
# evaluation throws while its imports are loaded is left out of the
# evaluation of its class and listed in `skipped`. Such an entry
# imports a module of an upstream tool from an ecosystem source that
# the library resolves none for. Every definition that no option of
# the evaluation declares, such as a definition of an upstream option,
# goes to a free-form option, so the evaluation imports no upstream
# module. The options of the package config class, `nixpkgsConfig`,
# come from the evaluation of a package config that the nixpkgs
# integration builds over `nixpkgs`, a nixpkgs source.
#
# Each integration whose configurations are declared under its name
# has the options
# `caisson.children.<name>`, `caisson.exported.<name>`, and
# `caisson.exportNote.<name>`. They are the same for every
# integration, so the reference shows them once, as the options of
# the integration `<integration>`, from the module that
# `childrenModuleFor` returns for that name. They link to the
# declarations of the first integration's options.
#
# The result has `options`, an attribute set of the options by name
# (`lib.showOption` of the option's path), `positions`, the
# declarations of each option and of each option of a submodule, by
# name, and `skipped`, the entries left out, each as
# `modules.<class>.<name>`. It fails when two evaluations declare an
# option of the same name in different places.
{
  lib,
  library,
  nixpkgs,
}:
let
  isOption = value: builtins.isAttrs value && (value._type or null) == "option";

  # The options under an attribute set of options, however deeply
  # nested. With
  # `deep`, the list also holds the options of each submodule, as
  # `lib.optionAttrSetToDocList` lists them.
  optionsUnder =
    deep: value:
    if isOption value then
      [ value ]
      ++ (
        if deep then optionsUnder deep (value.type.getSubOptions value.loc) else [ ]
      )
    else if builtins.isAttrs value then
      builtins.concatMap (optionsUnder deep) (builtins.attrValues value)
    else
      [ ];

  # Takes every definition that no option declares.
  receiver = {
    _file = "options-reference";
    config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw;
  };

  placeholder = library.caisson.integrations.childrenModuleFor [
    "<integration>"
  ];

  evaluate =
    class: modules:
    library.evalModules {
      class = if class == "generic" then null else class;
      specialArgs.lib = library;
      modules = modules ++ [
        placeholder
        receiver
      ];
    };

  # Whether evaluating an entry alone loads its imports without a
  # throw.
  loads =
    class: entry:
    (builtins.tryEval (builtins.attrNames (evaluate class [ entry ]).options))
    .success;

  registry = library.caisson.modules;

  classes = builtins.mapAttrs (
    class: entries:
    let
      names = builtins.attrNames entries;
      loaded = builtins.filter (name: loads class entries.${name}) names;
    in
    {
      skipped = map (name: "modules.${class}.${name}") (
        lib.subtractLists loaded names
      );
      options =
        (evaluate class (map (name: entries.${name}) loaded)).options.caisson or { };
    }
  ) registry;

  # A package config of the nixpkgs integration, evaluated over
  # `nixpkgs`.
  packageConfig =
    library.caisson.nixpkgs.mkConfiguration
      {
        ecosystemSrc = _: nixpkgs;
      }
      {
        name = "default";
        parent = library.caisson-core.libManifest;
      };

  evaluations =
    builtins.attrValues (builtins.mapAttrs (_: class: class.options) classes)
    ++ [ (packageConfig.value.options.caisson.type.getSubOptions [ "caisson" ]) ];

  # The integrations whose children options the placeholder stands
  # for.
  integrations = library.caisson.integrations.integrationsOfLib library;
  settings = [
    "children"
    "exported"
    "exportNote"
  ];
  replaced = lib.concatMap (
    name: map (setting: "caisson.${setting}.${name}") settings
  ) integrations;

  nameOf = option: lib.showOption option.loc;

  found = builtins.filter (option: !builtins.elem (nameOf option) replaced);

  foundIn = deep: found (builtins.concatMap (optionsUnder deep) evaluations);

  # The placeholder module is evaluated alone, so the module system
  # records no file that declares its options. The placeholder's options
  # take the declarations of the first integration's options, which
  # caisson's `core` module declares.
  declared = byName (builtins.concatMap (optionsUnder false) evaluations);
  placeholderPositions = builtins.listToAttrs (
    map (setting: {
      name = "caisson.${setting}.<integration>";
      value =
        declared."caisson.${setting}.${builtins.head integrations}".declarationPositions;
    }) settings
  );

  positionsOf =
    option:
    map (
      position: "${position.file}:${toString position.line}"
    ) option.declarationPositions;

  # One option for each name, from a list of options. It fails when
  # options of the same name have different declarations.
  byName =
    found:
    builtins.mapAttrs (
      name: declared:
      let
        first = builtins.head declared;
        differing = builtins.filter (
          option: positionsOf option != positionsOf first
        ) declared;
      in
      if differing != [ ] then
        throw "options reference: the option `${name}` is declared in ${builtins.concatStringsSep ", " (positionsOf first)} and in ${builtins.concatStringsSep ", " (positionsOf (builtins.head differing))}"
      else
        first
    ) (builtins.groupBy nameOf found);
in
{
  # The options, without the options of their submodules, which
  # `lib.optionAttrSetToDocList` lists from them.
  options = byName (foundIn false);
  # Each option's declarations, by name, as its
  # `declarationPositions`, including the options of submodules.
  positions =
    builtins.mapAttrs (_: option: option.declarationPositions) (
      byName (foundIn true)
    )
    // placeholderPositions;
  skipped = builtins.concatMap (class: class.skipped) (
    builtins.attrValues classes
  );
}
