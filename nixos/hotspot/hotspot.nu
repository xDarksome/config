# Starts and stops the hotspot. Run as root by hotspot.service.

const card = "wlo1"
const ap = "ap0"
const profile = "hotspot"
const password_file = "/etc/nixos-secrets/hotspot-password"
const secrets_file = "/run/hotspot/secrets"
# Set when start turned Wi-Fi on, so stop turns it off again.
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

# NetworkManager state 30 is "disconnected": managed and ready to activate.
def wait-for-device [] {
  mut state = ""
  for _ in 1..60 {
    $state = ^nmcli -g GENERAL.STATE device show $ap | complete | get stdout | str trim
    if ($state | str starts-with "30") {
      return
    }
    sleep 250ms
  }
  error make {msg: $"NetworkManager didn't make ($ap) ready, its state is: ($state)"}
}

def start [] {
  if not ($password_file | path exists) {
    # 20 letters and digits, about 119 bits. UMask=0077 keeps it root-only.
    mkdir ($password_file | path dirname)
    chmod 700 ($password_file | path dirname)
    random chars --length 20 | save $password_file
    print $"Generated a hotspot password in ($password_file)"
  }
  let password = open --raw $password_file | str trim
  if ($password | str length) < 8 {
    error make {msg: "The hotspot password needs at least 8 characters"}
  }

  if not (mullvad status | str starts-with "Connected") {
    print -e "Mullvad isn't connected: clients get no internet until it is."
  }

  # Undo everything if any step fails, so a retry starts clean.
  try {
    radio-on
    let channel = pick-channel
    print $"Hotspot on band ($channel.band), channel ($channel.channel)"
    bring-up $channel $password
  } catch {|err|
    rm --force $secrets_file
    stop
    error make {msg: $err.msg}
  }
}

# With Wi-Fi off in NetworkManager the card is "unavailable" and so is ap0.
# Turning it on would let wlo1 join a known network, possibly on a channel
# the hotspot can't share, so wlo1 doesn't autoconnect until stop.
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

def bring-up [channel: record, password: string] {
  if not ($"/sys/class/net/($ap)" | path exists) {
    iw dev $card interface add $ap type __ap addr (ap-mac)
  }
  wait-for-device

  nmcli connection modify --temporary $profile 802-11-wireless.band $channel.band 802-11-wireless.channel $channel.channel

  $"802-11-wireless-security.psk:($password)\n" | save --force $secrets_file
  let up = nmcli --wait 30 connection up $profile ifname $ap passwd-file $secrets_file | complete
  rm $secrets_file
  if $up.exit_code != 0 {
    error make {msg: $"Couldn't start the hotspot: ($up.stdout | str trim) ($up.stderr | str trim)"}
  }
}

def stop [] {
  nmcli connection down $profile | complete | ignore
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
    "start" => { start }
    "stop" => { stop }
    _ => { error make {msg: "Usage: hotspot.nu start|stop"} }
  }
}
