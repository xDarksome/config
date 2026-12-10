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
# x16 can stay connected to Wi-Fi meanwhile. NetworkManager can't drive it:
# it puts every Wi-Fi interface in station mode first, and the card allows
# only one station interface. So hostapd runs ap0 and dnsmasq hands out
# addresses. The card runs one channel at a time, so hotspot.nu puts the
# hotspot on wlo1's channel when it's connected. If Wi-Fi is off, start
# turns it on and stop turns it off again.
{
  config,
  pkgs,
  ...
}: let
  ap = "ap0";
  address = "10.42.0.1";
  subnet = "10.42.0.0/24";
  nu = "${pkgs.nushell}/bin/nu ${./hotspot.nu}";
in {
  networking.networkmanager.unmanaged = ["interface-name:${ap}"];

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

      chain postrouting {
        type nat hook postrouting priority srcnat; policy accept;
        ip saddr ${subnet} oifname "wg0-mullvad" masquerade
      }
    '';
  };

  # hostapd in the foreground; hotspot.nu sets up ap0 and its config before,
  # and removes them after.
  systemd.services.hotspot = {
    description = "Wi-Fi hotspot routed through Mullvad";
    requires = ["NetworkManager.service"];
    after = ["NetworkManager.service" "mullvad-daemon.service"];
    path = [pkgs.iw pkgs.iproute2 config.networking.networkmanager.package config.services.mullvad-vpn.package];
    environment.HOTSPOT_ADDRESS = "${address}/24";
    serviceConfig = {
      RuntimeDirectory = "hotspot";
      RuntimeDirectoryMode = "0700";
      UMask = "0077";
      ExecStartPre = "${nu} prepare";
      ExecStart = "${pkgs.hostapd}/bin/hostapd /run/hotspot/hostapd.conf";
      ExecStopPost = "${nu} teardown";
    };
  };

  systemd.services.hotspot-dhcp = {
    description = "DHCP for the Wi-Fi hotspot";
    bindsTo = ["hotspot.service"];
    after = ["hotspot.service"];
    wantedBy = ["hotspot.service"];
    serviceConfig.ExecStart = builtins.concatStringsSep " " [
      "${pkgs.dnsmasq}/bin/dnsmasq --keep-in-foreground --conf-file=/dev/null"
      # DHCP only: DNS from the clients is redirected to Mullvad.
      "--port=0"
      "--interface=${ap} --bind-dynamic --except-interface=lo"
      "--dhcp-range=10.42.0.10,10.42.0.254,12h --dhcp-authoritative"
      "--dhcp-option=option:router,${address}"
      "--dhcp-option=option:dns-server,${address}"
      # Leases only in memory, and no PID file.
      "--leasefile-ro --pid-file="
    ];
  };
}
