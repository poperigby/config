# Nix configuration (both NixOS + Home Manager)
{ inputs, lib, ... }:
{
    flake-file.inputs.iets.url = "github:numtide/iets";

    den.aspects.programs.provides.nix = {
        nixos =
            {
                host,
                pkgs,
                ...
            }:
            {
                imports = [ inputs.iets.nixosModules.default ];

                iets.classic = {
                    enable = true;
                    nix = pkgs.nixVersions.latest;
                };

                nix = {
                    settings = {
                        experimental-features = [
                            "flakes"
                            "nix-command"
                        ];

                        # `wheel` is the only trusted group. Users with a Home Manager
                        # environment also need daemon access for activation.
                        allowed-users = [
                            "@wheel"
                        ]
                        ++ lib.attrNames (lib.filterAttrs (_: user: lib.elem "homeManager" user.classes) host.users);
                        trusted-users = [ "@wheel" ];

                        substituters = [
                            "https://nix-community.cachix.org"
                        ];

                        trusted-public-keys = [
                            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
                        ];

                        # Unreachable binary caches should not block local builds.
                        fallback = true;
                        connect-timeout = 2;
                        download-attempts = 1;
                        use-xdg-base-directories = true;
                    };

                    optimise.automatic = true;
                };

                programs.nh = {
                    enable = true;
                    clean = {
                        enable = true;
                        extraArgs = "--keep-since 7d --keep 7";
                    };
                };
            };

        homeManager = {
            # https://github.com/NixOS/nix/issues/8508
            nix.gc = {
                automatic = true;
                options = "--delete-older-than 7d";
            };
        };
    };
}
