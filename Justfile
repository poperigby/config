# Build the current configuration, and make it the boot default
switch:
    nh os switch .

boot:
    nh os boot .

# Build the current configuration
test:
   nh os test .

# Write the flake.nix based on flake-file inputs
write-flake:
    nix run .#write-flake

# Switch to the current configuration, and show the trace
debug:
    nh os switch . -- --show-trace

# Check if the configuration works
check:
    nix flake check

# Update the flake.lock
update +input="":
    nix flake update {{input}}

# Update the flake.lock, and rebuild the system
upgrade +input="":
    nix flake update {{input}}
    nh os switch .

# Pull from the repository remote and rebuild
sync:
    jj pull
    nh os switch .
