{ versions, patch }:

# PengVIn calls vk*PENGVIN entry points that only this patched RADV answers,
# so it needs its own driver rather than the system one. The patch is written
# against Mesa 26.3.1, so that exact version is pinned rather than following
# the Mesa that nixpkgs ships.
(versions.mesa."26.3.1".override {
    vulkanDrivers = [ "amd" ];
    withValgrind = false;
}).overrideAttrs
    (old: {
        pname = "pengvin-mesa";
        patches = (old.patches or [ ]) ++ [ patch ];
    })
