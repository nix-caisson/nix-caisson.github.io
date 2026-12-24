{ ... }:
{ ... }:
{
  # The modules of the class nixos that acme exports. The selector
  # receives the registered modules of the class. This selector returns the
  # same module as the default.
  caisson.modules.nixos.exported = modules: { inherit (modules) motd; };
}
