{
    config,
    pkgs,
    ...
}:

let
    # scale_vulkan requires a shader compiler at build time.
    jellyfinFfmpeg = pkgs.jellyfin-ffmpeg.overrideAttrs (old: {
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.glslang ];
        configureFlags = old.configureFlags ++ [ "--enable-filter=scale_vulkan" ];
    });

    authority = "https://auth.haddock.cc";

    # https://github.com/AumGupta/abyss-jellyfin
    abyss = pkgs.fetchFromGitHub {
        owner = "AumGupta";
        repo = "abyss-jellyfin";
        rev = "2f809171ed7f3a34b5e78297608b5f2b63dd3f0f";
        hash = "sha256-geu5aysJjQCD5Qr6ec+KOwTG6wIeL8/SGZQgI+bkZZw=";
    };
in
{
    nixflix = {
        jellyfin = {
            enable = true;
            package = pkgs.jellyfin.override { jellyfin-ffmpeg = jellyfinFfmpeg; };
            apiKey._secret = config.sops.secrets."haddock/jellyfin/api_key".path;
            # Nixflix requires an administrator, and this doubles as the local break-glass account
            # if SSO is unavailable. Existing users are left alone while `mutable` is true.
            users.jellyfin-admin = {
                policy.isAdministrator = true;
                password._secret = config.sops.secrets."haddock/jellyfin/admin_password".path;
            };
            # Nixflix owns Jellyfin's branding and rewrites it on every rebuild, so the theme and the
            # SSO login button are both declared here and the plugin is told not to manage the button.
            branding = {
                customCss = ''
                    ${builtins.readFile "${abyss}/abyss.css"}

                    /* SSO login button */
                    .readOnlyContent:has(#oidc-sso-buttons){display:flex;flex-direction:column}
                    .readOnlyContent:has(#oidc-sso-buttons) .loginDisclaimerContainer{order:-1}
                    .loginDisclaimerContainer:has(#oidc-sso-buttons),
                    .loginDisclaimerContainer:has(#oidc-sso-buttons) .loginDisclaimer{display:block;width:100%;margin:0;padding:0}
                    #oidc-sso-buttons{width:100%;margin:0}
                    #oidc-sso-buttons a.oidc-sso-btn{display:flex;align-items:center;justify-content:center;width:100%;box-sizing:border-box;margin:0 0 .25em;padding:1.05em 1em;line-height:1;color:#fff;text-decoration:none;text-align:center}
                '';
                loginDisclaimer = ''
                    <div id="oidc-sso-buttons">
                      <a class="raised button-submit block emby-button oidc-sso-btn" target="_self" data-provider="authelia" href="/sso/OIDC/Start/authelia"><span>Authelia</span></a>
                    </div>
                '';
            };
            # https://github.com/aussierk/jellyfin-plugin-oidc
            plugins.SSO-OIDC-Authentication = {
                enable = true;
                config = {
                    # Build the OIDC redirect_uri from the public URL, not the proxied request's scheme and host
                    ServerBaseUrl = "https://media.haddock.cc";
                    # The login button is declared in `branding` above
                    ManageLoginButtonBranding = false;
                    # Accounts are created on first login, with access decided by role mappings
                    AutoCreateUsers = true;
                    # Existing local users with a matching username are taken over by SSO
                    MigrateLocalUsers = true;
                    DefaultRoleName = "user";
                    RoleMappings = [
                        {
                            RoleName = "lldap_admin";
                            IsAdmin = true;
                            EnableAllLibraries = true;
                        }
                        {
                            RoleName = "user";
                            EnableAllLibraries = true;
                        }
                    ];
                    Providers = [
                        {
                            ProviderId = "authelia";
                            DisplayName = "Authelia";
                            Authority = authority;
                            ClientId._secret = config.sops.secrets.jellyfin-oidc-client-id_jellyfin.path;
                            ClientSecretFile = config.sops.secrets."haddock/jellyfin/oidc_client_secret/jellyfin".path;
                            Scopes = "openid profile email groups";
                            RoleClaim = "groups";
                            # Pin Authelia's endpoints up front instead of trusting the first discovery
                            PinnedAuthority = authority;
                            PinnedIssuer = authority;
                            PinnedAuthorizeEndpoint = "${authority}/api/oidc/authorization";
                            PinnedTokenEndpoint = "${authority}/api/oidc/token";
                            PinnedUserInfoEndpoint = "${authority}/api/oidc/userinfo";
                            PinnedJwksUri = "${authority}/jwks.json";
                        }
                    ];
                };
            };
        };

        # The arrs run in the VPN namespace and can't reach Jellyfin on the host's loopback.
        # Jellyfin rescans its libraries on its own instead.
        notif.jellyfin = {
            sonarr.enable = false;
            radarr.enable = false;
        };
    };

    services = {
        caddy.virtualHosts."media.haddock.cc".extraConfig = ''
            # Jellyfin uses its own non-standard `MediaBrowser` Authorization
            # scheme. Do not send that header to Authelia: recent Authelia
            # versions reject unknown schemes instead of falling back to the
            # session cookie. `forward_auth` operates on a cloned request, so
            # the original Authorization header is still sent to Jellyfin.
            forward_auth :9091 {
                uri /api/authz/forward-auth
                header_up -Authorization
                copy_headers Remote-User Remote-Groups Remote-Email Remote-Name
            }
            reverse_proxy :8096
        '';
        authelia.oidcClients.haddock = [
            {
                client_name = "Jellyfin";
                client_id = config.sops.placeholder.jellyfin-oidc-client-id_authelia;
                client_secret = config.sops.placeholder."haddock/jellyfin/oidc_client_secret/authelia";
                public = false;
                authorization_policy = "one_factor";
                require_pkce = true;
                pkce_challenge_method = "S256";
                redirect_uris = [ "https://media.haddock.cc/sso/OIDC/Callback/authelia" ];
                scopes = [
                    "openid"
                    "profile"
                    "email"
                    "groups"
                ];
                userinfo_signed_response_alg = "none";
                token_endpoint_auth_method = "client_secret_basic";
            }
        ];
    };

    # Enable hardware acceleration
    hardware.graphics.enable = true;

    environment.systemPackages = [
        # Needed for hardware acceleration
        jellyfinFfmpeg
    ];

    users.users.jellyfin.extraGroups = [
        # Let's Jellyfin's user access rendering devices
        "render"
        "video"
    ];

    sops.secrets = {
        "haddock/jellyfin/api_key" = { };
        "haddock/jellyfin/admin_password" = { };
        jellyfin-oidc-client-id_jellyfin.key = "haddock/jellyfin/oidc_client_id";
        jellyfin-oidc-client-id_authelia = {
            key = "haddock/jellyfin/oidc_client_id";
            owner = "authelia-haddock";
        };
        # Read by the plugin directly, so the secret stays out of its config file
        "haddock/jellyfin/oidc_client_secret/jellyfin".owner = "jellyfin";
        "haddock/jellyfin/oidc_client_secret/authelia".owner = "authelia-haddock";
    };
}
