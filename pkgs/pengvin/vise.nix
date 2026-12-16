{
    lib,
    stdenv,
    fetchurl,
    autoPatchelfHook,
}:

stdenv.mkDerivation (finalAttrs: {
    pname = "vise";
    version = "0.6.2";

    src = fetchurl {
        url = "https://github.com/letilav0/VISE/releases/download/v${finalAttrs.version}/VISE-Linux-Runner-Bundle-${finalAttrs.version}-linux-x64.tar.gz";
        hash = "sha256-iSlAhJnKWzSIPAYoIStrbMAECCzCbXGZ2JHTXPC87+I=";
    };

    nativeBuildInputs = [ autoPatchelfHook ];
    buildInputs = [ stdenv.cc.cc.lib ];

    installPhase = ''
        runHook preInstall
        mkdir -p $out/share/vise
        cp -r libvise_core.so vise.ini profiles plugins scripts sdk docs licenses LICENSE \
            $out/share/vise/
        runHook postInstall
    '';

    meta = {
        description = "Luau scripting and plugin host for the title, loaded with LD_PRELOAD";
        homepage = "https://github.com/letilav0/VISE";
        license = lib.licenses.mit;
        platforms = [ "x86_64-linux" ];
    };
})
