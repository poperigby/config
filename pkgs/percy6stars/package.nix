{
    lib,
    rustPlatform,
    fetchFromGitHub,
    pkg-config,
    cmake,
    makeWrapper,
    alsa-lib,
    libGL,
    libxkbcommon,
    vulkan-loader,
    wayland,
    libx11,
    libxcursor,
    libxi,
    libxrandr,
}:

let
    runtimeLibs = [
        libGL
        libxkbcommon
        vulkan-loader
        wayland
        libx11
        libxcursor
        libxi
        libxrandr
    ];
in
rustPlatform.buildRustPackage {
    pname = "percy6stars";
    version = "1.14.1";

    src = fetchFromGitHub {
        owner = "Ahmet-Dedeler";
        repo = "Percy6Stars";
        rev = "50f334c4d0eb587448a0f08b59459d133f834bff";
        hash = "sha256-zqBidsh1rzx2y0p+QiuaqgoTosTNN40Y4H5aklm/R/M=";
    };

    cargoHash = "sha256-J2MnhLGrDgWxYYNCNu0eufDeZoOVo9HNlntSYagyS68=";

    nativeBuildInputs = [
        pkg-config
        cmake
        makeWrapper
    ];

    buildInputs = [ alsa-lib ] ++ runtimeLibs;

    postInstall = ''
        wrapProgram $out/bin/Percy6Stars \
            --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
    '';

    meta = {
        description = "RPF9/TTPF archive explorer with BK2 video, AWC audio and 3D model previews";
        homepage = "https://github.com/Ahmet-Dedeler/Percy6Stars";
        license = lib.licenses.unfree;
        mainProgram = "Percy6Stars";
        platforms = lib.platforms.linux;
    };
}
