{
    pkgs,
    ...
}:

pkgs.writeShellApplication {
    name = "slskd-vpn-port-update";
    runtimeInputs = with pkgs; [
        curl
        gawk
        iproute2
        jq
        libnatpmp
    ];
    text = builtins.readFile ./script.sh;
}
