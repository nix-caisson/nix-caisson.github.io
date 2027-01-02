{ ... }:
{ writeShellScriptBin }:
writeShellScriptBin "acme-status" ''
  echo "acme: $(hostname) is up"
''
