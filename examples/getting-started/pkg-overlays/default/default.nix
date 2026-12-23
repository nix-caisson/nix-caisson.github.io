{ closure-lib, ... }:
{
  overlay = final: prev: {
    my-project = (prev.my-project or { }) // {
      greet = final.writeShellScriptBin "greet" ''
        echo ${final.lib.escapeShellArg (closure-lib.my-project.greeting "world")}
      '';
    };
  };
}
