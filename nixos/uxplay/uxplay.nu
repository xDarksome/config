# Starts UxPlay with a password new devices enter once. It's generated on
# the first start and kept in ~/.local/state/uxplay/password.
#
# Not -pin: PIN pairing fails with current macOS (the Mac sends a 20-byte
# SRP proof where UxPlay 1.73.7 expects 64), so the Mac keeps asking.

def main [uxplay: path] {
  let password_file = $env.HOME | path join ".local/state/uxplay/password"
  if not ($password_file | path exists) {
    mkdir ($password_file | path dirname)
    random chars --length 10 | save $password_file
    chmod 600 $password_file
  }
  let password = open --raw $password_file | str trim

  # -nh: show up as just the hostname. -p: fixed ports, opened in
  # default.nix. -s: ask for the panel's resolution instead of 1080p.
  exec $uxplay -n (sys host | get hostname) -nh -p -pw $password -s 2560x1600
}
