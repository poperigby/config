{ config, lib, ... }:

let
    inherit (lib.local.caddy) authReverseProxy;

    hostname = "cctv.haddock.cc";
    # Frigate's nginx only listens on localhost; Caddy terminates TLS and runs Authelia in front of it.
    nginxPort = 8971;
    # Recordings live on the media HDD; the database, clips and snapshots stay in /var/lib/frigate.
    recordingsDir = "/mnt/media/frigate/recordings";

    camera = "reolink";
    cameraAddress = "192.168.1.3";
    # Reolink's HTTP-FLV streams are more reliable than its RTSP streams.
    # https://docs.frigate.video/configuration/camera_specific#reolink-cameras
    # go2rtc expands the credentials from its environment.
    flvStream =
        stream:
        "ffmpeg:http://${cameraAddress}/flv?port=1935&app=bcs&stream=${stream}&user=\${REOLINK_USERNAME}&password=\${REOLINK_PASSWORD}";

    # go2rtc pulls from the camera once and restreams locally to Frigate and the live view.
    streams = {
        ${camera} = [ "${flvStream "channel0_main.bcs"}#video=copy#audio=copy#audio=opus" ];
        "${camera}_sub" = [ (flvStream "channel0_ext.bcs") ];
    };
in
{
    services = {
        frigate = {
            enable = true;
            inherit hostname;
            # RX 480 (Polaris) decodes the camera streams through Mesa's VA-API driver.
            vaapiDriver = "radeonsi";
            settings = {
                ffmpeg.hwaccel_args = "preset-vaapi";

                # Coral M.2 Edge TPU
                detectors.coral = {
                    type = "edgetpu";
                    device = "pci";
                };

                # Authelia handles login. Frigate trusts the headers Caddy copies from Authelia's response.
                auth.enabled = false;
                proxy = {
                    header_map = {
                        user = "remote-user";
                        role = "remote-groups";
                        role_map.admin = [ "lldap_admin" ];
                    };
                    default_role = "viewer";
                };

                # Frigate only uses this list to know which restreams exist for live view.
                go2rtc = { inherit streams; };

                objects.track = [
                    "person"
                    "car"
                ];

                record = {
                    enabled = true;
                    # Full footage for a day, then only segments with motion for a week.
                    continuous.days = 1;
                    motion.days = 7;
                    alerts.retain.days = 30;
                    detections.retain.days = 30;
                };

                snapshots = {
                    enabled = true;
                    retain.default = 30;
                };

                cameras.${camera} = {
                    ffmpeg = {
                        inputs = [
                            {
                                path = "rtsp://127.0.0.1:8554/${camera}";
                                input_args = "preset-rtsp-restream";
                                roles = [ "record" ];
                            }
                            {
                                path = "rtsp://127.0.0.1:8554/${camera}_sub";
                                input_args = "preset-rtsp-restream";
                                roles = [ "detect" ];
                            }
                        ];
                        output_args.record = "preset-record-generic-audio-copy";
                    };
                    detect = {
                        enabled = true;
                        fps = 5;
                    };
                };
            };
        };

        go2rtc = {
            enable = true;
            settings = {
                api.listen = "127.0.0.1:1984";
                rtsp.listen = "127.0.0.1:8554";
                inherit streams;
            };
        };

        nginx.virtualHosts.${hostname}.listen = [
            {
                addr = "127.0.0.1";
                port = nginxPort;
            }
        ];

        caddy.virtualHosts.${hostname}.extraConfig = authReverseProxy nginxPort;
    };

    # Frigate hardcodes its recordings path under /var/lib/frigate, and nginx serves clips from
    # there too, so the HDD is bound in system-wide.
    fileSystems."/var/lib/frigate/recordings" = {
        device = recordingsDir;
        fsType = "none";
        options = [ "bind" ];
        depends = [ "/mnt/media" ];
    };

    systemd = {
        services = {
            frigate.unitConfig.RequiresMountsFor = [ "/var/lib/frigate/recordings" ];
            go2rtc.serviceConfig.EnvironmentFile = config.sops.templates.go2rtc-secrets.path;
        };

        tmpfiles.rules = [
            "d /mnt/media/frigate 0750 frigate frigate - -"
            "d ${recordingsDir} 0750 frigate frigate - -"
        ];
    };

    sops = {
        templates.go2rtc-secrets = {
            content = ''
                REOLINK_USERNAME=${config.sops.placeholder."haddock/frigate/reolink/username"}
                REOLINK_PASSWORD=${config.sops.placeholder."haddock/frigate/reolink/password"}
            '';
            restartUnits = [ "go2rtc.service" ];
        };
        secrets = {
            "haddock/frigate/reolink/username" = { };
            "haddock/frigate/reolink/password" = { };
        };
    };
}
