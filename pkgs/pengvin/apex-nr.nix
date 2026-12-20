{
    lib,
    stdenvNoCC,
    fetchurl,
    unzip,
}:

# The Apex NR frame generation addon that PengVIn's own setup step downloads. The zip unpacks to
# the `Apex Neural Rendering FG/dlssg` provider folder that PengVIn loads.
stdenvNoCC.mkDerivation {
    pname = "apex-nr-fg";
    version = "V.B20";

    src = fetchurl {
        url = "https://github.com/apex-compute/ANR/releases/download/FG-V.B20/anr-fg-V.B20-addon.zip";
        sha256 = "750885d982b0e58e815004da698999f3b85f20c84a28c33cc15ae54e555f70ae";
    };

    nativeBuildInputs = [ unzip ];

    dontUnpack = true;

    installPhase = ''
        mkdir -p "$out"
        unzip -q "$src" -d "$out"
    '';

    meta = {
        description = "Apex Neural Rendering frame generation addon";
        homepage = "https://github.com/apex-compute/ANR";
        license = lib.licenses.unfree;
        platforms = [ "x86_64-linux" ];
    };
}
