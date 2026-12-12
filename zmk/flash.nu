#!/usr/bin/env nu

# Build the Sonsei's ZMK firmware with Nix and flash it.
#
#   nu zmk/flash.nu            # build and flash
#   nu zmk/flash.nu --logging  # the build with a USB log console
#   nu zmk/flash.nu --from-dygma
#
# From ZMK, the keyboard restarts into Dygma's bootloader by a 1200-baud
# touch. From Dygma's firmware (--from-dygma), it asks for a press of the
# top-left key and erases Dygma's settings on the way.
def main [
  --logging     # flash the build with a USB log console
  --from-dygma  # the keyboard runs Dygma's firmware, not ZMK
] {
  let flake = ($env.FILE_PWD | path dirname)
  let package = if $logging { "sonsei-firmware-logging" } else { "sonsei-firmware" }

  # -L prints the build's own log: the West projects as they are fetched,
  # then the compile.
  print $"Building ($package)..."
  let firmware = (^nix build -L --no-link --print-out-paths $"($flake)#($package)" | str trim)

  let flash = (^nix build --no-link --print-out-paths $"($flake)#sonsei-flash" | str trim)
  let flasher = $"($flash)/bin/sonsei-flash"

  if $from_dygma {
    ^$flasher bootloader --yes
  } else {
    ^$flasher bootloader
  }
  ^$flasher flash $"($firmware)/Wireless_neuron.bin"
}
