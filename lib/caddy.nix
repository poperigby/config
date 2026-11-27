{ ... }:

{
    # Import Authelia ForwardAuth directive and reverse proxy the service using the given port.
    authReverseProxy = port: ''
        import auth
        reverse_proxy :${toString port}
    '';

    # Import Authelia ForwardAuth directive that also accepts HTTP Basic credentials and reverse proxy the service using the given port.
    authBasicReverseProxy = port: ''
        import auth-basic
        reverse_proxy :${toString port}
    '';

    # Import Authelia ForwardAuth directive and reverse proxy the service using the given address and port.
    authReverseProxy' = address: port: ''
        import auth
        reverse_proxy ${address}:${toString port}
    '';
}
