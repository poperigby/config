{ ... }:

{
    den.aspects.hardware.provides.android = {
        homeManager =
            { pkgs, ... }:
            {
                home.packages = [ pkgs.android-tools ];
            };

        user.extraGroups = [ "adbusers" ];
    };
}
