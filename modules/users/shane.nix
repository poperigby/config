{ den, ... }:
{
    den.aspects.shane = {
        includes = [ den.aspects.programs._.atuin ];

        user =
            { config, ... }:
            {
                hashedPasswordFile = config.sops.secrets."users/shane/password".path;
                description = "Shane Wilson";
            };

        nixos =
            { lib, ... }:
            {
                sops.secrets = lib.local.commonSecrets.declare {
                    "users/shane/password".neededForUsers = true;
                };
            };
    };
}
