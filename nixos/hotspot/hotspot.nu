# Starts and stops the hotspot. Run as root by hotspot.service.

const card = "wlo1"
const ap = "ap0"
const profile = "hotspot"
const password_file = "/etc/nixos-secrets/hotspot-password"
const secrets_file = "/run/hotspot/secrets"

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

def wait-for-device [] {
  for _ in 1..40 {
    let state = nmcli -g GENERAL.STATE device show $ap | complete
    if $state.exit_code == 0 and ($state.stdout | str starts-with "30") {
      return
    }
    sleep 250ms
  }
  error make {msg: $"NetworkManager didn't pick up ($ap)"}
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

  let channel = pick-channel
  print $"Hotspot on band ($channel.band), channel ($channel.channel)"

  if not ($"/sys/class/net/($ap)" | path exists) {
    iw dev $card interface add $ap type __ap
  }
  wait-for-device

  nmcli connection modify --temporary $profile 802-11-wireless.band $channel.band 802-11-wireless.channel $channel.channel

  $"802-11-wireless-security.psk:($password)\n" | save --force $secrets_file
  let up = nmcli --wait 30 connection up $profile ifname $ap passwd-file $secrets_file | complete
  rm $secrets_file
  if $up.exit_code != 0 {
    stop
    error make {msg: $"Couldn't start the hotspot: ($up.stderr | str trim)"}
  }
}

def stop [] {
  nmcli connection down $profile | complete | ignore
  if ($"/sys/class/net/($ap)" | path exists) {
    iw dev $ap del
  }
}

def main [action: string] {
  match $action {
    "start" => { start }
    "stop" => { stop }
    _ => { error make {msg: "Usage: hotspot.nu start|stop"} }
  }
}
