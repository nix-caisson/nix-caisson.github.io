# SPDX-License-Identifier: MIT
#
# A file that defines two namespaces of the fixture library, as
# integration.nix in caisson defines each integration's namespace.
# Every namespace it builds has `mkShared`, and only a namespace built
# with `top` has `mkTop`.
{ top }:
let
  /**
    A helper that no namespace has.
  */
  privateHelper = x: x;
in
{
  /**
    A function that every namespace the file builds has.
  */
  mkShared = privateHelper;
}
// (
  if top then
    {
      /**
        A function that only a namespace built with `top` has.
      */
      mkTop = x: x;
    }
  else
    { }
)
