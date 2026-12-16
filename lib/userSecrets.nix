{ commonSecrets, lib, ... }:

rec {
    # sops key for a per-user secret, e.g. `users/cassidy/dav/password`.
    key = user: name: "users/${user}/${name}";

    # `sops.secrets` entries for per-user secrets, readable by that user and
    # stored in the private config's common sops file.
    declare =
        user: names:
        lib.genAttrs (map (key user) names) (_: {
            sopsFile = commonSecrets.file;
            owner = user;
        });

    # Runtime path of a per-user secret, given the host's `osConfig`.
    path =
        osConfig: user: name:
        osConfig.sops.secrets.${key user name}.path;
}
