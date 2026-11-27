{ pkgs, ... }:

{
    services.resolved.enable = false;

    services.unbound = {
        enable = true;
        package = pkgs.unbound.override {
            withSystemd = true;
            withRedis = true;
        };
        settings = {
            server = {
                interface = [
                    "127.0.0.1"
                    "::1"
                ];
                access-control = [
                    "127.0.0.0/8 allow"
                    "::1/128 allow"
                ];

                # https://continuwuity.org/guides/dns.html#unbound
                rrset-cache-size = "512M";
                msg-cache-size = "256M";
                discard-timeout = "4800";

                module-config = ''"validator cachedb iterator"'';

                # Avoid using up application ports
                outgoing-port-avoid = "32768-60999";
            };
            cachedb = {
                backend = "redis";
                redis-server-path = "/run/redis-haddock/redis.sock";
                redis-logical-db = 0;
                redis-expire-records = true;
            };
            remote-control.control-enable = true;
        };
    };

    users.users.unbound.extraGroups = [ "redis-haddock" ];

    systemd.services.unbound = {
        after = [ "redis-haddock.service" ];
        wants = [ "redis-haddock.service" ];
        serviceConfig.LimitNOFILE = 131072;
    };
}
