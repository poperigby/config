{ den, ... }:
{
    den.aspects.cassidy = {
        includes = [
            den._.primary-user
            (den._.user-shell "fish")
            den.aspects.programs._.atuin
            den.aspects.programs._.radicle
        ];

        user =
            {
                config,
                privateInfo,
                ...
            }:
            {
                hashedPasswordFile = config.sops.secrets."users/cassidy/password".path;
                description = privateInfo.cassidy.name;
            };

        nixos =
            { lib, ... }:
            {
                sops.secrets = lib.local.commonSecrets.declare {
                    "users/cassidy/password".neededForUsers = true;
                };
            };

    };

    den.aspects.cassidy-accounts = {
        # Mail, calendar, and contact account definitions for hosts that use them.
        homeManager =
            {
                lib,
                osConfig,
                privateInfo,
                ...
            }:
            let
                secretPath = lib.local.userSecrets.path osConfig "cassidy";
            in
            {
                accounts = {
                    calendar.accounts.cassidy.remote = {
                        type = "caldav";
                        url = "https://dav.haddock.cc/caldav/principal/cassidy/default/";
                        userName = "cassidy";
                        passwordCommand = "cat " + secretPath "dav/password";
                    };
                    contact.accounts.cassidy.remote = {
                        type = "carddav";
                        url = "https://dav.haddock.cc/carddav/principal/cassidy/default/";
                        userName = "cassidy";
                        passwordCommand = "cat " + secretPath "dav/password";
                    };
                    email.accounts.cassidy = rec {
                        primary = true;

                        realName = privateInfo.poperigby.name;
                        address = privateInfo.poperigby.email;
                        aliases = [
                            {
                                realName = privateInfo.cassidy.name;
                                address = privateInfo.cassidy.email;
                            }
                        ];
                        passwordCommand = "cat " + secretPath "email/password";

                        userName = address;
                        imap = {
                            host = "imap.mailbox.org";
                            port = 993;
                        };
                        smtp = {
                            host = "smtp.mailbox.org";
                            port = 465;
                        };
                    };
                };

            };

        nixos =
            { lib, ... }:
            {
                sops.secrets = lib.local.userSecrets.declare "cassidy" [
                    "email/password"
                    "dav/password"
                ];
            };
    };
}
