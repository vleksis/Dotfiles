{
  inventory,
  lib,
  pkgs,
  ...
}:

let
  adguard = inventory.services.adguard;
  caddy = inventory.services.caddy;
  proxyServices = lib.filterAttrs (_name: service: service.proxy.enable) inventory.services;
in
{
  networking.resolvconf.useLocalResolver = true;

  services.adguardhome = {
    enable = true;

    mutableSettings = true;

    settings = {
      http.address = "0.0.0.0:${toString adguard.port}";

      dns = {
        bind_hosts = [
          "127.0.0.1"
          adguard.address
          "::1"
        ];

        port = 53;

        upstream_dns = [
          "https://cloudflare-dns.com/dns-query"
          "https://dns.quad9.net/dns-query"
          "[/cache.nixos.org/]1.1.1.1"
        ];

        bootstrap_dns = [
          "1.1.1.1"
          "9.9.9.9"
        ];
      };

      filtering = {
        rewrites = lib.mapAttrsToList (_serviceName: service: {
          inherit (service) domain;
          answer = caddy.address;
          enabled = true;
        }) proxyServices;
      };
    };
  };

  # Wait for the DNS bind address before NixOS validates and merges the config.
  # The service's built-in restart policy retries if DHCP takes longer.
  systemd.services.adguardhome.preStart = lib.mkBefore ''
    for (( seconds = 0; ; seconds++ )); do
      if [[ -n "$(${lib.getExe' pkgs.iproute2 "ip"} -o -4 address show up scope global to ${lib.escapeShellArg "${adguard.address}/32"})" ]]; then
        break
      fi
      if (( seconds >= 30 )); then
        echo "AdGuard Home bind address ${adguard.address} is not assigned yet" >&2
        exit 1
      fi
      sleep 1
    done
  '';

  networking.firewall = {
    allowedTCPPorts = [ 53 ];
    allowedUDPPorts = [ 53 ];
  };
}
