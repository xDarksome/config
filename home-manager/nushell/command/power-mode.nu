# Switch between day and night power modes (power-profiles-daemon):
#
#   power-mode night   # power-saver: less boost, cooler, quieter fans
#   power-mode day     # balanced
#   power-mode         # show the current one
#
# No sudo needed in the desktop session (polkit lets it change the profile).
export def main [
  mode?: string # day or night; leave out to show the current mode
] {
  let profiles = {day: "balanced", night: "power-saver"}

  if $mode == null {
    let current = ^powerprofilesctl get | str trim
    let name = $profiles | transpose mode profile | where profile == $current | get mode.0? | default $current
    return $name
  }

  if $mode not-in ($profiles | columns) {
    error make {msg: $"unknown mode '($mode)': use day or night"}
  }
  ^powerprofilesctl set ($profiles | get $mode)
}
