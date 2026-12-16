{ inputs, lib, ... }:

rec {
    # The private config's common sops file, shared by every host.
    file = inputs.private-config.commonSopsFile;

    # `sops.secrets` entries for secrets stored in the common sops file. Each
    # name is the secret's key in that file unless its options set `key`.
    declare = lib.mapAttrs (_: options: { sopsFile = file; } // options);

    # Runtime path of a common secret, given the host's `osConfig`.
    path = osConfig: name: osConfig.sops.secrets.${name}.path;
}
