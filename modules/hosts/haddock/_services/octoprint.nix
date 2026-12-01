{
    config,
    lib,
    pkgs,
    ...
}:

let
    webcamAddress = "127.0.0.1:8090";

    printerProfile = pkgs.writeText "octoprint-default-printer.profile" (
        builtins.toJSON {
            axes = {
                e = {
                    inverted = false;
                    speed = 300;
                };
                x = {
                    inverted = false;
                    speed = 6000;
                };
                y = {
                    inverted = false;
                    speed = 6000;
                };
                z = {
                    inverted = false;
                    speed = 200;
                };
            };
            color = "default";
            extruder = {
                count = 1;
                defaultExtrusionLength = 5;
                nozzleDiameter = 0.4;
                offsets = [
                    [
                        0.0
                        0.0
                    ]
                ];
                sharedNozzle = false;
            };
            heatedBed = true;
            heatedChamber = false;
            id = "_default";
            model = "Original Prusa i3 MK3S+";
            name = "Prusa";
            volume = {
                custom_box = {
                    x_max = 250.0;
                    x_min = 0.0;
                    y_max = 210.0;
                    y_min = -4.0;
                    z_max = 210.0;
                    z_min = 0.0;
                };
                depth = 210.0;
                formFactor = "rectangular";
                height = 210.0;
                origin = "lowerleft";
                width = 250.0;
            };
        }
    );
in
{
    services = {
        octoprint = {
            enable = true;
            # Only Caddy may reach OctoPrint, since it trusts the Remote-User and Remote-Groups headers set by Authelia.
            host = "127.0.0.1";
            port = 5050;
            extraConfig = {
                # Users and their groups come from LLDAP through Authelia.
                accessControl = {
                    trustedAuthProxies = [ "127.0.0.1" ];
                    remoteUserHeader = "Remote-User";
                    addRemoteUsers = true;
                    trustRemoteGroups = true;
                    remoteGroupsHeader = "Remote-Groups";
                    remoteGroupsMapping = {
                        lldap_admin = "admins";
                        lldap_users = "users";
                    };
                };
                plugins = {
                    bedlevelvisualizer = {
                        # The bed and nozzle are heated first so the mesh reflects the bed's shape at printing temperature.
                        # Temperature reports are slowed during probing so they don't interleave with the G81 mesh output.
                        command = ''
                            M140 S60
                            M104 S170
                            M190 S60
                            M109 S170
                            M155 S30
                            @BEDLEVELVISUALIZER
                            G28 W
                            G80
                            G81
                            M155 S3
                        '';
                        # Prusa's G81 output has no row labels to strip.
                        stripFirst = false;
                        # Shows the values for the LCD's Bed level correction menu.
                        show_prusa_adjustments = true;
                        graph_z_limits = "-0.5,0.5";
                    };
                    classicwebcam = {
                        # The browser loads the stream through Caddy, which proxies it to µStreamer.
                        stream = "/webcam/stream";
                        # OctoPrint fetches snapshots for timelapses directly from µStreamer.
                        snapshot = "http://${webcamAddress}/snapshot";
                    };
                };
                printerProfiles.default = "_default";
                serial = {
                    additionalPorts = [
                        "/dev/serial/by-id/usb-Prusa_Research__prusa3d.com__Original_Prusa_i3_MK3_CZPX4720X004XK33302-if00"
                    ];
                    autoconnect = true;
                    baudrate = 0;
                    port = "AUTO";
                };
                server = {
                    firstRun = false;
                    onlineCheck.enabled = true;
                    pluginBlacklist.enabled = true;
                    seenWizards = {
                        backup = null;
                        classicwebcam = 1;
                        corewizard = 4;
                        tracking = null;
                    };
                };
                webcam = {
                    webcamEnabled = true;
                    timelapseEnabled = true;
                    ffmpeg = lib.getExe pkgs.ffmpeg;
                    timelapse = {
                        type = "zchange";
                        # Matches PrusaSlicer's Lift Z for the MK3S with a 0.4 mm nozzle, so z-hops aren't mistaken for layer changes.
                        options.retractionZHop = 0.4;
                    };
                };
                temperature.profiles = [
                    {
                        bed = 100;
                        chamber = null;
                        extruder = 210;
                        name = "ABS";
                    }
                    {
                        bed = 60;
                        chamber = null;
                        extruder = 180;
                        name = "PLA";
                    }
                ];
            };
            plugins =
                plugins:
                let
                    pluginDependencies = [
                        plugins.pillow
                        plugins.standard-imghdr
                    ];
                in
                (with plugins; [
                    bedlevelvisualizer
                    displayprogress
                    navbartemp
                    prusaslicerthumbnails
                    simpleemergencystop
                    themeify
                ])
                ++ pluginDependencies;
        };
        ustreamer = {
            enable = true;
            listenAddress = webcamAddress;
            device = "/dev/v4l/by-id/usb-046d_C270_HD_WEBCAM_CECBC0A0-video-index0";
            extraArgs = [
                "--resolution=1280x720"
                "--desired-fps=15"
            ];
        };
        caddy.virtualHosts."print.haddock.cc".extraConfig = ''
            import auth-basic
            handle_path /webcam/* {
                reverse_proxy ${webcamAddress}
            }
            reverse_proxy :${toString config.services.octoprint.port}
        '';
    };

    users.users.octoprint.extraGroups = [ "video" ];

    systemd.tmpfiles.rules = [
        "d ${config.services.octoprint.stateDir}/printerProfiles 0750 ${config.services.octoprint.user} ${config.services.octoprint.group} - -"
        "C+ ${config.services.octoprint.stateDir}/printerProfiles/_default.profile 0600 ${config.services.octoprint.user} ${config.services.octoprint.group} - ${printerProfile}"
    ];
}
