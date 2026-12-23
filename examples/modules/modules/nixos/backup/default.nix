{ ... }:
{ ... }:
{
  services.restic.backups.home = {
    paths = [ "/home" ];
    repository = "/var/backup/restic";
    passwordFile = "/etc/restic/password";
    initialize = true;
  };
}
