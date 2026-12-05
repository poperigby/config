# Built from the upstream pnpm workspace: Vite bundles the React client, tsup
# bundles the Hono server, and better-sqlite3 is compiled against nixpkgs' Node.
{
    lib,
    stdenv,
    fetchFromGitHub,
    nodejs_24,
    pnpm_12,
    fetchPnpmDeps,
    pnpmConfigHook,
    node-gyp,
    python3,
    makeBinaryWrapper,
    ...
}:

let
    nodejs = nodejs_24;
    pnpm = pnpm_12;
in
stdenv.mkDerivation (finalAttrs: {
    pname = "crowdsec-web-ui";
    # Upstream publishes no releases or tags, so track a commit.
    version = "0-unstable-2026-12-04";

    src = fetchFromGitHub {
        owner = "TheDuffman85";
        repo = "crowdsec-web-ui";
        rev = "ed3c214bb01f81c46f51d0e9aae69151ee63cae3";
        hash = "sha256-YLXhTmjwtY4RYeTMiaRhpMMWD2na6Ch7m5F0VfPL1BE=";
    };

    pnpmDeps = fetchPnpmDeps {
        inherit (finalAttrs) pname version src;
        inherit pnpm;
        fetcherVersion = 5;
        hash = "sha256-b9IBUD2qfw+87KkiVmWSt4kxmOcPmUDSB8uMlGm4KOE=";
    };

    nativeBuildInputs = [
        nodejs
        pnpm
        pnpmConfigHook
        node-gyp
        python3
        makeBinaryWrapper
    ];

    env = {
        VITE_VERSION = finalAttrs.version;
        VITE_COMMIT_HASH = finalAttrs.src.rev;
        VITE_REPO_URL = "https://github.com/TheDuffman85/crowdsec-web-ui";
        npm_config_nodedir = nodejs;
    };

    buildPhase = ''
        runHook preBuild
        pnpm rebuild better-sqlite3
        pnpm exec vite build
        pnpm exec tsup
        runHook postBuild
    '';

    # The server resolves its client bundle and helper scripts relative to the
    # working directory, so the wrapper starts it inside the install directory.
    installPhase = ''
        runHook preInstall
        mkdir -p $out/share/crowdsec-web-ui
        cp -R dist node_modules scripts package.json pnpm-workspace.yaml $out/share/crowdsec-web-ui/
        makeBinaryWrapper ${lib.getExe nodejs} $out/bin/crowdsec-web-ui \
            --add-flags dist/server/index.js \
            --chdir $out/share/crowdsec-web-ui \
            --set NODE_ENV production
        makeBinaryWrapper ${lib.getExe nodejs} $out/bin/crowdsec-web-ui-download-geonames \
            --add-flags scripts/download-geonames-data.mjs \
            --chdir $out/share/crowdsec-web-ui
        runHook postInstall
    '';

    meta = {
        description = "Web UI for CrowdSec alerts, decisions and metrics";
        homepage = "https://github.com/TheDuffman85/crowdsec-web-ui";
        license = lib.licenses.agpl3Only;
        platforms = [ "x86_64-linux" ];
        mainProgram = "crowdsec-web-ui";
    };
})
