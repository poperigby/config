# Provides pkgs.local and pkgs.versions, and publishes the overlays under
# <root>/overlays by name. Those overlays modify nixpkgs packages and are
# applied by the aspects that use those packages.

{ inputs, lib, ... }:
let
    inherit (lib)
        composeManyExtensions
        filterAttrs
        filterAttrsRecursive
        filesystem
        genAttrs
        hasSuffix
        isDerivation
        mapAttrs'
        nameValuePair
        removeSuffix
        systems
        ;

    # Expose every package under <root>/pkgs as pkgs.local.<name>.
    packageOverlay = final: prev: {
        local = filesystem.packagesFromDirectoryRecursive {
            inherit (final.newScope { inherit inputs; }) callPackage;
            newScope = extra: final.newScope ({ inherit inputs; } // extra);
            directory = ../pkgs;
        };
    };

    # Expose historical versions from nixpkgs-multiverse as
    # `pkgs.versions.foo."<version>"`. The index sits behind a single attribute,
    # so it is only evaluated when a pinned version is requested.
    multiverseOverlay = final: prev: {
        versions =
            (inputs.nixpkgs-multiverse.lib.mkMultiverse {
                config = filterAttrsRecursive (_: value: value != null) final.config;
                system = final.stdenv.hostPlatform.system;
            }).versions;
    };

    overlays = [
        packageOverlay
        multiverseOverlay
    ];

    # Publish <root>/overlays/foo.nix and <root>/overlays/foo/default.nix as
    # flake.overlays.foo.
    namedOverlays =
        let
            overlaysDir = ../overlays;
            isOverlay =
                name: type:
                (type == "regular" && hasSuffix ".nix" name)
                || (type == "directory" && builtins.pathExists (overlaysDir + "/${name}/default.nix"));
        in
        mapAttrs' (name: _: nameValuePair (removeSuffix ".nix" name) (import (overlaysDir + "/${name}"))) (
            filterAttrs isOverlay (builtins.readDir overlaysDir)
        );
in
{
    # Inputs read by packages under <root>/pkgs through the `inputs` argument.
    flake-file.inputs = {
        # mkWindowsAppNoCC, for the WolvenKit Wine prefix.
        erosanix = {
            url = "github:emmanuelrosa/erosanix";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        # Rust toolchains with prebuilt standard libraries for other targets (larp's Windows MSVC build).
        fenix = {
            url = "github:nix-community/fenix";
            inputs.nixpkgs.follows = "nixpkgs";
        };
    };

    flake = {
        overlays = namedOverlays // {
            default = composeManyExtensions overlays;
        };

        # pkgs.local can hold pkgs-scoped helpers alongside packages. Flake package
        # outputs must stay derivations so `nix flake show` and `nix build` see a
        # valid package set.
        packages = genAttrs systems.flakeExposed (
            system:
            let
                pkgs = import inputs.nixpkgs {
                    inherit system overlays;
                    config = {
                        allowUnfree = true;
                        microsoftVisualStudioLicenseAccepted = true;
                    };
                };
            in
            filterAttrs (_: isDerivation) pkgs.local
        );
    };
}
