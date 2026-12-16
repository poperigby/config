{ ... }:
{
    den.aspects.julian = {
        user =
            { config, ... }:
            {
                hashedPasswordFile = config.sops.secrets."users/julian/password".path;
                description = "Julian Wilson";
            };

        nixos =
            { lib, ... }:
            {
                sops.secrets = lib.local.commonSecrets.declare {
                    "users/julian/password".neededForUsers = true;
                };
            };
    };
}
