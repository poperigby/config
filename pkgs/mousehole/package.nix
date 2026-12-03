# Packaged like nixpkgs' other Bun applications: a fixed-output derivation
# resolves node_modules from bun.lock, then the web UI is built with Vite.
{
    lib,
    stdenvNoCC,
    fetchFromGitHub,
    bun,
    makeBinaryWrapper,
    ...
}:

let
    version = "0.6.0";

    src = fetchFromGitHub {
        owner = "t-mart";
        repo = "mousehole";
        tag = "v${version}";
        hash = "sha256-CpIHOtdH9YY8/UYWVkh8FjBde9NRoLQAit0UUOzD0Bc=";
    };

    # Native optional dependencies differ per platform, so the hash does too.
    nodeModulesHashes = {
        x86_64-linux = "sha256-EQXCI3p7LEwqKG6TSvV4JojM+FQwVJuVbVqGlee5MaY=";
    };

    nodeModules = stdenvNoCC.mkDerivation {
        pname = "mousehole-node_modules";
        inherit version src;

        nativeBuildInputs = [ bun ];

        dontConfigure = true;
        dontFixup = true;

        buildPhase = ''
            runHook preBuild
            bun install --frozen-lockfile --no-progress
            runHook postBuild
        '';

        installPhase = ''
            runHook preInstall
            rm -rf node_modules/.cache node_modules/.bin
            cp -R node_modules $out
            runHook postInstall
        '';

        outputHashMode = "recursive";
        outputHash = nodeModulesHashes.${stdenvNoCC.hostPlatform.system} or lib.fakeHash;
    };
in
stdenvNoCC.mkDerivation {
    pname = "mousehole";
    inherit version src;

    nativeBuildInputs = [
        bun
        makeBinaryWrapper
    ];

    dontConfigure = true;

    buildPhase = ''
        runHook preBuild
        cp -R ${nodeModules} node_modules
        chmod -R u+w node_modules
        patchShebangs node_modules
        PUBLIC_GIT_HASH=v${version} bun --bun node_modules/vite/bin/vite.js build
        runHook postBuild
    '';

    # The server serves the web UI from ./dist relative to its working
    # directory, so the wrapper starts it inside the install directory.
    installPhase = ''
        runHook preInstall
        mkdir -p $out/share/mousehole
        cp -R src dist package.json $out/share/mousehole/
        cp -R ${nodeModules} $out/share/mousehole/node_modules
        makeBinaryWrapper ${lib.getExe bun} $out/bin/mousehole \
            --add-flags src/index.ts \
            --chdir $out/share/mousehole \
            --set NODE_ENV production \
            --set-default PUBLIC_GIT_HASH v${version}
        runHook postInstall
    '';

    meta = {
        description = "Keeps a seedbox's IP up to date with MyAnonamouse";
        homepage = "https://github.com/t-mart/mousehole";
        license = lib.licenses.mit;
        platforms = [ "x86_64-linux" ];
        mainProgram = "mousehole";
    };
}
