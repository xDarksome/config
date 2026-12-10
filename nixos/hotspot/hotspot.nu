# Sets up and removes ap0 around hostapd. Run as root by hotspot.service.

const card = "wlo1"
const ap = "ap0"
const password_file = "/etc/nixos-secrets/hotspot-password"
const hostapd_conf = "/run/hotspot/hostapd.conf"
# Set when prepare turned Wi-Fi on, so teardown turns it off again.
const radio_marker = "/run/hotspot/radio-was-off"

# Band and channel for the hotspot. While wlo1 is connected the hotspot
# must share its channel; the card can host on 2.4 GHz channels 1-13 and on
# 5 GHz channels 36-48 and 149-165, but not on radar (DFS) channels or 6 GHz.
def pick-channel [] {
  let link = iw dev $card link | parse --regex 'freq: (?<freq>[0-9.]+)'
  if ($link | is-empty) {
    return {band: "bg", channel: 6}
  }
  let freq = $link.0.freq | into float | into int
  if $freq >= 2412 and $freq <= 2472 {
    return {band: "bg", channel: (($freq - 2407) // 5)}
  }
  if ($freq >= 5180 and $freq <= 5240) or ($freq >= 5745 and $freq <= 5825) {
    return {band: "a", channel: (($freq - 5000) // 5)}
  }
  error make {
    msg: $"($card) is connected on ($freq) MHz, where the card can't host a hotspot. Connect x16 to a 2.4 GHz network, a 5 GHz network on channels 36-48 or 149-165, or Ethernet."
  }
}

# wlo1's MAC with the locally administered bit set and the last bit
# flipped: the card refuses to bring up a second interface with the same MAC.
def ap-mac [] {
  open --raw $"/sys/class/net/($card)/address"
  | str trim
  | split row ":"
  | each { into int --radix 16 }
  | enumerate
  | each {|octet|
    match $octet.index {
      0 => ($octet.item | bits or 0x02)
      5 => ($octet.item | bits xor 0x01)
      _ => $octet.item
    }
  }
  | each {|n| ($n | format number).lowerhex | str substring 2.. | fill --alignment right --character "0" --width 2 }
  | str join ":"
}

def prepare [] {
  if not ($password_file | path exists) {
    # 20 letters and digits, about 119 bits. UMask=0077 keeps it root-only.
    mkdir ($password_file | path dirname)
    chmod 700 ($password_file | path dirname)
    random chars --length 20 | save $password_file
    print $"Generated a hotspot password in ($password_file)"
  }
  let password = open --raw $password_file | str trim
  if ($password | str length) < 8 or ($password | str length) > 63 {
    error make {msg: "The hotspot password needs 8 to 63 characters"}
  }

  if not (mullvad status | str starts-with "Connected") {
    print -e "Mullvad isn't connected: clients get no internet until it is."
  }

  radio-on
  let channel = pick-channel
  print $"Hotspot on band ($channel.band), channel ($channel.channel)"

  if not ($"/sys/class/net/($ap)" | path exists) {
    iw dev $card interface add $ap type __ap addr (ap-mac)
  }
  ip address replace $env.HOTSPOT_ADDRESS dev $ap

  let mode = if $channel.band == "a" { "a" } else { "g" }
  [
    $"interface=($ap)"
    "driver=nl80211"
    $"ssid=(sys host | get hostname)"
    $"hw_mode=($mode)"
    $"channel=($channel.channel)"
    "wmm_enabled=1"
    "ieee80211n=1"
    (if $mode == "a" { "ieee80211ac=1" } else { "" })
    "auth_algs=1"
    "wpa=2"
    "wpa_key_mgmt=WPA-PSK"
    "rsn_pairwise=CCMP"
    $"wpa_passphrase=($password)"
  ] | where $it != "" | str join "\n" | save --force $hostapd_conf
}

# With Wi-Fi off in NetworkManager the card is "unavailable" and so is ap0.
# Turning it on would let wlo1 join a known network, possibly on a channel
# the hotspot can't share, so wlo1 doesn't autoconnect until teardown.
def radio-on [] {
  if (nmcli radio wifi | str trim) == "enabled" {
    return
  }
  print "Turning Wi-Fi on for the hotspot"
  touch $radio_marker
  nmcli device set $card autoconnect no
  nmcli radio wifi on
  for _ in 1..40 {
    let state = ^nmcli -g GENERAL.STATE device show $card | complete | get stdout | str trim
    if not ($state | str starts-with "20") {
      return
    }
    sleep 250ms
  }
  error make {msg: $"($card) stays unavailable with Wi-Fi on. Check `rfkill list` for a block."}
}

def teardown [] {
  rm --force $hostapd_conf
  if ($"/sys/class/net/($ap)" | path exists) {
    iw dev $ap del
  }
  if ($radio_marker | path exists) {
    nmcli radio wifi off
    nmcli device set $card autoconnect yes | complete | ignore
    rm $radio_marker
  }
}

def main [action: string] {
  match $action {
    "prepare" => { prepare }
    "teardown" => { teardown }
    _ => { error make {msg: "Usage: hotspot.nu prepare|teardown"} }
  }
}
