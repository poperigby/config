{
    lib,
    stdenv,
    fetchFromGitHub,
    inputs,
    makeRustPlatform,
    makeWrapper,
    bashInteractive,
    cabextract,
    coreutils,
    curl,
    directx-shader-compiler,
    findutils,
    gnugrep,
    gnused,
    llvmPackages,
    umu-launcher,
    windows,
    winetricks,
}:

let
    target = "x86_64-pc-windows-msvc";
    targetEnv = lib.replaceStrings [ "-" ] [ "_" ] target;

    # The channel pinned in the repository's rust-toolchain.toml, with the
    # prebuilt standard library for the Windows MSVC target.
    fenix = inputs.fenix.packages.${stdenv.hostPlatform.system};
    toolchainSpec = {
        channel = "1.98.1";
        sha256 = "sha256-p8h3Sl/YRByZfZTAKXdsvF6xEenXKrXSVvpphmZENH4=";
    };
    toolchain = fenix.combine [
        (fenix.toolchainOf toolchainSpec).minimalToolchain
        (fenix.targets.${target}.toolchainOf toolchainSpec).rust-std
    ];
    rustPlatform = makeRustPlatform {
        cargo = toolchain;
        rustc = toolchain;
    };

    # Microsoft CRT and Windows SDK, splatted by xwin.
    sdk = windows.sdk;
    msvcFlags = "/vctoolsdir ${sdk}/crt /winsdkdir ${sdk}/sdk";
in
stdenv.mkDerivation (finalAttrs: {
    pname = "larp";
    version = "1.2.6-linux-rc.2";

    src = fetchFromGitHub {
        owner = "larpcity";
        repo = "larp";
        tag = "v${finalAttrs.version}";
        hash = "sha256-C/Al4wZTzEdxRc1LGdwg3Z4sk1ccgwh/3aju4mLvxJs=";
    };

    cargoDeps = rustPlatform.fetchCargoVendor {
        inherit (finalAttrs) pname version src;
        hash = "sha256-oKIfdzevGqZYJByB7OP+KC1jUnK22OvMX7a5jfQD/Ko=";
    };

    nativeBuildInputs = [
        rustPlatform.cargoSetupHook
        toolchain
        llvmPackages.clang-unwrapped
        llvmPackages.lld
        llvmPackages.llvm
        directx-shader-compiler
        makeWrapper
    ];

    # The Linux scripts call compgen, which only bashInteractive provides; patchShebangs resolves bash from buildInputs.
    buildInputs = [
        bashInteractive
    ];

    # winetricks runs through umu, inside the Steam runtime with the Proton build
    # that owns the prefix, so setup needs no Wine on the host. umu links pfx to
    # the prefix root, so WINEPREFIX names the same prefix as $WINEPREFIX/pfx.
    postPatch = ''
        substituteInPlace linux/setup.sh \
            --replace-fail \
                'WINEPREFIX="$WINEPREFIX/pfx" winetricks -q d3dcompiler_47' \
                'umu-run winetricks -q d3dcompiler_47'
    '';

    env = {
        "CARGO_TARGET_${lib.toUpper targetEnv}_LINKER" = "lld-link";
        "CARGO_TARGET_${lib.toUpper targetEnv}_RUSTFLAGS" = lib.concatStringsSep " " [
            "-C target-cpu=x86-64-v3"
            "-Lnative=${sdk}/crt/lib/x64"
            "-Lnative=${sdk}/sdk/lib/um/x64"
            "-Lnative=${sdk}/sdk/lib/ucrt/x64"
        ];
        # D3D12 Memory Allocator in larp-gpu is C++ compiled by the cc crate.
        "CC_${targetEnv}" = "clang-cl";
        "CXX_${targetEnv}" = "clang-cl";
        "AR_${targetEnv}" = "llvm-lib";
        "CFLAGS_${targetEnv}" = msvcFlags;
        "CXXFLAGS_${targetEnv}" = msvcFlags;
        # Replacement shaders are compiled by apps/larp/build.rs.
        DXC = lib.getExe' directx-shader-compiler "dxc";
    };

    buildPhase = ''
        runHook preBuild

        cargo build \
            --offline \
            --frozen \
            --release \
            --package larp \
            --target ${target} \
            --jobs "$NIX_BUILD_CORES"

        runHook postBuild
    '';

    # run.sh falls back to bin/larp.exe and bin/shader-replace under the
    # repository root, which is the layout of a release package.
    installPhase = ''
        runHook preInstall

        appDir="$out/share/larp"
        mkdir -p "$appDir/bin" "$appDir/linux" "$out/bin"

        cp target/${target}/release/larp.exe "$appDir/bin/"
        cp -r target/shader-replace "$appDir/bin/"
        cp linux/common.sh linux/run.sh linux/setup.sh linux/config.example.env "$appDir/linux/"
        cp .larp-root rust-toolchain.toml "$appDir/"

        # The scripts let the environment override linux.env, so a session-wide
        # Wine prefix or Wine install would replace larp's Proton prefix. The
        # wrappers clear those; linux.env still sets WINEPREFIX for larp alone.
        for script in run setup; do
            makeWrapper "$appDir/linux/$script.sh" "$out/bin/larp-$script" \
                --unset WINEPREFIX \
                --unset WINEARCH \
                --unset WINELOADER \
                --unset WINESERVER \
                --unset WINEDLLPATH \
                --prefix PATH : ${
                    lib.makeBinPath [
                        cabextract
                        coreutils
                        curl
                        findutils
                        gnugrep
                        gnused
                        umu-launcher
                        winetricks
                    ]
                }
        done

        runHook postInstall
    '';

    meta = {
        description = "Xbox Series to Windows D3D12 compatibility layer";
        homepage = "https://github.com/larpcity/larp";
        license = lib.licenses.gpl3Plus;
        mainProgram = "larp-run";
        platforms = [ "x86_64-linux" ];
    };
})
