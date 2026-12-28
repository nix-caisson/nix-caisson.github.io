{ ... }:
{
  overlay = final: prev: {
    homelab = (prev.homelab or { }) // {
      tools = final.buildEnv {
        name = "homelab-tools";
        paths = [
          final.curl
          final.jq
        ];
      };
    };
  };
}
