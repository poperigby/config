{
    pkgs,
    ...
}:

pkgs.local.writePython3Bin "marine-jobs" {
    ruffIgnore = [
        # Long keyword lists and output lines read better unwrapped.
        "E501"
        # A failing source is reported and counted, then the run continues.
        "BLE001"
    ];
} (builtins.readFile ./marine_jobs.py)
