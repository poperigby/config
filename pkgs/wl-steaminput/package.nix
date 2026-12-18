{
    cmake,
    fetchFromGitHub,
    lib,
    pkg-config,
    stdenv,
    wayland,
}:

let
    # The build fetches Dobby with FetchContent, which is unavailable in the sandbox.
    dobby = fetchFromGitHub {
        owner = "JingMatrix";
        repo = "Dobby";
        rev = "05a09ac6807a6bb1726350e40ea4b127c1c79809";
        hash = "sha256-nGeo/ZDoYmQuFIpHpHx3y63Nb0G7tsmD/SxXNYPBGzk=";
    };
in
stdenv.mkDerivation (finalAttrs: {
    pname = "wl-steaminput";
    version = "1.0.0";

    __structuredAttrs = true;

    src = fetchFromGitHub {
        owner = "MaslovKK";
        repo = "wl-steaminput";
        tag = "v${finalAttrs.version}";
        hash = "sha256-7DOZxafo4HZmthHqeXQ3ZSps8P+YoXR+iiES+DfdMc0=";
    };

    nativeBuildInputs = [
        cmake
        pkg-config
    ];

    buildInputs = [ wayland ];

    cmakeFlags = [
        (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_DOBBY" "${dobby}")
        # The libraries are installed by hand, so resolve libdobby.so from the output.
        (lib.cmakeBool "CMAKE_BUILD_WITH_INSTALL_RPATH" true)
        (lib.cmakeFeature "CMAKE_INSTALL_RPATH" "${placeholder "out"}/lib")
    ];

    # The project defines no install rules.
    installPhase = ''
        runHook preInstall
        install -Dm755 libwlsteaminput.so $out/lib/libwlsteaminput.so
        install -Dm755 $(find . -name libdobby.so -print -quit) $out/lib/libdobby.so
        runHook postInstall
    '';

    meta = {
        description = "LD_PRELOAD shim that makes Steam Input follow Wayland window focus";
        homepage = "https://github.com/MaslovKK/wl-steaminput";
        license = lib.licenses.gpl3Only;
        platforms = lib.platforms.linux;
    };
})
