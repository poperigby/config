# run0 as the privilege elevation program, with a sudo shim for tools that call sudo.
{ ... }:
{
    den.aspects.security.provides.run0.nixos = {
        security = {
            sudo.enable = false;
            run0 = {
                enable = true;
                # Keep polkit authorization for the session instead of prompting on every call
                persistentAuth.enable = true;
                sudo-shim.enable = true;
            };
        };

        environment.variables = {
            # nh's auto detection would pick the sudo shim
            NH_ELEVATION_STRATEGY = "run0";
            # Keep the terminal background unchanged during run0 sessions
            SYSTEMD_TINT_BACKGROUND = "0";
        };
    };
}
