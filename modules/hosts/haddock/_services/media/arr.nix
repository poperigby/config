{ config, lib, ... }:

let
    inherit (lib.local.caddy) authReverseProxy authReverseProxy';

    inherit (config) nixflix;

    # Authelia handles authentication in front of every *arr app
    externalAuth = {
        authenticationMethod = "external";
        authenticationRequired = "enabled";
        username = null;
        password = null;
    };

    secret = name: {
        _secret = config.sops.secrets."haddock/${name}".path;
    };
in
{
    nixflix = {
        # Manage indexers and sync them with *arr apps
        prowlarr = {
            enable = true;
            # Run in the VPN namespace so it has the same IP as qBittorrent
            vpn.enable = true;
            config = {
                apiKey = secret "prowlarr/api_key";
                hostConfig = externalAuth;
                # Nixflix deletes any indexer that is not listed here
                indexers = [
                    {
                        name = "Aither";
                        schemaName = "Aither (API)";
                        apiKey = secret "prowlarr/indexers/aither/api_key";
                        priority = 1;
                        freeleech = true;
                        single_file_release_use_filename = true;
                        sort = 0;
                        type = 1;
                    }
                    {
                        name = "Blutopia";
                        schemaName = "Blutopia (API)";
                        # The API token needs the Search and Download scopes. Search alone is rejected.
                        apiKey = secret "prowlarr/indexers/blutopia/api_key";
                        priority = 1;
                        freeleech = true;
                        single_file_release_use_filename = true;
                        sort = 0;
                        type = 1;
                    }
                    {
                        name = "LST";
                        apiKey = secret "prowlarr/indexers/lst/api_key";
                        priority = 1;
                        freeleech = true;
                        single_file_release_use_filename = true;
                        sort = 0;
                        type = 1;
                    }
                    {
                        name = "Milkie";
                        apiKey = secret "prowlarr/indexers/milkie/api_key";
                        priority = 3;
                    }
                    {
                        name = "MyAnonamouse";
                        # Prowlarr's schema for this indexer defaults to disabled
                        enable = true;
                        priority = 1;
                        mamId = secret "prowlarr/indexers/myanonamouse/id";
                        useFreeleechWedge = true;
                        searchType = 0;
                    }
                    {
                        name = "RetroFlix";
                        enable = true;
                        priority = 2;
                        email = secret "prowlarr/indexers/retroflix/email";
                        password = secret "prowlarr/indexers/retroflix/password";
                    }
                ];
            };
        };

        # Requests
        # Waiting on upstream OIDC support: https://github.com/seerr-team/seerr/pull/2715
        # seerr = {
        #     enable = true;
        #     vpn.enable = false;
        #     apiKey = secret "seerr/api_key";
        # };

        # Sync TRaSH Guides quality profiles and custom formats into Radarr and Sonarr
        recyclarr = {
            enable = true;
            radarrQuality = "4K";
            sonarrQuality = "4K";
        };

        # Library maintenance
        maintainerr = {
            enable = true;
        };

        # Movies
        radarr = {
            enable = true;
            vpn.enable = true;
            config = {
                apiKey = secret "radarr/api_key";
                hostConfig = externalAuth;
            };
        };

        # TV shows
        sonarr = {
            enable = true;
            vpn.enable = true;
            config = {
                apiKey = secret "sonarr/api_key";
                hostConfig = externalAuth;
            };
        };
    };

    services = {
        # Subtitles
        bazarr = {
            enable = true;
            group = "media";
        };

        caddy.virtualHosts = {
            "subtitles.haddock.cc".extraConfig = authReverseProxy config.services.bazarr.settings.general.port;
            "cleanup.haddock.cc".extraConfig = authReverseProxy nixflix.maintainerr.port;
            # "request.haddock.cc".extraConfig = authReverseProxy nixflix.seerr.port;

            # VPN confined
            "indexers.haddock.cc".extraConfig =
                authReverseProxy' nixflix.prowlarr.connectionAddress nixflix.prowlarr.config.hostConfig.port;
            "movies.haddock.cc".extraConfig =
                authReverseProxy' nixflix.radarr.connectionAddress nixflix.radarr.config.hostConfig.port;
            "tv.haddock.cc".extraConfig =
                authReverseProxy' nixflix.sonarr.connectionAddress nixflix.sonarr.config.hostConfig.port;
        };
    };

    sops.secrets = {
        "haddock/prowlarr/api_key" = { };
        "haddock/prowlarr/indexers/aither/api_key" = { };
        "haddock/prowlarr/indexers/blutopia/api_key" = { };
        "haddock/prowlarr/indexers/lst/api_key" = { };
        "haddock/prowlarr/indexers/milkie/api_key" = { };
        "haddock/prowlarr/indexers/myanonamouse/id" = { };
        "haddock/prowlarr/indexers/retroflix/email" = { };
        "haddock/prowlarr/indexers/retroflix/password" = { };
        "haddock/radarr/api_key" = { };
        "haddock/sonarr/api_key" = { };
        # "haddock/seerr/api_key" = { };
    };
}
