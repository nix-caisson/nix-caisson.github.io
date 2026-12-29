{ ... }:
{ lib, ... }:
{
  ssh.hostPublicKey = "ssh-ed25519 AAAA...";
  caisson.children.nixos.nas-1 = lib.caisson.nixos.mkConfiguration { };
}
