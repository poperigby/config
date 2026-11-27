{
    lib,
    buildGoModule,
    fetchgit,
    ffmpeg,
    flutter347,
    libreoffice,
    makeFontsConf,
    makeWrapper,
    noto-fonts,
    pkg-config,
    poppler-utils,
    vips,
}:

let
    version = "0.11.2";

    src = fetchgit {
        url = "https://codeberg.org/shroff/phylum.git";
        rev = "refs/tags/releases/v${version}";
        hash = "sha256-AVXsIqOhCwRVo9oSWA9levXcrs3to4Q2aRWpR+YrVVA=";
    };

    web = flutter347.buildFlutterApplication {
        pname = "phylum-web";
        inherit version src;

        sourceRoot = "${src.name}/client";
        pubspecLock = lib.importJSON ./pubspec.lock.json;
        gitHashes = {
            flutter_typeahead = "sha256-U+363irTeQCt1eBUWI5ac/8rzWA4hRI1Rk6vwWAENLM=";
            offtheline = "sha256-bR2tNNoXJYijYMegqlv8c8FXDco1n3vJefV1Xldb0c4=";
        };
        # The web target uses sqlite3.wasm rather than a native SQLite library,
        # so retain these packages' Dart source without applying nixpkgs'
        # native-Linux source builders.
        customSourceBuilders = {
            sqlcipher_flutter_libs = { src, ... }: src;
            sqlite3 = { src, ... }: src;
            sqlite3_flutter_libs = { src, ... }: src;
        };
        targetFlutterPlatform = "web";
        flutterBuildFlags = [ "--wasm" ];
        # Fingerprint asset filenames for cache busting, matching upstream's
        # release build.
        postBuild = ''
            bash dist/web.sh
        '';
    };
in
buildGoModule {
    pname = "phylum";
    inherit version src;

    sourceRoot = "${src.name}/server";
    patches = [ ./postgresql-unaccent-wrapper.patch ];
    vendorHash = "sha256-oOJWu+Lt+KGk+RPb7811f5oJChd362xlskOLDAWZehE=";

    nativeBuildInputs = [
        makeWrapper
        pkg-config
    ];
    buildInputs = [
        ffmpeg
        vips
    ];

    subPackages = [ "cmd" ];

    postInstall = ''
        mv "$out/bin/cmd" "$out/bin/phylum"
        mkdir -p "$out/share/phylum"
        cp -r ${web} "$out/share/phylum/web"
    '';

    postFixup = ''
        wrapProgram "$out/bin/phylum" \
            --prefix PATH : ${
                lib.makeBinPath [
                    libreoffice
                    poppler-utils
                    vips
                ]
            } \
            --set FONTCONFIG_FILE ${makeFontsConf { fontDirectories = [ noto-fonts ]; }}
    '';

    meta = {
        description = "Self-hosted file storage and sharing server";
        homepage = "https://codeberg.org/shroff/phylum";
        license = lib.licenses.agpl3Only;
        mainProgram = "phylum";
        platforms = lib.platforms.linux;
    };
}
