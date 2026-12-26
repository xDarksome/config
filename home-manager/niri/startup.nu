# Runs when niri starts (spawn-sh-at-startup in ./config.kdl). For every
# output: set its highest refresh rate and, among the modes with that rate,
# the highest resolution (niri itself picks the monitor's preferred mode,
# often 60 Hz); scale 2, as in COSMIC (niri otherwise guesses one from the
# monitor's size and resolution); and where VRR is supported, turn it on for
# everything (on demand, for matched windows only, missed games whose app ID
# didn't match).

def main [] {
  let outputs = ^niri msg --json outputs | from json | values
  for output in $outputs {
    let modes = $output.modes? | default []
    if ($modes | is-empty) { continue }
    # refresh_rate is in mHz.
    let best = $modes | sort-by refresh_rate width height | last
    let mode = $"($best.width)x($best.height)@($best.refresh_rate / 1000)"
    ^niri msg output $output.name mode $mode | ignore
    ^niri msg output $output.name scale 2 | ignore
    if $output.vrr_supported? == true {
      ^niri msg output $output.name vrr on | ignore
    }
  }
}
