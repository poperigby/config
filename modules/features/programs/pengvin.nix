{ ... }:
{
    den.aspects.programs.provides.pengvin = {
        homeManager =
            { pkgs, ... }:
            {
                home.packages = [ pkgs.local.pengvin ];
            };
    };
}
