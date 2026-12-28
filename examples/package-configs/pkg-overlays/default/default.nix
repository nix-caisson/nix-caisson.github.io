{ ... }:
{
  overlay = final: prev: {
    homelab = (prev.homelab or { }) // {
      status = final.writeShellScriptBin "homelab-status" ''
        echo "homelab: $(hostname) is up"
      '';
    };
  };
}
