{ config, ... }:

{
    den.aspects.programs.provides.morrowind = {
        nixos.nixpkgs.overlays = [ config.flake.overlays.openmw ];

        homeManager =
            {
                pkgs,
                ...
            }:
            {
                home.packages = with pkgs; [
                    openmw
                    tes3cmd
                ];
            };
    };
}
