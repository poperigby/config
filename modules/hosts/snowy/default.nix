{ den, inputs, ... }:

{
    flake-file.inputs = {
        hushmic = {
            url = "github:crowquillx/hushmic-nix";
            inputs.nixpkgs.follows = "nixpkgs";
        };
        nix-flatpak.url = "github:gmodena/nix-flatpak";
    };

    den.aspects.snowy = {
        provides.to-users.includes = with den.aspects; [
            # Profiles
            common
            gaming

            # Desktop
            (desktops._.niri {
                wallpaper = ./wallpaper.jpg;
            })

            # System
            (system._.boot { secureBoot = true; })
            (services._.backups {
                paths =
                    let
                        cassidy = "/home/cassidy";
                    in
                    [
                        "/home/*/.local/state/backups"
                        # Modding setups
                        "${cassidy}/Games/Modding"
                    ];
                exclude =
                    let
                        cassidy = "/home/cassidy";
                    in
                    [
                        "${cassidy}/Games/Modding/Games/*/_download/"
                    ];
            })

            # Hardware
            hardware._.android
            hardware._.iphone
            hardware._.audio
            hardware._.bluetooth
            hardware._.corsair
            hardware._.printing

            # Services
            services._.cache
            services._.earlyoom
            services._.geolocation
            services._.smartd

            # Virtualization
            services._.virtualization
            services._.virt-manager

            # Development services
            services._.lspmux

            # GUI apps
            programs._.discord
            programs._.element-desktop
            programs._.firefox
            programs._.mpv
            programs._.wezterm
            programs._.thunderbird

            # Gaming
            gaming._.morrowind
            programs._.gpu-screen-recorder.niri
            (services._.ludusavi {
                settings = {
                    manifest.url = "https://raw.githubusercontent.com/mtkennerly/ludusavi-manifest/master/data/manifest.yaml";
                    roots = [
                        {
                            path = "~/.local/share/Steam";
                            store = "steam";
                        }
                        {
                            path = "~/.config/heroic";
                            store = "heroic";
                        }
                        {
                            path = "/mnt/ssd0/SteamLibrary";
                            store = "steam";
                        }
                        {
                            path = "/mnt/hdd0/SteamLibrary";
                            store = "steam";
                        }
                    ];
                    customGames = [
                        {
                            name = "OpenMW";
                            files = [ "~/.local/share/openmw/saves" ];
                        }
                        {
                            name = "GZDoom";
                            files = [ "~/.config/gzdoom/savegames" ];
                        }
                    ];
                    backup.path = "~/.local/state/backups/ludusavi";
                    restore.path = "~/.local/state/backups/ludusavi";
                };
            })
        ];

        nixos =
            { lib, ... }:
            {
                time.timeZone = "America/Los_Angeles";

                networking.networkmanager.enable = true;

                services = {
                    flatpak.enable = true;
                    openssh.enable = true;
                    postgresql = {
                        enable = true;
                        ensureUsers = [
                            {
                                name = "cassidy";
                                ensureClauses.superuser = true;
                            }
                            {
                                name = "root";
                                ensureClauses.superuser = true;
                            }
                        ];
                        authentication = lib.mkForce ''
                            # TYPE  DATABASE        USER            ADDRESS                 METHOD
                            local   all             all                                     peer
                            host    all             all             127.0.0.1/32            trust
                            host    all             all             ::1/128                 trust
                        '';
                    };
                };

                programs.coolercontrol.enable = true;

                virtualisation.docker.enable = true;

                boot = {
                    # The SysRq key filter intercepts Alt+Print, which gpu-screen-recorder binds
                    kernel.sysctl."kernel.sysrq" = 0;

                    # For installing Nestor configuration to SD card
                    binfmt = {
                        emulatedSystems = [ "aarch64-linux" ];
                        preferStaticEmulators = true;
                    };
                };

                nix.settings = {
                    extra-platforms = [ "aarch64-linux" ];
                    extra-substituters = [ "https://hushmic-nix.cachix.org" ];
                    extra-trusted-public-keys = [
                        "hushmic-nix.cachix.org-1:29j1XWTAAnb869spxlZ937ITJI9MCU1Wre+z7+1HJUM="
                    ];
                };

                # https://wiki.nixos.org/wiki/FAQ/When_do_I_update_stateVersion
                system.stateVersion = "23.11";
            };

        provides.cassidy = {
            includes = [ den.aspects.cassidy-accounts ];

            homeManager =
                {
                    inputs',
                    lib,
                    osConfig,
                    pkgs,
                    ...
                }:
                let
                    inherit (lib) getExe;

                    hushmic = inputs'.hushmic.packages.default;
                    steam = osConfig.programs.steam.package;

                    hushmicAutostart = pkgs.local.modifyDesktopEntry {
                        package = hushmic;
                        desktopFile = "hushmic.desktop";
                        outputFile = "hushmic-autostart-tray.desktop";
                        replace.Exec = "${getExe hushmic} --tray";
                    };
                    signalAutostart = pkgs.local.modifyDesktopEntry {
                        package = pkgs.signal-desktop;
                        desktopFile = "signal.desktop";
                        outputFile = "signal-start-in-tray.desktop";
                        replace.Exec = "${getExe pkgs.signal-desktop} --start-in-tray %U";
                    };
                    steamAutostart = pkgs.local.modifyDesktopEntry {
                        package = steam;
                        desktopFile = "steam.desktop";
                        outputFile = "steam-silent-autostart.desktop";
                        replace.Exec = "${getExe steam} -silent";
                    };
                in
                {
                    imports = [ inputs.nix-flatpak.homeManagerModules.nix-flatpak ];

                    wayland.windowManager.niri.settings._children = [
                        {
                            output = {
                                _args = [ "Dell Inc. AW2726DM 13G77H4" ];
                                mode = "2560x1440@239.970";
                                position._props = {
                                    x = 2560;
                                    y = 0;
                                };
                                focus-at-startup = { };
                            };
                        }
                        {
                            output = {
                                _args = [ "GIGA-BYTE TECHNOLOGY CO., LTD. M27Q 21070B005868" ];
                                mode = "2560x1440@169.831";
                                position._props = {
                                    x = 0;
                                    y = 0;
                                };
                            };
                        }
                        {
                            window-rule._children = [
                                {
                                    match._props = {
                                        app-id = "^firefox$";
                                        at-startup = true;
                                    };
                                }
                                { open-on-output = "GIGA-BYTE TECHNOLOGY CO., LTD. M27Q 21070B005868"; }
                            ];
                        }
                        {
                            window-rule._children = [
                                {
                                    match._props = {
                                        app-id = "^thunderbird$";
                                        at-startup = true;
                                    };
                                }
                                { open-on-output = "GIGA-BYTE TECHNOLOGY CO., LTD. M27Q 21070B005868"; }
                            ];
                        }
                    ];

                    programs.noctalia.settings = {
                        bar.default.monitor.left = {
                            match = "M27Q";
                            start = [ "taskbar" ];
                            center = [ "clock" ];
                            end = [ ];
                        };
                        control_center = {
                            hidden_tabs = [
                                "audio"
                                "system"
                                "power"
                                "network"
                                "bluetooth"
                                "notifications"
                            ];
                            shortcuts = [
                                { type = "wifi"; }
                                { type = "bluetooth"; }
                                { type = "caffeine"; }
                                { type = "notification"; }
                            ];
                        };
                        # Only the wallpaper on the M27Q while locked
                        lockscreen_widgets.widget."lockscreen-login-box@DP-2" = {
                            type = "login_box";
                            output = "DP-2";
                            enabled = false;
                        };
                    };

                    xdg.autostart = {
                        enable = true;
                        entries =
                            let
                                inherit (lib.local.desktop) filePath' filePath;
                            in
                            (with pkgs; [
                                (filePath firefox)
                                (filePath thunderbird)
                                (filePath' hushmicAutostart "hushmic-autostart-tray")
                                (filePath' signalAutostart "signal-start-in-tray")
                                (filePath' steamAutostart "steam-silent-autostart")
                            ]);
                    };

                    services.flatpak = {
                        enable = true;
                        uninstallUnmanaged = true;
                        packages = [
                            "com.usebottles.bottles"
                            rec {
                                appId = "com.hypixel.HytaleLauncher";
                                sha256 = "sha256-pMZyFtwlGTvCcClvK/dr42+Kvv6ZPhRCgH3iGTgxxHI=";
                                bundle = "${pkgs.fetchurl {
                                    url = "https://launcher.hytale.com/builds/release/linux/amd64/hytale-launcher-latest.flatpak";
                                    inherit sha256;
                                }}";
                            }
                        ];
                    };

                    home =
                        let
                            blender = pkgs.pkgsRocm.blender;
                        in
                        {
                            packages =
                                with pkgs;
                                [
                                    dbeaver-bin
                                    er-patcher
                                    graphite
                                    imhex
                                    local.kcd-mod-manager
                                    prusa-slicer
                                    qbittorrent
                                ]
                                ++ [
                                    blender
                                    hushmic
                                ];
                        };
                };

        };
    };
}
