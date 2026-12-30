# SPDX-License-Identifier: MIT
#
# The fixture of the `lib-reference-filter` check: a library whose
# namespaces `alpha` and `beta` are both built from
# fixture/integration.nix, `alpha` with `mkTop` and `beta` without
# it, and a page that lists the file under `alpha`, `beta`, and
# `gamma`, a namespace the library lacks.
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
