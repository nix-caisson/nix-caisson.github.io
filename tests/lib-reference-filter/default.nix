# SPDX-License-Identifier: MIT
#
# The fixture for the `lib-reference-filter` check. Its library has
# the namespaces `alpha` and `beta`, both built from
# fixture/integration.nix. `alpha` has `mkTop`, and `beta` does not.
# Its page lists the file under `alpha`, `beta`, and `gamma`. The
# library lacks the `gamma` namespace.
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
  };
  pages.fixture = {
    sources = map source [
      "lib.fixture.alpha"
      "lib.fixture.beta"
      "lib.fixture.gamma"
    ];
    handWritten = { };
    libMdSection = { };
  };
  repositories.fixture = {
    src = ./fixture;
    url = null;
  };
}
