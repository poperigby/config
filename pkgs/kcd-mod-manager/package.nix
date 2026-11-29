{
    lib,
    python3Packages,
    fetchFromGitHub,
    copyDesktopItems,
    makeDesktopItem,
    qt6,
    _7zz,
    unrar,
    xdg-utils,
}:

python3Packages.buildPythonApplication (finalAttrs: {
    pname = "kcd-mod-manager";
    version = "5.5.1";
    pyproject = true;

    src = fetchFromGitHub {
        owner = "KCD2ModManager";
        repo = "KCDModManager-Python";
        tag = "v${finalAttrs.version}";
        hash = "sha256-DZBNVdwGLl3tdltDg6pE4zlO711iRQbk7gRN2kBrZZA=";
    };

    patches = [
        # Remember the folder mods were last added from across dialogs and restarts.
        ./remember-add-mod-dir.patch
        # Mods keep the manifest, ID and folder names their authors gave them; renaming a mod only
        # changes the name shown in the manager.
        ./remove-file-renaming.patch
    ];

    # The app restarts itself after changing settings such as the language.
    # Relaunch through the wrapper so the restarted process keeps its environment.
    postPatch = ''
        substituteInPlace src/kcd_mod_manager/ui/app.py \
            --replace-fail \
                'return [sys.executable, "-m", "kcd_mod_manager", *sys.argv[1:]]' \
                "return [\"$out/bin/kcd-mod-manager\", *sys.argv[1:]]"
    '';

    build-system = [ python3Packages.hatchling ];

    # nixpkgs ships the full PySide6 rather than the PySide6-Essentials subset.
    pythonRemoveDeps = [ "pyside6-essentials" ];

    dependencies = with python3Packages; [
        httpx
        keyring
        py7zr
        pyside6
        rarfile
        websockets
    ];

    nativeBuildInputs = [
        copyDesktopItems
        qt6.wrapQtAppsHook
    ];

    buildInputs = [
        qt6.qtbase
        qt6.qtsvg
    ];

    dontWrapQtApps = true;

    preFixup = ''
        makeWrapperArgs+=("''${qtWrapperArgs[@]}")
    '';

    makeWrapperArgs = [
        "--prefix"
        "PATH"
        ":"
        (lib.makeBinPath [
            _7zz
            unrar
            xdg-utils
        ])
    ];

    desktopItems = [
        (makeDesktopItem {
            name = "kcd-mod-manager";
            desktopName = "KCD Mod Manager";
            genericName = "Mod Manager";
            comment = "Manage mods for Kingdom Come: Deliverance I and II";
            exec = "kcd-mod-manager";
            icon = "kcd-mod-manager";
            categories = [
                "Game"
                "Utility"
            ];
            keywords = [
                "KCD"
                "Kingdom Come"
                "Deliverance"
                "mods"
                "Nexus"
            ];
            startupWMClass = "kcd-mod-manager";
        })
    ];

    postInstall = ''
        install -Dm644 packaging/icon/logo.svg \
            "$out/share/icons/hicolor/scalable/apps/kcd-mod-manager.svg"
        install -Dm644 packaging/linux/kcd-mod-manager.png \
            "$out/share/icons/hicolor/256x256/apps/kcd-mod-manager.png"
    '';

    pythonImportsCheck = [ "kcd_mod_manager" ];

    meta = {
        description = "Mod manager for Kingdom Come: Deliverance and Kingdom Come: Deliverance II";
        homepage = "https://github.com/KCD2ModManager/KCDModManager-Python";
        changelog = "https://github.com/KCD2ModManager/KCDModManager-Python/blob/v${finalAttrs.version}/CHANGELOG.md";
        license = lib.licenses.gpl3Only;
        mainProgram = "kcd-mod-manager";
        platforms = lib.platforms.linux;
    };
})
