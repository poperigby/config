{ ... }:
{
    den.aspects.programs.provides.vodka = {
        # vodka's Windows build uses the Microsoft CRT and Windows SDK.
        nixos.nixpkgs.config.microsoftVisualStudioLicenseAccepted = true;

        homeManager =
            { pkgs, ... }:
            {
                home.packages = [ pkgs.local.vodka ];
            };
    };
}
