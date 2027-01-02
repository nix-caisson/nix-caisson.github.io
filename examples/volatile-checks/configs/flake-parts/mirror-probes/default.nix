{ ... }:
{ lib, ... }:
{
  caisson.checkCategories.online = {
    description = "A service answers.";
    volatile = true;
  };

  perSystem =
    { pkgs, ... }:
    {
      caisson.checks.mirror-answers = {
        category = "online";
        derivation = lib.caisson.mkVolatileCheck {
          inherit pkgs;
          name = "mirror-answers";
          program = pkgs.writeShellApplication {
            name = "mirror-answers";
            runtimeInputs = [ pkgs.curl ];
            text = ''
              curl --fail --silent \
                --cacert ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt \
                https://mirror.example.org/health
            '';
          };
        };
      };
    };
}
