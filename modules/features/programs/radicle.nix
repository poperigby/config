{ ... }:
{
    den.aspects.programs.provides.radicle =
        { user, ... }:
        {
            homeManager =
                {
                    config,
                    lib,
                    osConfig,
                    pkgs,
                    ...
                }:
                {
                    programs.radicle = {
                        enable = true;
                        settings.node = {
                            alias = "PopeRigby";
                            connect = [
                                "z6MkmMcXpKKc9GvEsoJnxJVrUJXmQ6mjfFk4MvTZoNuvGyqB@seed1.oak.radicle.garden:8776"
                                "z6MkrH73xTTzF5MMKrYWyu6rbSs7U6fF5TZKQWmvSab5PHkZ@seed2.oak.radicle.garden:8776"
                            ];
                        };
                    };

                    services.radicle.node.enable = true;

                    home.packages = [ pkgs.radicle-desktop ];

                    # Radicle only reads its key from $RAD_HOME/keys/radicle, so link it to the sops secret.
                    home.file.".radicle/keys/radicle".source = config.lib.file.mkOutOfStoreSymlink (
                        lib.local.userSecrets.path osConfig user.userName "radicle/key"
                    );
                    home.file.".radicle/keys/radicle.pub".text = ''
                        ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGUfI+wnFGjUVglg0nPRlDht+yuuxGGaGTIs6XUFeDDc
                    '';
                };

            nixos =
                { lib, user, ... }:
                {
                    nixpkgs.config.permittedInsecurePackages = [
                        "radicle-node-1.10.3"
                    ];

                    sops.secrets = lib.local.userSecrets.declare user.userName [ "radicle/key" ];
                };
        };
}
