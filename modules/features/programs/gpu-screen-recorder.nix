{ config, ... }:

{
    den.aspects.programs.provides.gpu-screen-recorder = {
        nixos =
            { ... }:
            {
                nixpkgs.overlays = [ config.flake.overlays.gpu-screen-recorder-ui ];
                programs.gpu-screen-recorder.enable = true;
            };

        homeManager =
            {
                config,
                lib,
                pkgs,
                ...
            }:
            {
                home.packages = [ pkgs.gpu-screen-recorder-ui ];

                # gsr-ui writes this entry when it migrates away from systemd,
                # which would start a second daemon alongside gsr-ui.service.
                home.activation.removeGsrUiAutostart = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
                    run rm -f "${config.xdg.configHome}/autostart/gpu-screen-recorder-ui.desktop"
                '';

                # gsr-ui think it's acceptable to disable any unit named `gpu-screen-recorder-ui.service` on
                # startup and replaces it with an XDG autostart entry. Rude. For fuck's sake.
                systemd.user.services.gsr-ui = {
                    Unit = {
                        Description = "GPU Screen Recorder UI daemon";
                        PartOf = [ "graphical-session.target" ];
                        After = [ "graphical-session.target" ];
                    };
                    Service = {
                        ExecStart = "${lib.getExe' pkgs.gpu-screen-recorder-ui "gsr-ui"} launch-daemon";
                        Restart = "on-failure";
                    };
                    Install.WantedBy = [ "graphical-session.target" ];
                };

                xdg.configFile."gpu-screen-recorder/config_ui".text = lib.local.gpuScreenRecorder.renderConfigUi {
                    main = {
                        hotkeys_enable_option = "disable_hotkeys";
                        show_tray_icon = false;
                        tint_color = "amd";
                        wayland_warning_shown = true;
                    };

                    record.record_options = {
                        codec = "av1";
                        fps = 165;
                    };

                    replay = {
                        turn_on_replay_automatically_mode = "turn_on_at_game_launch";
                        time = 120;

                        record_options = {
                            record_area_option = "DP-1";
                            codec = "av1";
                            audio_track_item = [
                                "false [add_audio_track]"
                                "false device:default_output"
                                "false [add_audio_track]"
                                "false device:default_input"
                            ];
                        };
                    };
                };
            };

        provides.niri.homeManager =
            { lib, pkgs, ... }:
            let
                bind = command: {
                    _props.repeat = false;
                    spawn = [
                        (lib.getExe' pkgs.gpu-screen-recorder-ui "gsr-ui-cli")
                        command
                    ];
                };
            in
            {
                wayland.windowManager.niri.settings.binds = {
                    "Mod+Print" = bind "toggle-show";
                    "Mod+Alt+Print" = bind "toggle-record";
                    "Mod+Shift+Print" = bind "replay-save";
                };
            };
    };
}
