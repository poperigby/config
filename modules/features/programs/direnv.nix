{ inputs, ... }:

{
    flake-file.inputs.direnv-instant.url = "github:Mic92/direnv-instant";

    den.aspects.programs.provides.direnv.homeManager = {
        imports = [ inputs.direnv-instant.homeModules.direnv-instant ];

        programs = {
            direnv = {
                enable = true;

                # Use direnv-instant hooks instead
                enableBashIntegration = false;
                enableFishIntegration = false;

                # nix-direnv provides `use nix`. direnvrc is sourced after
                # nix-direnv's lib script, so iets's `use flake` takes precedence.
                nix-direnv.enable = true;
                stdlib = builtins.readFile "${inputs.iets}/nix/direnvrc";
            };
            direnv-instant.enable = true;
        };
    };
}
