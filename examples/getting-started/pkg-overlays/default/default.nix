{ closure-lib, ... }:
{
  overlay = final: prev: {
    my-project = (prev.my-project or { }) // {
      greet =
        let
          greeting = closure-lib.my-project.greeting "world";
        in
        final.writeShellScriptBin "greet" ''
          echo ${final.lib.escapeShellArg greeting}
        '';
    };
  };
}
