# Garbage collection for mkWindowsApp layers under ~/.cache/mkWindowsApp.
# Layers record the store paths that use them, so collection runs after
# Home Manager's Nix GC has removed unused store paths.

{ inputs, ... }:
{
    den.aspects.programs.provides.mkwindowsapp.homeManager = {
        systemd.user = {
            services.mkwindowsapp-gc = {
                Unit = {
                    Description = "Clean up outdated mkWindowsApp layers";
                    After = [ "nix-gc.service" ];
                    ConditionPathIsDirectory = "%C/mkWindowsApp";
                };
                Service = {
                    Type = "oneshot";
                    ExecStart = "${inputs.erosanix.packages.x86_64-linux.mkwindowsapp-tools}/bin/mkwindows-tools-gc";
                };
            };

            timers.mkwindowsapp-gc = {
                Unit.Description = "Clean up outdated mkWindowsApp layers";
                Timer = {
                    OnCalendar = "weekly";
                    Persistent = true;
                };
                Install.WantedBy = [ "timers.target" ];
            };
        };
    };
}
