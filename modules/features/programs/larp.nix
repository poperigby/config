{ ... }:
{
    den.aspects.programs.provides.larp = {
        # larp's Windows build uses the Microsoft CRT and Windows SDK.
        nixos.nixpkgs.config.microsoftVisualStudioLicenseAccepted = true;

        homeManager =
            { pkgs, ... }:
            {
                home.packages = [ pkgs.local.larp ];
            };
    };
}
