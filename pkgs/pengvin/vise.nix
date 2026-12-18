{
    lib,
    stdenv,
    fetchurl,
    fetchFromGitHub,
    autoPatchelfHook,
}:

let
    version = "0.8.0";

    # The loose-file plugin only ships in the Windows bundle. This builds it from source for the
    # native runner; the streaming-asset half of it reports itself unsupported there.
    vfs = stdenv.mkDerivation {
        pname = "vise-vfs";
        inherit version;

        src = fetchFromGitHub {
            owner = "letilav0";
            repo = "VISE";
            tag = "v${version}";
            hash = "sha256-iWzACiXpp/DUPWwkFBauN3WJNW+eMMvQ3XoGF1lCpVc=";
        };

        patches = [ ./vise-vfs-linux.patch ];

        buildPhase = ''
            runHook preBuild
            $CXX -std=c++20 -O2 -fPIC -shared -fvisibility=hidden -Wl,--exclude-libs,ALL \
                -Iplugins/vise-vfs/src -Iplugins/vise-vfs/include -Icore/include -Icore/src \
                -Isdk/include \
                plugins/vise-vfs/src/{plugin_entry,fidevice_hook,stream_hook}.cpp \
                -o libvise-vfs.so -lpthread -ldl
            runHook postBuild
        '';

        installPhase = ''
            runHook preInstall
            install -Dm755 libvise-vfs.so $out/lib/libvise-vfs.so
            runHook postInstall
        '';
    };
in
stdenv.mkDerivation (finalAttrs: {
    pname = "vise";
    inherit version;

    src = fetchurl {
        url = "https://github.com/letilav0/VISE/releases/download/v${finalAttrs.version}/VISE-Linux-Runner-Bundle-${finalAttrs.version}-linux-x64.tar.gz";
        hash = "sha256-afeZdRFLxqQ3tNDKsgxLBF5GDan+de6ibDyiiy7GskI=";
    };

    nativeBuildInputs = [ autoPatchelfHook ];
    buildInputs = [ stdenv.cc.cc.lib ];

    installPhase = ''
        runHook preInstall
        mkdir -p $out/share/vise
        cp -r libvise_core.so vise.ini profiles plugins scripts sdk docs licenses LICENSE \
            $out/share/vise/
        chmod -R u+w $out/share/vise/plugins
        cp ${vfs}/lib/libvise-vfs.so $out/share/vise/plugins/
        runHook postInstall
    '';

    passthru = { inherit vfs; };

    meta = {
        description = "Luau scripting and plugin host for the title, loaded with LD_PRELOAD";
        homepage = "https://github.com/letilav0/VISE";
        license = lib.licenses.mit;
        platforms = [ "x86_64-linux" ];
    };
})
