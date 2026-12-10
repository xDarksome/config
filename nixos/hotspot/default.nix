# Wi-Fi hotspot whose clients only reach the internet through Mullvad.
#
#   sudo systemctl start hotspot   # on
#   sudo systemctl stop hotspot    # off
#
# The password is read at start from /etc/nixos-secrets/hotspot-password
# (root only). The first start generates one if the file is missing:
#   sudo cat /etc/nixos-secrets/hotspot-password
# To pick your own, write it there before starting (or restart afterwards).
#
# The hotspot runs on ap0, a second interface on the same card as wlo1, so
# x16 can stay connected to Wi-Fi meanwhile. The card runs one channel at a
# time, so hotspot.nu puts the hotspot on wlo1's channel when it's connected.
# If Wi-Fi is off, start turns it on and stop turns it off again.
{
  config,
  pkgs,
  ...
}: let
  ap = "ap0";
in {
  networking.networkmanager.ensureProfiles.profiles.hotspot = {
    connection = {
      id = "hotspot";
      type = "wifi";
      interface-name = ap;
      autoconnect = false;
    };
    wifi = {
      mode = "ap";
      ssid = config.networking.hostName;
      # Defaults; hotspot.nu overrides them per start.
      band = "bg";
      channel = 6;
      # Keep the MAC hotspot.nu gave ap0 (derived from wlo1's, so it differs).
      cloned-mac-address = "preserve";
    };
    wifi-security = {
      key-mgmt = "wpa-psk";
      proto = "rsn";
      pairwise = "ccmp";
      group = "ccmp";
      # Not stored by NetworkManager: hotspot.nu passes it on each start.
      psk-flags = 2;
    };
    # NetworkManager runs DHCP and adds the masquerade rule for the subnet.
    ipv4 = {
      method = "shared";
      address1 = "10.42.0.1/24";
    };
    # IPv4 only, so nothing can leave outside Mullvad's IPv4 rules.
    ipv6.method = "disabled";
  };

  # DHCP from the clients. DNS needs no opening: it's redirected below.
  networking.firewall.interfaces.${ap}.allowedUDPPorts = [67];

  # Kept regardless of Mullvad's state: with Mullvad disconnected (and
  # lockdown mode off) its firewall is gone, and these rules are what keep
  # the clients off the real connection.
  networking.nftables.tables.hotspot = {
    family = "inet";
    content = ''
      chain forward {
        type filter hook forward priority filter; policy accept;
        iifname "${ap}" oifname != "wg0-mullvad" drop
        oifname "${ap}" iifname != "wg0-mullvad" drop
      }

      # Every DNS query from the clients goes to Mullvad's resolver through
      # the tunnel, including phones with a hard-coded DNS server. Mullvad's
      # own rules only allow DNS to 10.64.0.1, so a custom DNS setting in the
      # Mullvad app would need this address changed.
      chain prerouting {
        type nat hook prerouting priority dstnat; policy accept;
        iifname "${ap}" meta l4proto { tcp, udp } th dport 53 dnat ip to 10.64.0.1
      }
    '';
  };

  systemd.services.hotspot = {
    description = "Wi-Fi hotspot routed through Mullvad";
    requires = ["NetworkManager.service"];
    after = ["NetworkManager.service" "NetworkManager-ensure-profiles.service" "mullvad-daemon.service"];
    path = [pkgs.iw config.networking.networkmanager.package config.services.mullvad-vpn.package];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      RuntimeDirectory = "hotspot";
      RuntimeDirectoryMode = "0700";
      UMask = "0077";
      ExecStart = "${pkgs.nushell}/bin/nu ${./hotspot.nu} start";
      ExecStop = "${pkgs.nushell}/bin/nu ${./hotspot.nu} stop";
    };
  };
}
