# SPDX-License-Identifier: MIT
#
# Each entry holds an example from the doc comment of `elide`, which
# docs/reference/lib-caisson.md shows, other than the first. Its
# `paths` are the paths the example passes. Its `expected` holds the
# segments the example shows `elide` returning. The check
# `elide-example` evaluates `elide`, from the caisson that the checks
# use, on the `paths` of each entry. It compares the result with
# `expected`. tests/elide-example.py checks that lib-caisson.md shows
# the same paths and results.
let
  segment = type: name: { inherit type name; };
  nixos = segment "nixos";
  structural = segment "structural";
  check = segment "check";
in
[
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
  {
    paths = [
      [
        (nixos "laptop")
        (check "toplevel")
      ]
      [
        (nixos "laptop")
        (nixos "installer")
        (check "toplevel")
      ]
      [ (nixos "laptop") ]
      [
        (nixos "laptop")
        (nixos "laptop")
      ]
    ];
    expected = [
      [ "toplevel" ]
      [
        "installer"
        "toplevel"
      ]
      [ "laptop" ]
      [
        "laptop"
        "laptop"
      ]
    ];
  }
]
