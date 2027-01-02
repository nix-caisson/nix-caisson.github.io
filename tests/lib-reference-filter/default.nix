# SPDX-License-Identifier: MIT
#
# The fixture for the `lib-reference-filter` check. Its library has
# the namespaces `alpha` and `beta`, both built from
# fixture/integration.nix. `alpha` has `mkTop`, and `beta` does not.
# The library also has `delta`, which has `mkTop`. Its page lists the
# file under `alpha`, `beta`, `gamma`, and `delta`, and the source
# under `delta` excludes `mkTop`. The library lacks the `gamma`
# namespace.
let
  integration = import ./fixture/integration.nix;
  source = path: {
    repository = "fixture";
    file = "integration.nix";
    inherit path;
  };
in
{
  library.fixture = {
    alpha = integration { top = true; };
    beta = integration { top = false; };
    delta = integration { top = true; };
  };
  pages.fixture = {
    level = 2;
    sources =
      map source [
        "lib.fixture.alpha"
        "lib.fixture.beta"
        "lib.fixture.gamma"
      ]
      ++ [
        (
          source "lib.fixture.delta"
          // {
            exclude = [ "mkTop" ];
          }
        )
      ];
    handWritten = { };
    elsewhere = { };
    libMdSection = { };
  };
  repositories.fixture = {
    src = ./fixture;
    url = null;
  };
}
