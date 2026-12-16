{ mesa, patch }:

# PengVIn calls vk*PENGVIN entry points that only this patched RADV answers,
# so it needs its own driver rather than the system one. The patch is written
# against the Mesa tag that nixpkgs ships.
(mesa.override {
    vulkanDrivers = [ "amd" ];
    withValgrind = false;
}).overrideAttrs
    (old: {
        pname = "pengvin-mesa";
        patches = (old.patches or [ ]) ++ [ patch ];
    })
