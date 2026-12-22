{
    lib,
    stdenv,
    callPackage,
    llvmPackages,
    libbpf,
    glibc,
    linuxHeaders,
    writeShellScript,
    symlinkJoin,
    # Names from `mods.nix` to install into the mods folder.
    enabledMods ? [
        "brutal-overkill"
        "gunecho"
        "kerosene"
        "variable-weather"
        "vise"
    ],
    fetchgit,
    inputs,
    makeRustPlatform,
    makeWrapper,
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

    src = fetchgit {
        url = "https://oak.radicle.garden/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git";
        rev = "2aba0df3a036603e61fdfbdd8408781f5c2bd4c9";
        hash = "sha256-Moirf8AmmBdxnlpvQHBgMyB40cGCfTf3RJlRY2tJ9PI=";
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
    # Each mod is linked into the mods folder from the store, which the patched loader accepts. Their
    # manifests have them switched on; the launcher's switch in `.pengvin/state.toml` overrides that.
    # A mod's settings and state live in its data folder under `.pengvin/data`, which the launcher
    # owns. A plain directory left by an earlier copy is replaced by the link.
    modLink = writeShellScript "pengvin-mod-link" ''
        set -eu
        name=$1
        src=$2
        root=$3
        mkdir -p "$root"
        if [ -d "$root/$name" ] && [ ! -L "$root/$name" ]; then rm -rf "$root/$name"; fi
        ln -sfn "$src" "$root/$name"
    '';
    # Drops store links for mods that are no longer enabled; anything else in the folder is the user's.
    modPrune = writeShellScript "pengvin-mod-prune" ''
        set -eu
        root=$1
        shift
        [ -d "$root" ] || exit 0
        for entry in "$root"/*; do
            [ -L "$entry" ] || continue
            case "$(readlink "$entry")" in /nix/store/*) ;; *) continue ;; esac
            keep=
            for name in "$@"; do
                [ "$name" = "$(basename "$entry")" ] && keep=1
            done
            [ -n "$keep" ] || rm "$entry"
        done
    '';
    modsDir = ''"''${XDG_DATA_HOME:-$HOME/.local/share}/PengVIn/mods"'';
    modSet = callPackage ./mods.nix { rustToolchain = toolchain; };
    pruneMods = "--run ${lib.escapeShellArg "${modPrune} ${modsDir} ${lib.escapeShellArgs enabledMods}"}";
    linkMod =
        name: "--run ${lib.escapeShellArg "${modLink} ${name} ${modSet.${name}}/share/${name} ${modsDir}"}";

    # The loader itself. Nothing here names a mod, so changing a mod does not rebuild it.
    unwrapped = rustPlatform.buildRustPackage (finalAttrs: {
        pname = "pengvin";
        version = "0.3.0-unstable-2026-12-21";

        inherit src;

        cargoHash = "sha256-VRIjp1DMWx2nr+8UZUwzB1Y/9OSnXObQlcasqTIHs+A=";

        # Accepts mods-folder symlinks that point into the Nix store.
        patches = [ ./store-symlinked-mods.patch ];

        cargoBuildFlags = [
            "-p"
            "pengvin"
        ];
        doCheck = false;

        # The source's `.cargo/config.toml` builds for `target-cpu=native`, which ties the binary to the
        # CPU of whichever machine built it. This matches the upstream release's baseline.
        env.RUSTFLAGS = "-C target-cpu=x86-64-v3";

        nativeBuildInputs = [
            copyDesktopItems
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
                'PathBuf::from("${finalAttrs.passthru.fsr}")' \
                --replace-fail 'self.deps.join("apex-nr/V.B20")' \
                'PathBuf::from("${finalAttrs.passthru.apex-nr}")'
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

        passthru = {
            mesa = callPackage ./mesa.nix { patch = "${finalAttrs.src}/patches/mesa.patch"; };
            fsr = callPackage ./fsr.nix { };
            apex-nr = callPackage ./apex-nr.nix { };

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
                env = old.env // {
                    C_INCLUDE_PATH = lib.makeSearchPath "include" [
                        libbpf
                        glibc.dev
                        linuxHeaders
                    ];
                };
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
    });

    # The loader with the mods linked in at launch.
    wrap =
        loader:
        symlinkJoin {
            inherit (loader) pname version meta;
            paths = [ loader ];
            nativeBuildInputs = [ makeWrapper ];
            postBuild = ''
                rm $out/bin/pengvin
                makeWrapper ${loader}/bin/pengvin $out/bin/pengvin \
                    ${pruneMods} \
                    ${lib.concatMapStringsSep " \\\n" linkMod enabledMods} \
                    --unset WAYLAND_SOCKET \
                    --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
            '';
            passthru = {
                inherit unwrapped;
                inherit (loader) mesa fsr apex-nr;
                mods = modSet;
                profiling = wrap loader.profiling;
            };
        };
in
wrap unwrapped
