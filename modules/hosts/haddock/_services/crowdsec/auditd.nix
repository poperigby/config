{ ... }:

{
    services.crowdsec = {
        # Read audit logs written by auditd.
        extraGroups = [ "audit" ];
        hub = {
            collections = [ "crowdsecurity/auditd" ]; # Post-exploit auditd monitoring
            postoverflows = [
                "crowdsecurity/auditd-nix-wrappers-whitelist-process" # Ignore benign Nix wrapper execs
            ];
        };
        settings = {
            acquisitions = [
                {
                    labels.type = "auditd";
                    filenames = [ "/var/log/audit/*.log" ];
                }
            ];
            parsers.s02Enrich = [
                {
                    name = "local/auditd-nix-store-whitelist-process";
                    description = "Whitelist Nix store executables that no behavioural scenario inspects";
                    filter = "evt.Meta.log_type == 'execve'";
                    whitelist = {
                        # Post-exploitation scenarios look for trusted tools
                        # being misused, and on NixOS those tools always run
                        # from the store. Their executions must reach the
                        # buckets; every other store executable is dropped.
                        # coreutils is a single multicall binary, so tools
                        # such as rm and base64 are identified by comm (the
                        # invoked name) rather than by the executable path.
                        reason = "Executable is in the Nix store and is not a monitored tool";
                        expression = [
                            "evt.Meta.exe startsWith '/nix/store/' && !(evt.Meta.exe matches '/bin/(base64|bash|curl|dash|pgrep|pkill|perl|python[0-9.]*|rm|sh|wget|zsh)$' || evt.Meta.comm matches '^(base64|bash|curl|dash|pgrep|pkill|perl|python[0-9.]*|rm|sh|wget|zsh)$')"
                        ];
                    };
                }
                {
                    name = "local/auditd-nix-build-sandbox-whitelist-process";
                    description = "Whitelist executables run by Nix build users";
                    filter = "evt.Meta.log_type == 'execve'";
                    whitelist = {
                        # Builds run inside the sandbox and routinely invoke
                        # shells, rm, curl and helpers compiled under /build
                        # (e.g. Mage's cached magefile binary).
                        reason = "Executable is run by a Nix build user";
                        expression = [
                            "evt.Meta.str_UID matches '^nixbld[0-9]+$'"
                        ];
                    };
                }
                {
                    name = "local/auditd-nixos-docker-runc-whitelist-process";
                    description = "Whitelist NixOS Docker runc init processes";
                    filter = "evt.Meta.log_type == 'execve'";
                    whitelist = {
                        reason = "Process is the container-side init stage of NixOS Docker runc";
                        expression = [
                            "evt.Meta.exe == '/.runc-wrapped' && evt.Meta.parent_progname matches '^/nix/store/[a-z0-9]{32}-docker-runc-[^/]+/bin/[.]runc-wrapped$'"
                        ];
                    };
                }
            ];
            scenarios = [
                {
                    type = "leaky";
                    name = "local/auditd-postexploit-rm";
                    description = "Detect bursts of rm executions from one parent process";
                    filter = "evt.Meta.log_type == 'execve' && evt.Meta.comm == 'rm'";
                    groupby = "evt.Meta.ppid + ':' + evt.Meta.uid";
                    leakspeed = "1s";
                    capacity = 5;
                    blackhole = "1m";
                    labels = {
                        service = "linux";
                        behavior = "linux:post-exploitation";
                        classification = [ "attack.T1059.004" ];
                        label = "Post Exploitation command execution";
                        spoofable = 0;
                        confidence = 1;
                        remediation = false;
                    };
                    scope = {
                        type = "pid";
                        expression = "evt.Meta.ppid";
                    };
                }
                {
                    type = "leaky";
                    name = "local/auditd-postexploit-pkill";
                    description = "Detect bursts of pkill executions from one parent process";
                    filter = "evt.Meta.log_type == 'execve' && evt.Meta.comm == 'pkill'";
                    groupby = "evt.Meta.ppid + ':' + evt.Meta.uid";
                    leakspeed = "1s";
                    capacity = 5;
                    blackhole = "1m";
                    labels = {
                        service = "linux";
                        behavior = "linux:post-exploitation";
                        classification = [ "attack.T1059.004" ];
                        label = "Post Exploitation command execution";
                        spoofable = 0;
                        confidence = 2;
                        remediation = false;
                    };
                    scope = {
                        type = "pid";
                        expression = "evt.Meta.ppid";
                    };
                }
                {
                    type = "conditional";
                    name = "local/auditd-base64-exec-behavior";
                    description = "Detect a process invoking base64 and an interpreter in sequence";
                    filter = "evt.Meta.log_type == 'execve'";
                    groupby = "evt.Meta.ppid + ':' + evt.Meta.uid";
                    condition = ''
                        any(queue.Queue, { .Meta.comm == 'base64' }) &&
                        any(queue.Queue, { .Meta.exe matches '/bin/(sh|bash|dash|zsh|perl|python[0-9.]*)$' })
                    '';
                    leakspeed = "1s";
                    capacity = -1;
                    blackhole = "1m";
                    labels = {
                        service = "linux";
                        behavior = "linux:post-exploitation";
                        classification = [ "attack.T1059.004" ];
                        label = "Post Exploitation command execution from base64 encoded payload";
                        spoofable = 0;
                        confidence = 2;
                        remediation = false;
                    };
                    scope = {
                        type = "pid";
                        expression = "evt.Meta.ppid";
                    };
                }
                {
                    type = "conditional";
                    name = "local/auditd-postexploit-exec-from-net";
                    description = "Detect a process downloading with curl/wget and then executing";
                    filter = "evt.Meta.log_type == 'execve'";
                    groupby = "evt.Meta.ppid + ':' + evt.Meta.uid";
                    # Executables resolve to their real path, so system
                    # programs live in the store or the setuid wrapper
                    # directory. Anything else was placed on disk at runtime.
                    condition = ''
                        any(queue.Queue, { .Meta.exe matches '/bin/(curl|wget)$' }) && (
                            any(queue.Queue, { !(.Meta.exe startsWith '/nix/store/' || .Meta.exe startsWith '/run/wrappers/') }) ||
                            any(queue.Queue, { .Meta.exe matches '/bin/(sh|bash|dash)$' })
                        )
                    '';
                    leakspeed = "1s";
                    capacity = -1;
                    blackhole = "1m";
                    labels = {
                        service = "linux";
                        behavior = "linux:post-exploitation";
                        classification = [ "attack.T1059.004" ];
                        label = "Post Exploitation command execution from Internet";
                        spoofable = 0;
                        confidence = 2;
                        remediation = false;
                    };
                    scope = {
                        type = "pid";
                        expression = "evt.Meta.ppid";
                    };
                }
            ];
        };
    };
}
