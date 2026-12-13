{
    config,
    privateInfo,
    pkgs,
    ...
}:

let
    cfg = config.services.caddy;
in
{
    services.caddy = {
        enable = true;
        package = pkgs.caddy.withPlugins {
            plugins = [
                "github.com/caddy-dns/porkbun@v0.3.1"
                "github.com/mholt/caddy-l4@v0.1.0"
            ];
            hash = "sha256-KRFNn1yeoPr5BusmDnr7Gr1D32uOtImnB7EMK+MOKn0=";
        };
        email = privateInfo.poperigby.email;
        globalConfig = # caddy
            ''
                # Check DNS-01 propagation against public resolvers. Local
                # Unbound caches the wildcard CNAME for the challenge name, so
                # it can't see the TXT record while that entry is cached.
                cert_issuer acme {
                    dns porkbun {
                        api_key {env.PORKBUN_API_KEY}
                        api_secret_key {env.PORKBUN_API_SECRET_KEY}
                    }
                    resolvers 1.1.1.1 8.8.8.8
                }

                # Make the main log more human readable
                log stdout_logger {
                    output stdout
                    format console
                    exclude http.log.access
                }

                # Duplicate access logs from every HTTP virtual host into a
                # shared JSON file for CrowdSec to parse.
                log crowdsec {
                    include http.log.access
                    output file /var/log/caddy/crowdsec.log {
                        mode 0640
                    }
                    # Clients such as Jellyfin's web UI put credentials in query strings and
                    # custom headers, which Caddy doesn't redact on its own.
                    format filter {
                        wrap json
                        fields {
                            request>uri query {
                                replace api_key REDACTED
                                replace ApiKey REDACTED
                                replace apikey REDACTED
                                replace access_token REDACTED
                            }
                            request>headers>X-Emby-Token replace REDACTED
                            request>headers>X-Emby-Authorization replace REDACTED
                            request>headers>X-Mediabrowser-Token replace REDACTED
                        }
                    }
                }
            '';
    };

    # Allow HTTP/S, plus HTTP/3 over QUIC
    networking.firewall = {
        allowedTCPPorts = [
            80
            443
        ];
        allowedUDPPorts = [ 443 ];
    };

    # Read secrets into environment variables, that we can then reference with {env.<SECRET_NAME>}
    systemd.services.caddy.serviceConfig.EnvironmentFile = config.sops.templates.caddy-secrets.path;

    sops = {
        templates.caddy-secrets = {
            content = ''
                PORKBUN_API_KEY="${config.sops.placeholder."haddock/caddy/porkbun_api_key"}"
                PORKBUN_API_SECRET_KEY="${config.sops.placeholder."haddock/caddy/porkbun_api_secret_key"}"
            '';
            owner = cfg.user;
        };
        secrets = {
            "haddock/caddy/porkbun_api_key".owner = cfg.user;
            "haddock/caddy/porkbun_api_secret_key".owner = cfg.user;
        };
    };
}
