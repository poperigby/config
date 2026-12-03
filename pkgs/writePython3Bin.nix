{
    lib,
    python3,
    ruff,
    writers,
    writeShellScript,
    ...
}:

# Like pkgs.writers.writePython3Bin, but lints with ruff instead of flake8.
name:
{
    libraries ? [ ],
    # Ruff rule codes to skip, e.g. [ "E501" ].
    ruffIgnore ? [ ],
    doCheck ? true,
}:
source:
let
    python = python3.withPackages (_: libraries);

    # The writer lints a temporary copy that has a shebang but is not
    # executable, so EXE001 would always fire.
    ignored = [ "EXE001" ] ++ ruffIgnore;
in
writers.makeScriptWriter {
    inherit (python) interpreter;
    check = lib.optionalString doCheck (
        writeShellScript "ruff-check" ''
            exec ${lib.getExe ruff} check --no-cache \
                --extend-ignore ${lib.escapeShellArg (lib.concatStringsSep "," ignored)} "$1"
        ''
    );
} "/bin/${name}" source
