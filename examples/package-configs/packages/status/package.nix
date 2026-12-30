{ ... }:
{ writeShellScriptBin }:
writeShellScriptBin "homelab-status" ''
  echo "homelab: $(hostname) is up"
''
