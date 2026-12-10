# Starts UxPlay with a fixed PIN for pairing new devices. The PIN is
# generated on the first start and kept in ~/.local/state/uxplay/pin.

def main [uxplay: path] {
  let pin_file = $env.HOME | path join ".local/state/uxplay/pin"
  if not ($pin_file | path exists) {
    mkdir ($pin_file | path dirname)
    random int 1000..9999 | into string | save $pin_file
    chmod 600 $pin_file
  }
  let pin = open --raw $pin_file | str trim

  # -nh: show up as just the hostname. -p: fixed ports, opened in
  # default.nix. -s: ask for the panel's resolution instead of 1080p.
  exec $uxplay -n (sys host | get hostname) -nh -p -pin $pin -s 2560x1600
}
