# A rehearsal box: the smallest NixOS that answers phase 2's questions
# (does nixos-anywhere install on OVH, which boot mode, is port 25 open,
# how far is it from Mexico, does WireGuard carry PostgreSQL's replication,
# does a fenced failover keep one primary). No application, no secret.
#
# tf/rehearsal/hosts.json (written after `tf apply`: the addresses, each
# box's WireGuard public key, made on the box) says who is the database's
# primary and who its standby.
{ lib, pkgs, inputs, topology, keys, hostName, ... }:
let
  boxes = builtins.fromJSON (builtins.readFile ../tf/rehearsal/hosts.json);
  me = boxes.${hostName};
  peers = lib.filterAttrs (n: _: n != hostName) boxes;
in
{
  imports = [
    inputs.disko.nixosModules.disko
    (import ./disko.nix { disk = "/dev/sda"; })
    "${inputs.nixpkgs}/nixos/modules/profiles/qemu-guest.nix"
  ];

  system.stateVersion = "26.05";
  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = hostName;

  # BIOS or UEFI: GRUB on both, the MBR gap and a removable ESP
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
  };

  # OVH hands out the public IPv4 by DHCP on the first NIC
  networking.useNetworkd = true;
  systemd.network.networks."10-uplink" = {
    matchConfig.Name = "en* eth*";
    networkConfig.DHCP = "ipv4";
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };
  users.users.root.openssh.authorizedKeys.keys = [ keys.admin ];

  # ssh, iperf3, WireGuard between the two rehearsal boxes
  networking.firewall = {
    allowedTCPPorts = [ 22 5201 ];
    allowedUDPPorts = [ 51820 ];
  };

  environment.systemPackages = with pkgs; [
    curl netcat-openbsd iperf3 wireguard-tools restic minio-client dig mtr jq
  ];

  # the private network: WireGuard, its key made on the box (/root/wg.key)
  networking.wireguard.interfaces.wg0 = {
    ips = [ "${me.wgIp}/24" ];
    listenPort = 51820;
    privateKeyFile = "/root/wg.key";
    peers = lib.mapAttrsToList (_: p: {
      publicKey = p.wg;
      endpoint = "${p.ip}:51820";
      allowedIPs = [ "${p.wgIp}/32" ];
      persistentKeepalive = 25;
    }) peers;
  };
  networking.firewall.interfaces.wg0.allowedTCPPorts = [ 5432 ];

  # PostgreSQL, streaming to the standby over WireGuard only.  It never
  # starts by itself: a box that comes back (a reboot, or the old primary
  # after a failover) must not take writes beside the new primary, so a
  # person or the failover command starts it, knowing the roles.
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_17;
    enableTCPIP = true;
    settings = {
      wal_level = "replica";
      max_wal_senders = 5;
      hot_standby = "on";
      wal_keep_size = "256MB";
    };
    authentication = ''
      host replication replicator 10.77.0.0/24 trust
      host all all 10.77.0.0/24 trust
    '';
    ensureUsers = lib.optionals (me.db == "primary") [
      { name = "replicator"; ensureClauses.replication = true; }
    ];
  };
  # (postgresql.target requires the service and is wanted by
  # multi-user.target: both must go, or a boot starts it all the same)
  systemd.services.postgresql.wantedBy = lib.mkForce [ ];
  systemd.targets.postgresql.wantedBy = lib.mkForce [ ];
}
