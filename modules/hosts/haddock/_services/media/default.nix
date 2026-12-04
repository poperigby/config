{ config, ... }:

{
    nixflix = {
        enable = true;

        # Layout follows TRaSH Guides so hardlinks work: https://trash-guides.info/Hardlinks/How-to-setup-for/Native/
        mediaDir = "/mnt/media/data/media";
        downloadsDir = "/mnt/media/data/torrents";

        # Automatically configures download clients in each Starr service
        downloadarr.enable = true;

        postgres.enable = true;

        # slskd = {
        #     enable = true;
        #
        # };

        # Prowlarr and qBittorrent share the VPN's IP, which matters for private trackers
        vpn = {
            enable = true;
            wgConfFile = config.sops.templates.wireguard-config-file.path;
            # Nothing on the LAN can reach the confined apps directly. Authelia is the only way in, through Caddy.
            allowedIngress = [ ];
        };
    };

    systemd.tmpfiles.rules = [
        # Let the media group traverse into the library
        "d /mnt/media/data 2775 root media -"
        # Give new files group read/write access. This ACL is inherited, avoiding
        # an expensive recursive walk of the media library on every activation.
        "a+ /mnt/media/data - - - - d:g::rwX"
    ];

    sops = {
        templates.wireguard-config-file.content = # ini
            ''
                [Interface]
                # Key for Haddock
                # Bouncing = 0
                # NetShield = 1
                # Moderate NAT = off
                # NAT-PMP (Port Forwarding) = on
                # VPN Accelerator = off
                PrivateKey = ${config.sops.placeholder."haddock/protonvpn/private_key"}
                Address = 10.2.0.2/32, 2a07:b944::2:2/128
                DNS = 10.2.0.1, 2a07:b944::2:1

                [Peer]
                # US-CA#251
                PublicKey = l7w86I7WktXeH5okV0/c/NW14hfDiAqrkZ33MBJAmyE=
                AllowedIPs = 0.0.0.0/0, ::/0
                Endpoint = 146.70.174.242:51820

                # Uncomment the following line (delete the # symbol) to connect to Proton VPN using IPv6.
                # Endpoint = [2a0d:5600:8:113::10]:51820
                PersistentKeepalive = 25
            '';
        secrets."haddock/protonvpn/private_key" = { };
    };
}
