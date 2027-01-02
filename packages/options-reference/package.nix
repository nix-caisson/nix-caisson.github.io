# SPDX-License-Identifier: MIT
#
# The generated options reference. `nixosOptionsDoc` documents the
# options under `caisson` that the module classes of `caisson`, the
# caisson that this project pins, declare (options.nix).
# docs/reference/options.md includes the page from
# docs/reference/generated/options.md. The site package puts it there.
#
# The output has `options.md`, the page, `options.json`, the options
# as `nixosOptionsDoc` writes them with the declarations as source
# links, and `skipped.json`, the registry entries that options.nix
# leaves out. render.py writes each option as a level-3 heading whose
# id is the id mdBook gives a heading that shows the option's name,
# such as `caissondriftwarn` for `caisson.drift.warn`, followed by the
# description, the type, the default, the example, and a source link
# for each declaration. A declaration links to its file and line on
# GitHub, in the revision of `caisson`, or to its file alone when Nix
# gives the declaration no line.
{ closure-lib, ... }:
{
  lib,
  path,
  runCommand,
  python3,
  nixosOptionsDoc,
}:
let
  caisson = closure-lib.caisson.dependencies.caisson;
  library = caisson.lib;
  evaluated = import ./options.nix {
    inherit lib library;
    nixpkgs = path;
  };
  prefix = "${caisson}/";
  url =
    if caisson ? rev then
      "https://github.com/nix-caisson/caisson/blob/${caisson.rev}"
    else
      null;
  declarationOf =
    option: position:
    let
      file = lib.removePrefix prefix (toString position.file);
      line = if position.line == null then "" else ":${toString position.line}";
      anchor = if position.line == null then "" else "#L${toString position.line}";
    in
    if lib.hasPrefix prefix (toString position.file) then
      {
        name = "${file}${line}";
        url = if url == null then null else "${url}/${file}${anchor}";
      }
    else
      throw "options reference: the option `${option}` is declared in ${toString position.file}, outside the caisson source ${caisson}";
  documented = nixosOptionsDoc {
    inherit (evaluated) options;
    transformOptions =
      option:
      option
      // {
        declarations =
          map (declarationOf option.name)
            evaluated.positions.${option.name};
      };
    # The check `option-declarations` fails on an option with no
    # description or no type, and names it.
    warningsAreErrors = false;
  };
in
runCommand "nix-caisson-options-reference"
  {
    nativeBuildInputs = [ python3 ];
    skipped = builtins.toJSON evaluated.skipped;
    passAsFile = [ "skipped" ];
    passthru = {
      inherit evaluated;
      inherit (documented) optionsNix;
    };
  }
  ''
    mkdir -p "$out"
    cp ${documented.optionsJSON}/share/doc/nixos/options.json "$out/options.json"
    cp "$skippedPath" "$out/skipped.json"
    python3 -I ${./render.py} "$out/options.json" "$out/options.md"
  ''
