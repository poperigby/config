{ config, ... }:
{
    den.aspects.programs.provides.ouch = {
        nixos.nixpkgs.overlays = [ config.flake.overlays.ouch ];

        homeManager =
            { pkgs, ... }:
            {
                home.packages = [ pkgs.ouch ];
            };
    };
}
