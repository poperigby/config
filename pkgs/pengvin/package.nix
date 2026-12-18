{
    lib,
    stdenv,
    callPackage,
    llvmPackages,
    libbpf,
    glibc,
    linuxHeaders,
    writeShellScript,
    fetchgit,
    inputs,
    makeRustPlatform,
    makeWrapper,
    util-linux,
    iproute2,
    copyDesktopItems,
    makeDesktopItem,
    pkg-config,
    alsa-lib,
    dbus,
    libGL,
    libpulseaudio,
    libxkbcommon,
    libxcb,
    libx11,
    libxcursor,
    libxi,
    libxrandr,
    vulkan-loader,
    wayland,
    zstd,
    sqlite,
    glslang,
}:

let
    fenix = inputs.fenix.packages.${stdenv.hostPlatform.system};
    toolchain =
        (fenix.toolchainOf {
            channel = "1.100.1";
            sha256 = "sha256-W3A3rtdDaQW5yOvFr5JVTfngRUCKKUqPCPIW/3aH0nM=";
        }).minimalToolchain;
    rustPlatform = makeRustPlatform {
        cargo = toolchain;
        rustc = toolchain;
    };

    runtimeLibs = [
        alsa-lib
        dbus
        libGL
        libpulseaudio
        libxkbcommon
        libxcb
        libx11
        libxcursor
        libxi
        libxrandr
        vulkan-loader
        wayland
    ];
    # VISE reads and writes vise.log, vise.ini, plugins/ and scripts/ under VISE_ROOT_DIR, so the
    # root is a writable directory beside the title's other data. Profiles, plugins, docs and the
    # script library are refreshed from the store on every version change; the rest of scripts/ and
    # vise.ini belong to the user.
    viseSeed = writeShellScript "pengvin-vise-seed" ''
        set -eu
        src=$1
        root=$2
        mkdir -p "$root/scripts" "$root/mods"
        if [ "$(cat "$root/.store-path" 2>/dev/null)" != "$src" ]; then
            rm -rf "$root/profiles" "$root/plugins" "$root/sdk" "$root/docs" "$root/scripts/lib"
            cp -r --no-preserve=mode "$src/profiles" "$src/plugins" "$src/sdk" "$src/docs" "$root/"
            cp -r --no-preserve=mode "$src/scripts/lib" "$root/scripts/"
            ln -sfn "$src/libvise_core.so" "$root/libvise_core.so"
            printf %s "$src" > "$root/.store-path"
        fi
        [ -e "$root/vise.ini" ] || cp --no-preserve=mode "$src/vise.ini" "$root/vise.ini"
    '';
in
rustPlatform.buildRustPackage (finalAttrs: {
    pname = "pengvin";
    version = "0.2.3-unstable-2026-12-17";

    # Radicle seeds serve each repository as a plain Git remote.
    src = fetchgit {
        url = "https://oak.radicle.garden/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git";
        rev = "fb014cdbd878e912c518fbd2b1ab67757ae6feab";
        hash = "sha256-Izt5kw4PZYSEJrjMy5WfZiKldMUmE2ZqptLmwo/j12s=";
    };

    cargoHash = "sha256-8LU41tVPTupDUfyohIQehuHtrhas4rbYU2xwt963I9U=";

    cargoBuildFlags = [
        "-p"
        "pengvin"
    ];
    doCheck = false;

    nativeBuildInputs = [
        copyDesktopItems
        makeWrapper
        glslang
        pkg-config
    ];
    buildInputs = runtimeLibs ++ [
        zstd
        sqlite
    ];

    # PengVIn builds its own RADV and downloads FSR into its data directory. It uses this
    # package's copies instead, so nothing is written outside the store.
    postPatch = ''
        substituteInPlace apps/pengvin/src/settings.rs \
            --replace-fail 'self.radv().join("share/vulkan/icd.d/radeon_icd.x86_64.json")' \
            'PathBuf::from("${finalAttrs.passthru.mesa}/share/vulkan/icd.d/radeon_icd.x86_64.json")' \
            --replace-fail 'self.deps.join("fsr4")' \
            'PathBuf::from("${finalAttrs.passthru.fsr}")'
    '';

    desktopItems = [
        (makeDesktopItem {
            name = "pengvin";
            desktopName = "PengVIn";
            comment = "Set up and run the title";
            exec = "pengvin gui";
            icon = "pengvin";
            categories = [ "Game" ];
            startupWMClass = "pengvin";
        })
    ];

    postInstall = ''
        install -Dm644 crates/pengvin-gui/assets/icon-256.png \
            $out/share/icons/hicolor/256x256/apps/pengvin.png
        install -Dm644 crates/pengvin-gui/assets/icon-512.png \
            $out/share/icons/hicolor/512x512/apps/pengvin.png
    '';

    postFixup = ''
        wrapProgram $out/bin/pengvin \
            --run 'export VISE_ROOT_DIR="''${XDG_DATA_HOME:-$HOME/.local/share}/PengVIn/vise"' \
            --run '${viseSeed} ${finalAttrs.passthru.vise}/share/vise "$VISE_ROOT_DIR"' \
            --unset WAYLAND_DISPLAY \
            --unset WAYLAND_SOCKET \
            --prefix LD_PRELOAD : ${finalAttrs.passthru.vise}/share/vise/libvise_core.so \
            --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}

        # PengVIn opens a native Wayland window whenever WAYLAND_DISPLAY is set. Steam follows window
        # focus through XWayland only, so it never activates the shortcut's controller layout for a
        # Wayland window. Unsetting the variable makes PengVIn use its X11 backend instead.

        # VISE's preload starts a thread from its constructor, and PengVIn's own
        # unshare(CLONE_NEWUSER) needs a single-threaded process. PengVIn skips it when it already
        # runs in a loopback-only network namespace, so the whole process tree enters one first, with
        # lo brought up as the namespace root and the original uid mapped back afterwards.
        mv $out/bin/pengvin $out/bin/.pengvin-env
        cat > $out/bin/pengvin <<'EOF'
        #!@shell@
        exec @unshare@ --map-root-user --net -- @shell@ -c \
            '@ip@ link set lo up && exec @unshare@ --map-user="$0" --map-group="$1" -- "''${@:2}"' \
            "$(id -u)" "$(id -g)" @env@ "$@"
        EOF
        substituteInPlace $out/bin/pengvin \
            --replace-fail @shell@ ${stdenv.shell} \
            --replace-fail @unshare@ ${util-linux}/bin/unshare \
            --replace-fail @ip@ ${iproute2}/bin/ip \
            --replace-fail @env@ $out/bin/.pengvin-env
        chmod +x $out/bin/pengvin
    '';

    passthru = {
        mesa = callPackage ./mesa.nix { patch = "${finalAttrs.src}/patches/mesa.patch"; };
        fsr = callPackage ./fsr.nix { };
        vise = callPackage ./vise.nix { };

        # Release code generation plus the probes `run --profiling` records from, and the kernel helper
        # that `profiling install` copies into place.
        profiling = finalAttrs.finalPackage.overrideAttrs (old: {
            pname = "pengvin-profiling";
            cargoBuildType = "profiling";
            cargoBuildFeatures = [ "pengvin/profiling" ];
            nativeBuildInputs = old.nativeBuildInputs ++ [ llvmPackages.clang-unwrapped ];
            buildInputs = old.buildInputs ++ [ libbpf ];
            # The wrapped clang adds flags that the probes' -Werror build rejects, so the unwrapped one
            # gets its headers explicitly.
            env.C_INCLUDE_PATH = lib.makeSearchPath "include" [
                libbpf
                glibc.dev
                linuxHeaders
            ];
            # Hardening flags are not valid for the bpf target.
            hardeningDisable = [ "all" ];
            cargoBuildFlags = old.cargoBuildFlags ++ [
                "-p"
                "pengvin-kernel"
            ];
        });
    };

    meta = {
        description = "Native Linux runtime for the title, for AMD RDNA GPUs";
        homepage = "https://radicle.network/nodes/oak.radicle.garden/rad%3Az2K8fticzSEZb5PF9YDFk2GHY3V3b";
        license = lib.licenses.gpl3Plus;
        mainProgram = "pengvin";
        platforms = [ "x86_64-linux" ];
    };
})
