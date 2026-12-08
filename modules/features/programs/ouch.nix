{ ... }:
{
    den.aspects.programs.provides.ouch.homeManager =
        { pkgs, ... }:
        {
            home.packages = [ pkgs.ouch ];
        };
}
