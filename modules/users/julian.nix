{ ... }:
{
    den.aspects.julian = {
        user =
            { config, ... }:
            {
                hashedPasswordFile = config.sops.secrets."common/users/julian/password".path;
                description = "Julian Wilson";
            };

        nixos.sops.secrets."common/users/julian/password".neededForUsers = true;
    };
}
