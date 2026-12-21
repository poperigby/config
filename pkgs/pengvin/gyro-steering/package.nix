{
    stdenv,
    pengvinSrc,
}:

stdenv.mkDerivation {
    pname = "gyro-steering";
    version = "0.1.0";

    src = ./.;

    buildPhase = ''
        runHook preBuild
        $CXX -std=c++20 -O2 -Wall -Wextra -fPIC -shared -fvisibility=hidden -pthread \
            -I ${pengvinSrc}/crates/pengvin-mod/include \
            -I ${pengvinSrc}/mods/sdk/include \
            mod.cpp -o libgyro_steering.so
        runHook postBuild
    '';

    installPhase = ''
        runHook preInstall
        install -Dt $out/share/gyro-steering libgyro_steering.so mod.toml
        runHook postInstall
    '';
}
