# SPDX-License-Identifier: MIT
#
# The top configuration declares the git-hooks configuration `other`, which
# has no file under configs/git-hooks/, so caisson refuses it.
{ ... }:
{ lib, ... }:
{
  caisson.children.git-hooks.other = lib.caisson.git-hooks.mkConfiguration { };
}
