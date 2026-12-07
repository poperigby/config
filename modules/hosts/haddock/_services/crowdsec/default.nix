{
    config,
    lib,
    pkgs,
    ...
}:

{
    services = {
        crowdsec = {
            enable = true;
            autoUpdateService = true;
            # Give CrowdSec access to Caddy logs and systemd journal sources.
            extraGroups = [
                "caddy"
                "systemd-journal"
            ];
            settings = {
                # Persist CAPI credentials in CrowdSec's state directory and
                # enroll this engine using a token kept outside the Nix store.
                config.api.server.online_client.credentials_path =
                    "/var/lib/crowdsec/data/online_api_credentials.yaml";
                config.config_paths.simulation_path = "/etc/crowdsec/simulation.yaml";
                console.enrollKeyFile = config.sops.secrets."haddock/crowdsec/enroll_key".path;
                acquisitions = [
                    {
                        labels.type = "authelia";
                        source = "journalctl";
                        journalctl_filter = [
                            "_SYSTEMD_UNIT=authelia-haddock.service"
                            # Pass only Authelia's JSON message to its parser.
                            "-o"
                            "cat"
                        ];
                    }
                    {
                        labels.type = "caddy";
                        filenames = [ "/var/log/caddy/crowdsec.log" ];
                        poll_without_inotify = true;
                    }
                    {
                        labels.type = "syslog";
                        source = "journalctl";
                        journalctl_filter = [ "_SYSTEMD_UNIT=sshd.service" ];
                    }
                ];
                scenarios = [
                    {
                        type = "leaky";
                        name = "local/lldap-bf";
                        description = "Detect brute-force attempts against the LLDAP web login";
                        filter = ''
                            evt.Meta.log_type == 'http_access-log' &&
                            evt.Meta.target_fqdn == 'users.haddock.cc' &&
                            evt.Meta.http_path == '/auth/opaque/login/finish' &&
                            evt.Meta.http_status == '401'
                        '';
                        groupby = "evt.Meta.source_ip";
                        leakspeed = "1m";
                        capacity = 5;
                        blackhole = "5m";
                        reprocess = true;
                        labels = {
                            service = "lldap";
                            behavior = "generic:bruteforce";
                            classification = [ "attack.T1110" ];
                            label = "LLDAP brute force";
                            spoofable = 0;
                            confidence = 3;
                            remediation = true;
                        };
                    }
                ];
            };
            hub = {
                collections = [
                    "LePresidente/authelia" # Authelia brute force detection
                    "crowdsecurity/caddy" # Caddy brute force detection
                    "crowdsecurity/linux" # Core Linux support (includes SSH)
                ];
                parsers = [
                    "crowdsecurity/sshd-success-logs" # Detect successful SSH logins
                    "crowdsecurity/whitelists" # Prevent banning self (e.g., private IPs)
                ];
            };
        };
        crowdsec-firewall-bouncer = {
            enable = true;
            settings.api_url = "http://127.0.0.1:8080";
        };
    };

    # Activation may restart registration while CrowdSec itself remains up.
    # Wait for setup to create CAPI credentials before invoking cscli.
    systemd.services.crowdsec-firewall-bouncer-register = {
        after = [ "crowdsec-setup.service" ];
        requires = [ "crowdsec-setup.service" ];
    };

    # The module's privileged pre-start cannot resolve a DynamicUser by name
    # on the first boot. systemd has already assigned the configuration
    # directory its numeric UID, so copy that ownership to its contents.
    systemd.services.crowdsec-setup.serviceConfig = {
        ExecStartPre = lib.mkForce [
            "+${lib.getExe' pkgs.coreutils "chown"} --reference=/etc/crowdsec -R /etc/crowdsec"
            "+${lib.getExe' pkgs.coreutils "chmod"} 750 -R /etc/crowdsec"
        ];
        # Hub updates can be temporarily rejected by the CDN. Retry with
        # enough backoff to avoid turning a transient error into rate limiting.
        Restart = "on-failure";
        RestartSec = "15min";
    };

    sops.secrets."haddock/crowdsec/enroll_key".restartUnits = [
        "crowdsec-setup.service"
    ];

}
