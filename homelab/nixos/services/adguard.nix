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
  familyDnsRedirect = "-p tcp -d 94.140.14.15 --dport 443 -m comment --comment adguard-family-dns-recovery -j DNAT --to-destination 94.140.15.16:443";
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

    # The primary Family endpoint is unreachable here, and AdGuard 0.107.79 has
    # a typo in its hard-coded secondary: https://github.com/AdguardTeam/AdGuardHome/issues/8637
    # Use the working endpoint while preserving TLS and parental filtering.
    extraCommands = ''
      iptables -t nat -C OUTPUT ${familyDnsRedirect} 2>/dev/null || \
        iptables -t nat -A OUTPUT ${familyDnsRedirect}
    '';
    extraStopCommands = ''
      iptables -t nat -D OUTPUT ${familyDnsRedirect} 2>/dev/null || true
    '';
  };
}
