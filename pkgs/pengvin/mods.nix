{
    lib,
    fetchFromGitHub,
    fetchgit,
    freetype,
    libjpeg,
    libpng,
    sqlite,
    makeRustPlatform,
    rustToolchain,
}:

let
    rustPlatform = makeRustPlatform {
        cargo = rustToolchain;
        rustc = rustToolchain;
    };

    # One checkout of the community catalogue serves every mod, so bumping it is a single edit.
    src = fetchgit {
        url = "https://git.gtahub.st/pengvin-community/pengvin-community-mods.git";
        rev = "0ec2f1408470583cbfa1bf9987db4c851b072174";
        hash = "sha256-dlenlDTUD8/bgfYbFdEuY/kQG8QFedNhSbyULm8mvfI=";
    };

    catalog = lib.importJSON "${src}/catalog.json";

    # A mods-folder package for a catalogue entry built from `src`: the manifest, the library it names, and the
    # files beside them that the catalogue's own `build.sh` stages (everything but sources and build
    # files). Workspace members build from the repository root, standalone crates from their own
    # directory.
    mkMod =
        src: entry:
        let
            modDir = if entry.workspace then entry.path else ".";
        in
        rustPlatform.buildRustPackage {
            pname = entry.id;
            inherit (entry) version;
            inherit src;

            sourceRoot = lib.optionalString (!entry.workspace) "${src.name}/${entry.path}";
            cargoLock.lockFile =
                if entry.workspace then "${src}/Cargo.lock" else "${src}/${entry.path}/Cargo.lock";
            cargoBuildFlags = lib.optionals entry.workspace [
                "-p"
                entry.id
            ];
            doCheck = false;

            # Libraries that the catalogue's C++ ports include.
            buildInputs = [
                libjpeg
                libpng
                sqlite
            ];
            # The ports' C++ builds pass -Wformat-security without -Wformat.
            hardeningDisable = [ "format" ];

            postInstall = ''
                dest=$out/share/${entry.id}
                mkdir -p $dest
                # Switched on in the manifest; the launcher's own switch in `.pengvin/state.toml`
                # overrides it.
                sed 's/^enabled = false$/enabled = true/' ${modDir}/mod.toml > $dest/mod.toml
                grep -qx 'enabled = true' $dest/mod.toml
                install -m755 $out/lib/${entry.library} $dest/${entry.library}
                for entry in ${modDir}/*; do
                    case "$(basename "$entry")" in
                        src|port|upstream|third_party|target|compat|crates|tests|backend|include|shared|vendor|Cargo.toml|Cargo.lock|build.rs|mod.toml|*.md) ;;
                        *) cp -r --no-preserve=mode "$entry" $dest/ ;;
                    esac
                done
            '';

            meta = {
                inherit (entry) description;
                homepage = entry.upstream;
                platforms = [ "x86_64-linux" ];
            };
        };

    # The mods folder holds read-only store links, so settings live in the mod's data folder.
    relocateIni = old: {
        postPatch = (old.postPatch or "") + ''
            substituteInPlace port/overkill_pengvin.cpp \
                --replace-fail 'std::string(host->mod_dir.data, host->mod_dir.len) + "/overkill.ini"' \
                'std::string(host->data_dir.data, host->data_dir.len) + "/overkill.ini"'
        '';
    };

    # Mods that need more than the common inputs. A mod that links further system libraries, such as
    # ytmusic-radio, takes an entry here to build.
    overrides = {
        overkill-vi = relocateIni;
        brutal-overkill = relocateIni;
        # VISE rebuilds its staging folder on every launch. This mirrors `PengVIn/scripts`
        # into it while the game runs, so scripts kept outside the store hot-reload.
        vise = old: {
            patches = (old.patches or [ ]) ++ [ ./vise-user-scripts.patch ];
        };
        variable-weather = old: {
            postPatch = (old.postPatch or "") + ''
                substituteInPlace src/pengvin.rs \
                    --replace-fail 'let Some(dir) = (unsafe { h.mod_dir.text() }).map(PathBuf::from) else {' \
                    'let Some(dir) = (unsafe { h.data_dir.text() }).map(PathBuf::from) else {'
            '';
        };
        # Its build script looks for FreeType's headers under /usr/include.
        extended-shops = old: {
            buildInputs = old.buildInputs ++ [ freetype ];
            env.CPLUS_INCLUDE_PATH = "${lib.getDev freetype}/include/freetype2";
        };
    };

    # The catalogue's linked mods live in their authors' repositories at the commit it pins, and each
    # needs its own fetch.
    linked = {
        brutal-overkill = {
            src = fetchFromGitHub {
                owner = "gw1337x";
                repo = "pengvin-brutal-overkill";
                rev = "28abc0652120c922ee85d0881b9e7bfb81af4959";
                hash = "sha256-hhGoChWzBWjcUGzjPTPhEc7B0Ey+OX1cwEMd/s9/UCI=";
            };
            path = ".";
        };
    };

    build =
        src: entry:
        let
            mod = mkMod src entry;
        in
        lib.nameValuePair entry.id (
            if overrides ? ${entry.id} then mod.overrideAttrs overrides.${entry.id} else mod
        );
in
# Entries without a path are distributed prebuilt only.
lib.listToAttrs (
    map (build src) (lib.filter (e: e ? path) catalog.mods)
    ++ map (
        entry:
        build linked.${entry.id}.src (
            entry
            // {
                inherit (linked.${entry.id}) path;
                workspace = false;
                description = entry.summary;
            }
        )
    ) (lib.filter (e: linked ? ${e.id}) catalog.linked)
)
