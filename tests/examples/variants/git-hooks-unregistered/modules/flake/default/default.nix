# SPDX-License-Identifier: MIT
#
# The caisson top declares the git-hooks configuration `other`, which
# has no file under configs/git-hooks/, so caisson refuses it.
{ ... }:
{ lib, ... }:
{
  caisson.git-hooks.configurations.other =
    lib.caisson.git-hooks.mkConfiguration
      { };
}
