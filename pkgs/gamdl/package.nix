{
    lib,
    fetchFromGitHub,
    fetchPypi,
    python3Packages,
    cargo,
    rustPlatform,
    rustc,
}:

let
    # Not packaged in nixpkgs.
    dataclass-click = python3Packages.buildPythonPackage rec {
        pname = "dataclass-click";
        version = "1.0.4";
        pyproject = true;

        src = fetchPypi {
            pname = "dataclass_click";
            inherit version;
            hash = "sha256-EOfeY43Z5orpq9UIb2HY3e5CsYc6cPX9n9IWeFavrBE=";
        };

        build-system = [ python3Packages.poetry-core ];
        dependencies = [ python3Packages.click ];

        pythonImportsCheck = [ "dataclass_click" ];

        meta = {
            description = "Use PEP 593 annotations to define click options and arguments";
            license = lib.licenses.bsd3;
        };
    };
in
python3Packages.buildPythonApplication (finalAttrs: {
    pname = "gamdl";
    version = "4.1.3";
    pyproject = true;

    src = fetchFromGitHub {
        owner = "glomatico";
        repo = "gamdl";
        tag = "v${finalAttrs.version}";
        hash = "sha256-Anqdcy/NOaRANwNVU+x6yKvGDLIkQmEi6419ken+3Oo=";
    };

    cargoDeps = rustPlatform.fetchCargoVendor {
        inherit (finalAttrs) pname version src;
        sourceRoot = "${finalAttrs.src.name}/native";
        hash = "sha256-yG0xCPOUG7OU2dLuq4P5r3nzPbonTIvgrOMFmEWYUyg=";
    };
    cargoRoot = "native";

    build-system = [ rustPlatform.maturinBuildHook ];
    nativeBuildInputs = [
        cargo
        rustc
        rustPlatform.cargoSetupHook
    ];

    dependencies = with python3Packages; [
        async-lru
        click
        dataclass-click
        httpx
        httpx-retries
        m3u8
        platformdirs
        prompt-toolkit
        pywidevine
        pyyaml
        questionary
        rich
        structlog
    ];

    pythonImportsCheck = [
        "gamdl"
        "pywidevine"
    ];

    meta = {
        description = "Command-line Apple Music downloader";
        homepage = "https://github.com/glomatico/gamdl";
        license = lib.licenses.mit;
        mainProgram = "gamdl";
        platforms = lib.platforms.linux;
    };
})
