{
    lib,
    stdenvNoCC,
    fetchurl,
}:

# The signed FSR 4 binaries PengVIn loads, from the FidelityFX SDK commit that
# its own setup step pins. AMD's license allows redistribution in binary form
# with the notice kept, and forbids reverse engineering.
let
    base = "https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/7539ae8b6568ad29ed78a753404351daf3b5cca7/Kits/FidelityFX";
    files = {
        "amd_fidelityfx_upscaler_vk.dll" = {
            folder = "signedbin";
            sha256 = "4a7e895af6e0b615d40a84d59eb8c2b1054ad91cdd0c739567940270d51bdab7";
        };
        "amd_fidelityfx_framegeneration_vk.dll" = {
            folder = "signedbin";
            sha256 = "d002dabff8c5e71eaa715fc99438cd4dc81230262a7897b16bc402efec3498b4";
        };
        "license.md" = {
            folder = "docs";
            sha256 = "32357259b965d6a8001e9e508ba60eda6034027c5923a7d226ffbaff813c2bfb";
        };
    };
in
stdenvNoCC.mkDerivation {
    pname = "fidelityfx-fsr4";
    version = "unstable-2026-07";

    dontUnpack = true;

    installPhase = ''
        mkdir -p "$out"
        ${lib.concatStringsSep "\n" (
            lib.mapAttrsToList (
                name: file:
                "cp ${
                    fetchurl {
                        url = "${base}/${file.folder}/${name}";
                        inherit (file) sha256;
                    }
                } \"$out/${name}\""
            ) files
        )}
    '';

    meta = {
        description = "AMD FidelityFX FSR 4 signed binaries";
        homepage = "https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK";
        license = lib.licenses.unfreeRedistributable;
        platforms = [ "x86_64-linux" ];
    };
}
