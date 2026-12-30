{ closure-lib, ... }:
{
  lib,
  writeShellScriptBin,
}:
writeShellScriptBin "greet" ''
  echo ${lib.escapeShellArg (closure-lib.my-project.greeting "world")}
''
