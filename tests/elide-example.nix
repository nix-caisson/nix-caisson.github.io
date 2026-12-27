# SPDX-License-Identifier: MIT
#
# The second example of `elide` in docs/reference/lib.md: the paths it
# passes and the segments it shows `elide` returning. The check
# `elide-example` evaluates `elide` of the caisson of the checks on
# `paths` and compares the result with `expected`.
# tests/elide-example.py checks that lib.md shows the same paths and
# result.
let
  segment = type: name: { inherit type name; };
  nixos = segment "nixos";
  structural = segment "structural";
in
{
  paths = [
    [
      (nixos "a")
      (nixos "h")
    ]
    [
      (structural "a")
      (nixos "h")
    ]
    [
      (structural "nixos")
      (structural "a")
      (nixos "h")
    ]
    [
      (structural "nixos")
      (structural "b")
      (nixos "h")
    ]
    [
      (structural "c")
      (nixos "h")
    ]
  ];
  expected = [
    [
      "nixos/a"
      "h"
    ]
    [
      "structural/a"
      "h"
    ]
    [
      "structural/nixos"
      "a"
      "h"
    ]
    [
      "structural/nixos"
      "b"
      "h"
    ]
    [
      "c"
      "h"
    ]
  ];
}
