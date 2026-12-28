# SPDX-License-Identifier: MIT
#
# A git-hooks configuration of the caisson top, `other`, that has no
# file under configs/git-hooks/, so caisson refuses it.
{ ... }:
{ lib, ... }:
{
  caisson.git-hooks.configurations.other =
    lib.caisson.git-hooks.mkConfiguration
      { };
}
