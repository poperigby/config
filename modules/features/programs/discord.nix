{ inputs, ... }:
{
    flake-file.inputs.nixcord.url = "github:kaylorben/nixcord";

    den.aspects.programs.provides.discord.homeManager =
        { ... }:
        {
            imports = [ inputs.nixcord.homeModules.nixcord ];
            programs.nixcord = {
                enable = true;
                vesktop.enable = true;
                discord.electron.enable = false;
                config.plugins = {
                    alwaysTrust.enable = true;
                    anonymiseFileNames.enable = true;
                    crashHandler.enable = true;
                    dearrow.enable = true;
                    imageZoom.enable = true;
                    noServerEmojis.enable = true;
                    webKeybinds.enable = true;
                    webScreenShareFixes.enable = true;
                };
            };
        };
}
