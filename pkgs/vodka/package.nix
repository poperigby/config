{
    lib,
    stdenv,
    callPackage,
    makeWrapper,
    wrapGAppsHook3,
    bashInteractive,
    cabextract,
    coreutils,
    curl,
    findutils,
    gnugrep,
    gnused,
    umu-launcher,
    vulkan-tools,
    xdg-utils,
    # Builds the `diag` profile with the `diagnostics` feature, which lets
    # LARP_LOG raise the log level past info.
    diagnostics ? false,
}:

let
    core = callPackage ./core.nix { inherit diagnostics; };
    launcher = callPackage ./launcher.nix { inherit core; };
in
stdenv.mkDerivation {
    pname = "vodka";
    inherit (core) version;

    dontUnpack = true;
    dontWrapGApps = true;

    nativeBuildInputs = [
        makeWrapper
        wrapGAppsHook3
    ];

    buildInputs = launcher.buildInputs;

    # The launcher finds vodka.exe, shader-replace and linux/ beside its own
    # executable, so the release layout is copied rather than linked. The
    # wrappers mirror it into a writable folder (see exec.sh) and run from there.
    installPhase = ''
        runHook preInstall

        appDir="$out/share/vodka"
        mkdir -p "$appDir" "$out/bin"
        cp -r ${core}/. "$appDir/"
        chmod -R u+w "$appDir"
        cp ${launcher}/bin/larp-launcher "$appDir/vodka-launcher"
        cp ${core.src}/launcher/src-tauri/icons/icon.png "$appDir/icon.png"

        mkdir -p "$out/libexec"
        substitute ${./exec.sh} "$out/libexec/vodka-exec" --subst-var-by appDir "$appDir"
        chmod +x "$out/libexec/vodka-exec"

        runHook postInstall
    '';

    # The launcher and the scripts take WINEPREFIX from the environment, so a
    # session-wide Wine prefix or Wine install would replace VODKA's Proton
    # prefix. The wrappers clear those; VODKA still sets WINEPREFIX for itself.
    preFixup = ''
        appDir="$out/share/vodka"

        for script in run setup; do
            makeWrapper "$out/libexec/vodka-exec" "$out/bin/vodka-$script" \
                --add-flags "linux/$script.sh" \
                --suffix WINEDLLOVERRIDES ";" "xinput1_4=n,b" \
                --unset WINEPREFIX \
                --unset WINEARCH \
                --unset WINELOADER \
                --unset WINESERVER \
                --unset WINEDLLPATH \
                --prefix PATH : ${
                    lib.makeBinPath [
                        bashInteractive
                        cabextract
                        coreutils
                        curl
                        findutils
                        gnugrep
                        gnused
                        umu-launcher
                    ]
                }
        done

        makeWrapper "$out/libexec/vodka-exec" "$out/bin/vodka-launcher" \
            --add-flags vodka-launcher \
            --suffix WINEDLLOVERRIDES ";" "xinput1_4=n,b" \
            --unset WINEPREFIX \
            --unset WINEARCH \
            --unset WINELOADER \
            --unset WINESERVER \
            --unset WINEDLLPATH \
            "''${gappsWrapperArgs[@]}" \
            --prefix PATH : ${
                lib.makeBinPath [
                    coreutils
                    umu-launcher
                    vulkan-tools
                    xdg-utils
                ]
            }

        # Starts the game from the saved launcher config with no window. For
        # callers such as Steam shortcuts that cannot pass an argument.
        makeWrapper "$out/bin/vodka-launcher" "$out/bin/vodka-play" --add-flags --play

        mkdir -p "$out/share/applications"
        cat > "$out/share/applications/vodka.desktop" <<DESKTOP
        [Desktop Entry]
        Type=Application
        Name=VODKA
        Exec=$out/bin/vodka-launcher
        Icon=$appDir/icon.png
        Categories=Game;
        StartupWMClass=vodka-launcher
        DESKTOP
    '';

    meta = {
        description = "Xbox Series to Windows D3D12 compatibility layer for Linux and AMD Radeon, with launcher";
        homepage = "https://github.com/Mhyster/vodka-linux-amd";
        license = lib.licenses.gpl3Plus;
        mainProgram = "vodka-launcher";
        platforms = [ "x86_64-linux" ];
    };
}
