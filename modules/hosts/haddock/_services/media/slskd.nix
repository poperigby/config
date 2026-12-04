{
    config,
    lib,
    pkgs,
    ...
}:

let
    inherit (lib) getExe mkOverride;
    inherit (lib.local.caddy) authReverseProxy';

    slskd = config.nixflix.slskd;

    secret = name: {
        _secret = config.sops.secrets."haddock/slskd/${name}".path;
    };
in
{
    nixflix.slskd = {
        enable = true;

        downloadsDir = "/mnt/media/data/soulseek";

        username = "admin";
        password = secret "admin_password";
        apiKey = secret "api_key";

        # Own namespace: ProtonVPN forwards one port per WireGuard session, so sharing "wg" with
        # qBittorrent would hand both clients the same port.
        vpn = {
            enable = true;
            namespace = "slskdvp";
        };

        reverseProxy.expose = false;

        settings = {
            soulseek = {
                username = "PopeRigby";
                password = secret "soulseek_password";
            };

            web.authentication.disabled = true;
        };
    };

    # nixpkgs forces this to false (priority 50); the port update service needs the options API.
    services.slskd.settings.remote_configuration = mkOverride 40 true;

    vpnNamespaces.slskdvp = {
        enable = true;
        wireguardConfigFile = config.sops.templates.wireguard-slskd-config-file.path;
        # Subnets distinct from the default namespace (192.168.15.0/24)
        namespaceAddress = "192.168.16.1";
        bridgeAddress = "192.168.16.5";
        namespaceAddressIPv6 = "fd93:9701:1d01::2";
        bridgeAddressIPv6 = "fd93:9701:1d01::1";
        # Only Caddy reaches slskd, through the bridge
        allowedIngress = [ ];
    };

    services.caddy.virtualHosts."soul.haddock.cc".extraConfig =
        authReverseProxy' slskd.connectionAddress slskd.settings.web.port;

    systemd.services.slskd-vpn-port-update = {
        description = "ProtonVPN port forwarding for slskd";
        after = [
            "${slskd.vpn.namespace}.service"
            "slskd.service"
        ];
        requires = [
            "${slskd.vpn.namespace}.service"
            "slskd.service"
        ];
        wantedBy = [ "multi-user.target" ];
        environment = {
            SLSKD_HOST = "http://${slskd.connectionAddress}:${toString slskd.settings.web.port}";
            SLSKD_API_KEY_FILE = config.sops.secrets."haddock/slskd/api_key".path;
            WG_NAMESPACE = slskd.vpn.namespace;
        };
        serviceConfig = {
            Type = "simple";
            Restart = "on-failure";
            RestartSec = "5s";
            ExecStart = getExe pkgs.local.slskd-vpn-port-update;

        };

    };

    sops = {
        templates.wireguard-slskd-config-file.content = # ini
            ''
                [Interface]
                # Key for Haddock slskd
                # NAT-PMP (Port Forwarding) = on
                PrivateKey = ${config.sops.placeholder."haddock/protonvpn/slskd_private_key"}
                Address = 10.2.0.2/32, 2a07:b944::2:2/128
                DNS = 10.2.0.1, 2a07:b944::2:1

                [Peer]
                # US-CA#251
                PublicKey = l7w86I7WktXeH5okV0/c/NW14hfDiAqrkZ33MBJAmyE=
                AllowedIPs = 0.0.0.0/0, ::/0
                Endpoint = 146.70.174.242:51820
                PersistentKeepalive = 25
            '';

        secrets = {
            "haddock/slskd/admin_password" = { };
            "haddock/slskd/api_key" = { };
            "haddock/slskd/soulseek_password" = { };
            "haddock/protonvpn/slskd_private_key" = { };
        };
    };
}
