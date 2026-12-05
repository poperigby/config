{
    config,
    lib,
    pkgs,
    ...
}:

let
    inherit (lib.local.caddy) authReverseProxy;

    port = 3000;
    stateDir = "/var/lib/crowdsec-web-ui";
    machineName = "crowdsec-web-ui";
    passwordFile = "${stateDir}/lapi-password";
    crowdsec = config.services.crowdsec;
    lapiUrl = "http://${crowdsec.settings.config.api.server.listen_uri}";
    prometheus = crowdsec.settings.config.prometheus;
in
{
    services = {
        crowdsec.settings.config = {
            # The UI connects over loopback, and alert deletion is only allowed
            # from trusted addresses.
            api.server.trusted_ips = [
                "127.0.0.1"
                "::1"
            ];
            # Feeds the UI's metrics page.
            prometheus = {
                enabled = true;
                level = "full";
                listen_addr = "127.0.0.1";
                listen_port = 6060;
            };
        };

        # Authelia is the only login. The UI would otherwise ask for its own.
        caddy.virtualHosts."security.haddock.cc".extraConfig = authReverseProxy port;
    };

    users = {
        users.crowdsec-web-ui = {
            isSystemUser = true;
            group = "crowdsec-web-ui";
        };
        groups.crowdsec-web-ui = { };
    };

    systemd.tmpfiles.rules = [
        "d ${stateDir} 0750 crowdsec-web-ui crowdsec-web-ui -"
        # The app requires an existing config file and creates none itself.
        "f ${stateDir}/config.yaml 0640 crowdsec-web-ui crowdsec-web-ui - {}"
    ];

    systemd.services = {
        # Creates the LAPI machine login for the UI. The password lives in the
        # state directory rather than the Nix store, and is re-registered on
        # each start so the two always agree.
        crowdsec-web-ui-register = {
            description = "Register the CrowdSec Web UI machine with the local API";
            wantedBy = [ "crowdsec-web-ui.service" ];
            before = [ "crowdsec-web-ui.service" ];
            requires = [ "crowdsec.service" ];
            after = [ "crowdsec.service" ];
            path = [
                crowdsec.package
                pkgs.coreutils
                pkgs.openssl
            ];
            serviceConfig = {
                Type = "oneshot";
                RemainAfterExit = true;
                UMask = "0077";
            };
            script = ''
                if [ ! -s ${passwordFile} ]; then
                    openssl rand -hex 32 > ${passwordFile}
                fi
                chown crowdsec-web-ui:crowdsec-web-ui ${passwordFile}
                cscli machines delete ${machineName} 2>/dev/null || true
                # -f /dev/null keeps CrowdSec's own credentials file untouched.
                cscli machines add ${machineName} \
                    --password "$(cat ${passwordFile})" -f /dev/null
            '';
        };

        crowdsec-web-ui = {
            description = "CrowdSec Web UI";
            wantedBy = [ "multi-user.target" ];
            requires = [ "crowdsec-web-ui-register.service" ];
            after = [
                "crowdsec.service"
                "crowdsec-web-ui-register.service"
                "network-online.target"
            ];
            wants = [ "network-online.target" ];
            environment = {
                CONFIG_FILE = "${stateDir}/config.yaml";
                CONFIG_SERVER_PORT = toString port;
                CONFIG_STORAGE_DATA_DIR = stateDir;
                CONFIG_STORAGE_GEONAMES_DIR = "${stateDir}/geonames";
                CONFIG_AUTH_ENABLED = "false";
                CONFIG_INSTANCE_NAME = "haddock";
                CONFIG_INSTANCE_LAPI_URL = lapiUrl;
                CONFIG_INSTANCE_LAPI_AUTH_USERNAME = machineName;
                CONFIG_INSTANCE_LAPI_AUTH_PASSWORD_FILE = passwordFile;
                CONFIG_INSTANCE_METRICS_URL = "http://${prometheus.listen_addr}:${toString prometheus.listen_port}/metrics";
                # Updates come from Nix, not from the app.
                CONFIG_UPDATES_ENABLED = "false";
            };
            serviceConfig = {
                ExecStartPre = "${pkgs.writeShellScript "crowdsec-web-ui-geonames" ''
                    # Reverse geocoding needs a local GeoNames snapshot, which
                    # the app never downloads itself.
                    [ -e ${stateDir}/geonames/cities5000 ] || \
                        ${lib.getExe' pkgs.local.crowdsec-web-ui "crowdsec-web-ui-download-geonames"} ${stateDir}/geonames
                ''}";
                ExecStart = lib.getExe pkgs.local.crowdsec-web-ui;
                User = "crowdsec-web-ui";
                Group = "crowdsec-web-ui";
                ReadWritePaths = [ stateDir ];
                Restart = "on-failure";
                NoNewPrivileges = true;
                PrivateTmp = true;
                PrivateDevices = true;
                ProtectSystem = "strict";
                ProtectHome = true;
                ProtectKernelTunables = true;
                ProtectKernelModules = true;
                ProtectControlGroups = true;
                RestrictAddressFamilies = [
                    "AF_UNIX"
                    "AF_INET"
                    "AF_INET6"
                ];
                RestrictNamespaces = true;
                LockPersonality = true;
            };
        };
    };
}
