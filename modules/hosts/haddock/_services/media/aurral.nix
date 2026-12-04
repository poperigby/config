{ config, ... }:

let
    domain = "music.haddock.cc";

    inherit (config) nixflix;

    secret = name: {
        _secret = config.sops.secrets."haddock/${name}".path;
    };
in
{
    nixflix.aurral = {
        enable = true;
        # Caddy is configured below rather than through Nixflix's reverse proxy
        reverseProxy.expose = false;
        apiKey = secret "aurral/api_key";
        settings.users.admin = {
            role = "admin";
            mutable = false;
            password = secret "aurral/admin_password";
        };
        # Aurral handles authentication itself through Authelia
        oidc = {
            enable = true;
            issuer = "https://auth.haddock.cc";
            clientId = secret "aurral/oidc_client_id/aurral";
            clientSecret = secret "aurral/oidc_client_secret/aurral";
            # Nixflix derives the default from its own reverse proxy, which isn't in use
            redirectUri = "https://${domain}/sso/callback";
            logoutUrl = "https://auth.haddock.cc/logout";
            domain = "https://auth.haddock.cc";
        };
    };

    services = {
        caddy.virtualHosts.${domain}.extraConfig = # caddy
            ''
                # Password-based sign-in is only reachable from the LAN. Remote users sign in through SSO.
                # Subsonic clients authenticate with a password too, and aren't covered by Aurral's sign-in rate limit.
                @password_auth {
                    path /api/auth/login /api/auth/pair /rest /rest/*
                    not remote_ip 192.168.1.0/24
                }
                respond @password_auth 403

                reverse_proxy ${nixflix.aurral.connectionAddress}:${toString nixflix.aurral.port}
            '';

        # https://www.authelia.com/integration/openid-connect/clients/
        authelia.oidcClients.haddock = [
            {
                client_name = "Aurral";
                client_id = config.sops.placeholder."haddock/aurral/oidc_client_id/authelia";
                client_secret = config.sops.placeholder."haddock/aurral/oidc_client_secret/authelia";
                authorization_policy = "one_factor";
                redirect_uris = [ "https://${domain}/sso/callback" ];
                scopes = [
                    "openid"
                    "profile"
                    "email"
                ];
            }
        ];
    };

    sops.secrets = {
        "haddock/aurral/api_key" = { };
        "haddock/aurral/admin_password" = { };
        # The same ID and secret are shared by Aurral and Authelia, which need different owners
        "haddock/aurral/oidc_client_id/aurral".key = "haddock/aurral/oidc_client_id";
        "haddock/aurral/oidc_client_id/authelia" = {
            key = "haddock/aurral/oidc_client_id";
            owner = "authelia-haddock";
        };
        "haddock/aurral/oidc_client_secret/aurral" = { };
        "haddock/aurral/oidc_client_secret/authelia".owner = "authelia-haddock";
    };
}
