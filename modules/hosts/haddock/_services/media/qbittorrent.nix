# Setup based on https://trash-guides.info/Hardlinks/How-to-setup-for/Native/#torrent-clients

{
    config,
    lib,
    pkgs,
    ...
}:

let
    inherit (lib) getExe;
    inherit (lib.local.caddy) authReverseProxy';

    cfg = config.nixflix.torrentClients.qbittorrent;
    netns = cfg.vpn.namespace;
in
{
    nixflix.torrentClients.qbittorrent = {
        enable = true;
        webuiPort = 8083;
        torrentingPort = 4096;
        downloadsDir = "/mnt/media/data/torrents";
        # Match the existing download layout
        categories = {
            radarr = "/mnt/media/data/torrents/movies";
            sonarr = "/mnt/media/data/torrents/tv";
        };
        serverConfig = {
            BitTorrent.Session = {
                ## Limits
                # 80% of max speed in the VPN
                GlobalDLSpeedLimit = 432000;
                GlobalUPSpeedLimit = 184000;
                # http://infinite-source.de/az/az-calc.html
                MaxConnections = 1200;
                MaxConnectionsPerTorrent = 111;
                MaxUploads = 14;
                MaxUploadsPerTorrent = 14;
                ## Automatic torrent management
                DisableAutoTMMByDefault = false;
                DisableAutoTMMTriggers = {
                    CategorySavePathChanged = false;
                    DefaultSavePathChanged = false;
                };
                ## Misc.
                BTProtocol = "TCP";
                Preallocation = true;
                QueueingSystemEnabled = false;
                ReannounceWhenAddressChanged = true;
            };
            Core.AutoDeleteAddedTorrentFile = "IfAdded";
            LegalNotice.Accepted = true;
            Meta.MigrationVersion = 6;
            Network.PortForwardingEnabled = false;
            Preferences = {
                General.Locale = "en";
                WebUI = {
                    # I have Authelia in front of qBittorrent, so WebUI login is unnecessary
                    AuthSubnetWhitelist = "0.0.0.0/0";
                    AuthSubnetWhitelistEnabled = true;
                    HostHeaderValidation = false;
                    CSRFProtection = false;
                };
            };
        };
    };

    services.caddy.virtualHosts."torrent.haddock.cc".extraConfig =
        authReverseProxy' config.vpnNamespaces.${netns}.namespaceAddress
            cfg.webuiPort;

    systemd.services = {
        # Automatically update the qBittorrent torrenting port with the one forwarded in ProtonVPN
        qbittorrent-vpn-port-update = {
            enable = true;
            description = "Automatically update the qBittorrent torrenting port with the one forwarded in ProtonVPN";
            after = [ "qbittorrent.service" ];
            # Follow qBittorrent's lifecycle: stop with it, and (re)start whenever it starts,
            # since a fresh qBittorrent needs its forwarded port set again.
            bindsTo = [ "qbittorrent.service" ];
            partOf = [ "qbittorrent.service" ];
            wantedBy = [
                "multi-user.target"
                "qbittorrent.service"
            ];
            environment = {
                # The VPN connection interface
                VPN_INTERFACE = "${netns}0";
                QBITTORRENT_WEBUI_HOST = cfg.connectionAddress;
                QBITTORRENT_WEBUI_PORT = toString cfg.webuiPort;
                QBITTORRENT_WEBUI_USERNAME = "admin";
                QBITTORRENT_WEBUI_PASSWORD = "adminadmin";
                INITIAL_DELAY_SEC = "10";
                CHECK_INTERVAL_SEC = "60";
                ERROR_INTERVAL_SEC = "5";
                ERROR_INTERVAL_COUNT = "5";
            };
            serviceConfig = {
                Type = "simple";
                ExecStart = getExe pkgs.local.qbittorrent-vpn-port-update;
            };
            vpnConfinement = {
                enable = true;
                vpnNamespace = netns;
            };
        };
        # Keep my MyAnonaMouse seedbox session on the VPN's IP
        mousehole = {
            description = "Mousehole, MyAnonaMouse seedbox IP updater";
            wantedBy = [ "multi-user.target" ];
            environment = {
                # Used only until the state file holds a (rotated) cookie.
                MOUSEHOLE_SEED_COOKIE_FILE = "%d/mam_id";
                # The web UI is only reachable inside the VPN namespace and isn't forwarded.
                MOUSEHOLE_INSECURE_ALLOW_NO_AUTH = "true";
            };
            serviceConfig = {
                Type = "simple";
                ExecStart = getExe pkgs.local.mousehole;
                Restart = "on-failure";
                StateDirectory = "mousehole";
                DynamicUser = true;
                LoadCredential = "mam_id:${config.sops.secrets."haddock/mousehole/id".path}";
            };
            vpnConfinement = {
                enable = true;
                vpnNamespace = netns;
            };
        };
    };

    # A MAM session with dynamic seedbox updates enabled
    sops.secrets."haddock/mousehole/id" = { };
}
