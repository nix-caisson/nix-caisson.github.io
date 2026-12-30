# SPDX-License-Identifier: MIT
#
# A file that defines two fixture library namespaces, as
# integration.nix in caisson defines each integration's namespace.
# Each namespace that the file builds has `mkShared`. Only a namespace
# built with `top` has `mkTop`.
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
