{ den, ... }:
{
    den.aspects.programs.provides.wolvenkit = {
        includes = [ den.aspects.programs._.mkwindowsapp ];

        homeManager =
            { pkgs, ... }:
            {
                home.packages = [ pkgs.local.wolvenkit ];
            };
    };
}
