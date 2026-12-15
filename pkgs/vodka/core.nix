{
    lib,
    stdenv,
    fetchFromGitHub,
    inputs,
    makeRustPlatform,
    bashInteractive,
    directx-shader-compiler,
    llvmPackages,
    windows,
    # Builds the `diag` profile with the `diagnostics` feature, which lets
    # LARP_LOG raise the log level past info.
    diagnostics ? false,
}:

let
    profile = if diagnostics then "diag" else "release";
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
    pname = "vodka-core";
    version = "0.7.1-linux-amd.1";

    src = fetchFromGitHub {
        owner = "Mhyster";
        repo = "vodka-linux-amd";
        tag = "v${finalAttrs.version}";
        hash = "sha256-vkmuFYum6Kf5p/9spcco+p4P6DUXZtvdSn/VedHnxTo=";
    };

    cargoDeps = rustPlatform.fetchCargoVendor {
        inherit (finalAttrs) pname version src;
        hash = "sha256-3vuUENn/jR9z6Wq8UgOBDxyTb9A+ocbhQwL2DN0wTFw=";
    };

    nativeBuildInputs = [
        rustPlatform.cargoSetupHook
        toolchain
        llvmPackages.clang-unwrapped
        llvmPackages.lld
        llvmPackages.llvm
        directx-shader-compiler
    ];

    # The Linux scripts call compgen, which only bashInteractive provides; patchShebangs resolves bash from buildInputs.
    buildInputs = [
        bashInteractive
    ];

    # Each patch below works around a mismatch between upstream's assumptions and
    # this package. On every version bump, check whether the upstream code the
    # patch touches still exists as described, and drop the patch if upstream
    # fixed it. patches/ has the diffs.
    patches = [
        # Upstream's linux/common.sh reuses an existing ~/.local/share/larp/pfx
        # when there is one. VODKA gets its own prefix, so the fallback is removed.
        # Drop it if upstream stops reusing the larp prefix, or if sharing one is
        # wanted again.
        ./patches/dedicated-prefix-core.patch
    ];

    # Upstream's setup.sh runs winetricks (and so a host Wine) to install
    # d3dcompiler_47. A host Wine is not on PATH here, and the prefix belongs to
    # Proton. Drop this if setup.sh runs it through umu-run itself, or if the
    # launcher's PC Setup installs d3dcompiler_47.
    # umu runs it inside the Steam runtime with the Proton build that owns the
    # prefix, so setup needs no Wine on the host. umu links pfx to the prefix
    # root, so WINEPREFIX names the same prefix as $WINEPREFIX/pfx.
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
            --profile ${profile} \
            ${lib.optionalString diagnostics "--features diagnostics"} \
            --package larp \
            --target ${target} \
            --jobs "$NIX_BUILD_CORES"

        runHook postBuild
    '';

    # The release package layout: run.sh finds vodka.exe and shader-replace
    # beside linux/, under the directory marked by .larp-root.
    installPhase = ''
        runHook preInstall

        mkdir -p "$out/linux"

        cp target/${target}/${profile}/vodka.exe "$out/"
        cp -r target/shader-replace "$out/"
        cp linux/common.sh linux/run.sh linux/setup.sh linux/config.example.env "$out/linux/"
        cp .larp-root rust-toolchain.toml LICENSE "$out/"

        runHook postInstall
    '';
})
