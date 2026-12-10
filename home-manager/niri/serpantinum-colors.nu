# Renders Serpantinum's current colors as niri border colors, into a file
# config.kdl includes: the shell's accent ("blue", its primary color) for the
# active window and its background ("base") for the others. Run by the
# niri-serpantinum-colors service (./default.nix) when the palette changes.

def main [] {
  let state = $env.XDG_STATE_HOME? | default ($env.HOME | path join ".local" "state")
  let palette_file = $state | path join "serpantinum" "qs_colors.json"
  if not ($palette_file | path exists) { return }
  let palette = open --raw $palette_file | from json
  # Either the colors themselves, or a preset with them under "colors".
  let colors = $palette.colors? | default $palette
  let active = $colors.blue? | default ""
  let inactive = $colors.base? | default ""
  let hex = '^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$'
  if not (($active =~ $hex) and ($inactive =~ $hex)) {
    print $"no usable colors in ($palette_file)"
    return
  }

  let kdl = $"// Generated from ($palette_file) by serpantinum-colors.nu.
layout {
    border {
        active-color \"($active)\"
        inactive-color \"($inactive)\"
    }
}
"
  let out = $state | path join "niri" "serpantinum-colors.kdl"
  # Only when the colors changed, so niri doesn't reload for nothing.
  if ($out | path exists) and ((open --raw $out) == $kdl) { return }
  mkdir ($out | path dirname)
  # Through a temporary file and a rename, so niri never reads half a file.
  $kdl | save --force $"($out).tmp"
  mv --force $"($out).tmp" $out
}
