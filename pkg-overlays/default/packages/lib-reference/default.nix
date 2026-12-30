# SPDX-License-Identifier: MIT
#
# The generated pages of the library reference, from the doc comments
# of the caisson that this project pins, `caisson`. The pages under
# docs/reference/ include them from docs/reference/generated/, where
# the site package puts them.
{
  callPackage,
  caisson,
}:
callPackage ./generate.nix {
  pages = import ./pages.nix;
  library = caisson.lib;
  repositories.caisson = {
    src = caisson;
    url =
      if caisson ? rev then
        "https://github.com/nix-caisson/caisson/blob/${caisson.rev}"
      else
        null;
  };
}
