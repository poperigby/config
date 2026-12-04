{
    pkgs,
    ...
}:

pkgs.writeShellApplication {
    name = "slskd-vpn-port-update";
    runtimeInputs = with pkgs; [
        curl
        gawk
        iptables
        jq
        libnatpmp
    ];
    text = builtins.readFile ./script.sh;
}
