{

    den.aspects.programs.provides.atuin =
        { user, ... }:
        {
            homeManager =
                {
                    lib,
                    osConfig,
                    pkgs,
                    ...
                }:
                let
                    secretPath = lib.local.userSecrets.path osConfig user.userName;
                in
                {
                    programs.atuin = {
                        enable = true;
                        enableFishIntegration = true;
                        # flags = [ "--disable-up-arrow" ];
                        settings = {
                            key_path = secretPath "atuin/key";
                            sync.records = true;
                            enter_accept = true;
                            filter_mode_shell_up_key_binding = "session";
                            update_check = false;
                            style = "compact";
                            inline_height = 25;
                            show_help = false;
                            workspaces = true;
                        };
                    };

                    systemd.user.services.atuin-login = {
                        Unit = {
                            Description = "Automatically login to Atuin if not already logged in";
                        };
                        Install.WantedBy = [ "default.target" ];
                        Service = {
                            Type = "oneshot";
                            ExecStart =
                                let
                                    cat = lib.getExe' pkgs.coreutils "cat";
                                in
                                pkgs.writeShellScript "atuin-login" ''
                                    ${lib.getExe pkgs.atuin} login \
                                        -k $(${cat} ${secretPath "atuin/key"}) \
                                        -p $(${cat} ${secretPath "atuin/password"}) \
                                        -u $(${cat} ${secretPath "atuin/username"})
                                '';
                        };
                    };
                };

            nixos =
                { lib, user, ... }:
                {
                    sops.secrets = lib.local.userSecrets.declare user.userName [
                        "atuin/key"
                        "atuin/password"
                        "atuin/username"
                    ];
                };
        };
}
