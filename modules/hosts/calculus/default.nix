{ den, ... }:
{
    den.aspects.calculus = {
        provides.to-users.includes = with den.aspects; [
            # Profiles
            common
            gui
            gaming

            # Desktop
            desktops._.gnome

            # System
            (system._.boot { })

            # Hardware
            hardware._.audio

            # Services
            services._.earlyoom

            # GUI apps
            programs._.discord
            programs._.element-desktop
            programs._.firefox
            programs._.mpv
            programs._.wezterm

            # Gaming
            programs._.mangohud
            programs._.pengvin
            services._.joystickwake
            services._.ludusavi
        ];

        nixos = {
            # Records decoded CPU, memory and PCIe hardware errors
            hardware.rasdaemon.enable = true;
            services.openssh.enable = true;
            time.timeZone = "America/Los_Angeles";
            networking.networkmanager.enable = true;

            # https://wiki.nixos.org/wiki/FAQ/When_do_I_update_stateVersion
            system.stateVersion = "23.11";
        };

        provides.shane = {
            user.extraGroups = [ "wheel" ];
            nixos = {
                services.gnome.gnome-remote-desktop.enable = true;
            };
            homeManager =
                { pkgs, ... }:
                {
                    dconf.settings = {
                        "org/gnome/desktop/interface" = {
                            color-scheme = "prefer-dark";
                        };
                        "org/gnome/settings-daemon/plugins/power" = {
                            sleep-inactive-ac-type = "nothing";
                            sleep-inactive-ac-timeout = 0;
                        };
                        "org/gnome/shell" = {
                            disable-user-extensions = false;
                            enabled-extensions = with pkgs.gnomeExtensions; [
                                dash-to-dock.extensionUuid
                            ];
                        };
                    };

                    programs.gnome-shell.extensions = [
                        { package = pkgs.gnomeExtensions.dash-to-dock; }
                    ];

                    home.packages = with pkgs; [
                        dconf-editor
                    ];
                };
        };
    };
}
