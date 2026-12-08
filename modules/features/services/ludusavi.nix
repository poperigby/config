{ ... }:
{
    den.aspects.services.provides.ludusavi =
        {
            configFile ? null,
            settings ? { },
        }:
        {
            # Ludusavi runs as a system unit so Restic backups can order themselves after it and
            # upload the saves it has just copied.
            nixos =
                {
                    user,
                    config,
                    lib,
                    pkgs,
                    ...
                }:
                let
                    unit = "ludusavi-${user.userName}";
                    resticBackups = config.services.restic.backups;
                in
                {
                    systemd = {
                        services = lib.mkMerge [
                            {
                                ${unit} = {
                                    description = "Back up game saves for ${user.userName} with Ludusavi";
                                    unitConfig.OnFailure = lib.mkIf (resticBackups != { }) "notify-backup-failure@%n.service";
                                    serviceConfig = {
                                        Type = "oneshot";
                                        User = user.userName;
                                        ExecStart = "${lib.getExe pkgs.ludusavi} backup --force";
                                    };
                                };
                            }
                            (lib.mapAttrs' (
                                name: _:
                                lib.nameValuePair "restic-backups-${name}" {
                                    wants = [ "${unit}.service" ];
                                    after = [ "${unit}.service" ];
                                }
                            ) resticBackups)
                        ];

                        # Hosts without Restic backups schedule Ludusavi on its own.
                        timers.${unit} = lib.mkIf (resticBackups == { }) {
                            description = "Back up game saves for ${user.userName} with Ludusavi, daily";
                            wantedBy = [ "timers.target" ];
                            timerConfig = {
                                OnCalendar = "daily";
                                Persistent = true;
                            };
                        };
                    };
                };

            homeManager =
                { lib, pkgs, ... }:
                let
                    settingsFormat = pkgs.formats.yaml { };
                    defaultSettings = {
                        manifest.url = "https://raw.githubusercontent.com/mtkennerly/ludusavi-manifest/master/data/manifest.yaml";
                        roots = [ ];
                        backup = {
                            path = "~/.local/state/backups/ludusavi";
                            filter.excludeStoreScreenshots = true;
                        };
                        restore.path = "~/.local/state/backups/ludusavi";
                    };
                    resolvedConfigFile =
                        if configFile == null then
                            settingsFormat.generate "config.yaml" (lib.recursiveUpdate defaultSettings settings)
                        else
                            configFile;
                in
                {
                    xdg.configFile."ludusavi/config.yaml".source = lib.mkDefault resolvedConfigFile;
                    home.packages = [ pkgs.ludusavi ];
                };
        };
}
