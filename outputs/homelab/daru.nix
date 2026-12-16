{
  nixpkgs,
  home-manager,
  inventory,
  sops-nix,
  ...
}:

nixpkgs.lib.nixosSystem {
  specialArgs = {
    inherit inventory;
    nodeName = "daru";
  };

  modules = [
    ../../hardware/raspberry-pi-4-model-b
    ../../modules/system/nixos
    ../../users/admin
    ../../homelab/nixos

    home-manager.nixosModules.home-manager
    sops-nix.nixosModules.sops

    {
      networking.hostName = "daru";
      system.stateVersion = "26.05";

      # The BCM2835 watchdog has a hardware timeout of at most 15 seconds.
      systemd.settings.Manager = {
        RuntimeWatchdogSec = "15s";
        RebootWatchdogSec = "15s";
      };

      zramSwap = {
        enable = true;
        algorithm = "lz4";
      };

      services.journald.settings.Journal = {
        Storage = "persistent";
        SystemMaxUse = "256M";
        SystemKeepFree = "1G";
        MaxRetentionSec = "42day";
      };

      # Both LAN interfaces share a subnet. Keep ARP replies and announcements on the owning interface.
      boot.kernel.sysctl = {
        "net.ipv4.conf.all.arp_ignore" = 1;
        "net.ipv4.conf.all.arp_announce" = 2;
      };

      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true;
        backupFileExtension = "backup";
        extraSpecialArgs = { inherit inventory; };
      };
    }
  ];
}
