{ ... }:
{
  overlay = final: prev: {
    acme = (prev.acme or { }) // {
      status = final.writeShellScriptBin "acme-status" ''
        echo "acme: $(hostname) is up"
      '';
    };
  };
}
