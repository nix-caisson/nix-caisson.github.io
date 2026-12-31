# SPDX-License-Identifier: MIT
#
# The arguments that `functionArgs` gives for the constructors of each
# integration in the composed library `lib`, by integration and
# constructor name. An integration is a name under `lib.caisson`
# whose value has a `class` and a `mkConfiguration`.
# tests/constructor-inputs.py compares them with the `# Inputs` of the
# constructors' doc comments.
lib:
let
  caisson = lib.caisson;
  integrations = builtins.filter (
    name:
    let
      value = caisson.${name};
    in
    builtins.isAttrs value && value ? class && value ? mkConfiguration
  ) (builtins.attrNames caisson);
in
lib.genAttrs integrations (
  name:
  builtins.mapAttrs (_: lib.functionArgs) (
    builtins.intersectAttrs {
      mkConfiguration = null;
      mkConfigurationWithEcosystemArgs = null;
      mkTopConfiguration = null;
      mkConfigurations = null;
    } caisson.${name}
  )
)
