{...}: {
  services.nginx.virtualHosts."git.owlm.org" = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://10.100.0.4:3000";
      proxyWebsockets = true;
      extraConfig = ''
        client_max_body_size 0;
        proxy_request_buffering off;
        proxy_buffering off;
        proxy_read_timeout 600s;
        proxy_send_timeout 600s;
      '';
    };
  };
}
