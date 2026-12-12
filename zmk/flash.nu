#!/usr/bin/env nu

# Flash the Sonsei's ZMK firmware: built locally with Nix, or the one CI
# released on GitHub.
#
#   nu zmk/flash.nu              # build and flash
#   nu zmk/flash.nu --release    # flash the "sonsei-zmk" release instead
#   nu zmk/flash.nu --logging    # the build with a USB log console
#   nu zmk/flash.nu --from-dygma
#
# From ZMK, the keyboard restarts into Dygma's bootloader by a 1200-baud
# touch. From Dygma's firmware (--from-dygma), it asks for a press of the
# top-left key and erases Dygma's settings on the way.
def main [
  --release     # flash the firmware CI released on GitHub, instead of building it
  --logging     # the build with a USB log console
  --from-dygma  # the keyboard runs Dygma's firmware, not ZMK
] {
  let flake = ($env.FILE_PWD | path dirname)

  let flash = if $release { release $logging $flake } else { build $logging $flake }

  let exe = $flash.flasher.0
  let args = ($flash.flasher | skip 1)

  if $from_dygma {
    ^$exe ...$args bootloader --yes
  } else {
    ^$exe ...$args bootloader
  }
  ^$exe ...$args flash $flash.image
}

# Builds the firmware and zmk-sonsei's flasher with Nix.
def build [logging: bool, flake: string] {
  let package = if $logging { "sonsei-firmware-logging" } else { "sonsei-firmware" }

  # -L prints the build's own log: the West projects as they are fetched,
  # then the compile.
  print $"Building ($package)..."
  let firmware = (^nix build -L --no-link --print-out-paths $"($flake)#($package)" | str trim)
  let flasher = (^nix build --no-link --print-out-paths $"($flake)#sonsei-flash" | str trim)

  {image: $"($firmware)/Wireless_neuron.bin", flasher: [$"($flasher)/bin/sonsei-flash"]}
}

# Downloads the firmware and flash.py from the "sonsei-zmk" release, and
# runs flash.py with Python and pyserial from Nix.
def release [logging: bool, flake: string] {
  let base = "https://github.com/xDarksome/config/releases/download/sonsei-zmk"
  let name = if $logging { "Wireless_neuron-logging.bin" } else { "Wireless_neuron.bin" }
  let dir = (mktemp -d -t sonsei-zmk.XXXXXX)

  for file in [$name flash.py] {
    print $"Downloading ($base)/($file)..."
    ^curl --fail --silent --show-error --location --output $"($dir)/($file)" $"($base)/($file)"
  }

  let python = (^nix build --no-link --print-out-paths $"($flake)#sonsei-flash-env" | str trim)

  {image: $"($dir)/($name)", flasher: [$"($python)/bin/python3" $"($dir)/flash.py"]}
}
