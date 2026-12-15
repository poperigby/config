{
    lib,
    stdenv,
    runCommand,
    rustPlatform,
    nodejs,
    pnpm,
    fetchPnpmDeps,
    pnpmConfigHook,
    pkg-config,
    wrapGAppsHook3,
    glib-networking,
    gtk3,
    libsoup_3,
    webkitgtk_4_1,
    core,
}:

let
    inherit (core) src version;

    # The Vite frontend, which Tauri embeds at build time.
    frontend = stdenv.mkDerivation (finalAttrs: {
        pname = "vodka-launcher-frontend";
        inherit version;
        # The workspace file pins storeDir inside the source tree, which would
        # bypass the store that pnpmConfigHook prepares.
        src = runCommand "vodka-launcher-src" { } ''
            cp -r ${src}/launcher "$out"
            chmod -R u+w "$out"
            sed -i /storeDir/d "$out/pnpm-workspace.yaml"
        '';

        nativeBuildInputs = [
            nodejs
            pnpm
            pnpmConfigHook
        ];

        pnpmDeps = fetchPnpmDeps {
            inherit (finalAttrs)
                pname
                version
                src
                ;
            fetcherVersion = 4;
            hash = "sha256-wGRfOhZY/hEjYFMU/S36FkbUu1E56bu4ktRhIfQanBc=";
        };

        buildPhase = ''
            runHook preBuild
            pnpm run build
            runHook postBuild
        '';

        installPhase = ''
            runHook preInstall
            cp -r dist "$out"
            runHook postInstall
        '';
    });
in
rustPlatform.buildRustPackage {
    pname = "vodka-launcher";
    inherit version src;

    # Each patch below works around a mismatch between upstream's assumptions and
    # this package. On every version bump, check whether the upstream code the
    # patch touches still exists as described, and drop the patch if upstream
    # fixed it. patches/ has the diffs.
    patches = [
        # default_wine_prefix() falls back to an existing ~/.local/share/larp/pfx.
        # VODKA gets its own prefix. Keep in step with dedicated-prefix-core.patch.
        ./patches/launcher-dedicated-prefix.patch

        # Adds `vodka-launcher --play`: loads the saved launcher config and starts
        # the game as the Play button does, with no window, then exits when the
        # game does. This is the only way to play from the launcher settings
        # without the GUI; linux/run.sh reads a separate linux.env.
        # Drop it if upstream adds a headless launch. Re-check that start_process
        # in main.rs still takes only the config and an empty changes map.
        ./patches/launcher-play-flag.patch
    ];

    cargoRoot = "launcher/src-tauri";
    buildAndTestSubdir = "launcher/src-tauri";
    cargoHash = "sha256-KDxBcmn57UvFuxrTHVEWvCaIgQu4G/YK+ssDTkMBS+Q=";

    postPatch = ''
        cp -r ${frontend} launcher/dist
    '';

    nativeBuildInputs = [
        pkg-config
        wrapGAppsHook3
    ];

    buildInputs = [
        glib-networking
        gtk3
        libsoup_3
        webkitgtk_4_1
    ];

    # The package wraps the binary itself, because the launcher looks for
    # vodka.exe beside its own executable.
    dontWrapGApps = true;

    # Tests need a display and the frontend toolchain.
    doCheck = false;

    meta.mainProgram = "larp-launcher";
}
