#!/usr/bin/env nu

# Flash the Sonsei's ZMK firmware: built locally with Nix, or built by CI.
#
#   nu zmk/flash.nu                    # build and flash
#   nu zmk/flash.nu --ci               # flash CI's build of the current branch
#   nu zmk/flash.nu --ci --branch main # ... of another branch
#   nu zmk/flash.nu --logging          # the build with a USB log console
#   nu zmk/flash.nu --from-dygma
#
# CI publishes each branch's latest build as the "sonsei-zmk-<branch>" release
# ("/" in the branch name becomes "-").
#
# From ZMK, the keyboard restarts into Dygma's bootloader when you press its
# bootloader key (hold Nav, then the right Ctrl thumb, then the left inner
# home key): the keymap has no 1200-baud touch. From Dygma's firmware
# (--from-dygma), it asks for a press of the top-left key and erases Dygma's
# settings on the way.
def main [
  --ci              # flash CI's build instead of building locally
  --branch: string  # with --ci: the branch whose build to flash (default: the current one)
  --logging         # the build with a USB log console
  --from-dygma      # the keyboard runs Dygma's firmware, not ZMK
] {
  let flake = ($env.FILE_PWD | path dirname)

  let flash = if $ci { ci $logging $flake $branch } else { build $logging $flake }

  let exe = $flash.flasher.0
  let args = ($flash.flasher | skip 1)

  if $from_dygma {
    ^$exe ...$args bootloader --yes
  } else {
    ^$exe ...$args bootloader --key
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

# Downloads CI's build of a branch (the image, flash.py and the commit it was
# built from) from the branch's release, and runs flash.py with Python and
# pyserial from Nix.
def ci [logging: bool, flake: string, branch?: string] {
  let branch = if $branch != null { $branch } else { ^git -C $flake branch --show-current | str trim }
  if $branch == "" {
    error make {msg: "not on a branch: pass --branch"}
  }

  let tag = $"sonsei-zmk-($branch | str replace --all '/' '-')"
  let base = $"https://github.com/xDarksome/config/releases/download/($tag)"
  let name = if $logging { "Wireless_neuron-logging.bin" } else { "Wireless_neuron.bin" }
  let dir = (mktemp -d -t sonsei-zmk.XXXXXX)

  print $"Downloading CI's build of ($branch) from the ($tag) release..."
  for file in [$name flash.py commit.txt] {
    let result = (^curl --fail --silent --show-error --location --output $"($dir)/($file)" $"($base)/($file)" | complete)
    if $result.exit_code != 0 {
      error make {msg: $"no CI build of ($branch) to download: ($base)/($file): ($result.stderr | str trim)"}
    }
  }

  let built = (open --raw $"($dir)/commit.txt" | str trim)
  let local = (^git -C $flake rev-parse $"refs/heads/($branch)" | complete)
  print $"CI built ($branch) at ($built | str substring 0..6)."
  if $local.exit_code == 0 and ($local.stdout | str trim) != $built {
    print $"(ansi yellow)Your local ($branch) is at ($local.stdout | str trim | str substring 0..6): CI may still be building it, or it isn't pushed.(ansi reset)"
  }

  let python = (^nix build --no-link --print-out-paths $"($flake)#sonsei-flash-env" | str trim)

  {image: $"($dir)/($name)", flasher: [$"($python)/bin/python3" $"($dir)/flash.py"]}
}
