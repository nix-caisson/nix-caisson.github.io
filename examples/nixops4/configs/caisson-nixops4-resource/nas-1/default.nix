{ ... }:
{ lib, ... }:
{
  ssh.hostPublicKey = "ssh-ed25519 AAAA...";
  caisson.nixos.configurations.nas-1 = lib.caisson.nixos.mkConfiguration { };
}
