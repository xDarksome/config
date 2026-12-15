# The active window's border on pro14 (JankyBorders), shown only when it
# tells windows apart: hidden when the focused workspace has a single window,
# or the focused window is fullscreen (AeroSpace's `fullscreen`, Win+M).
# AeroSpace runs this on focus and workspace changes (pro14.nix); calling
# `borders` again updates the running instance.

def main [aerospace: path, borders: path, color: string] {
  let count = ^$aerospace list-windows --workspace focused --count | complete
  let windows = if $count.exit_code == 0 { $count.stdout | str trim | into int } else { 0 }

  # Fails when nothing is focused, e.g. on an empty workspace.
  let focused = ^$aerospace list-windows --focused --format '%{window-is-fullscreen}' | complete
  let fullscreen = $focused.exit_code == 0 and ($focused.stdout | str trim) == "true"

  let shown = $windows > 1 and not $fullscreen
  ^$borders $"active_color=(if $shown { $color } else { '0x00000000' })"
}
