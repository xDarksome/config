# ZMK firmware for the Dygma Sonsei, built from ./config with zmk-nix and
# sealed for Dygma's bootloader by zmk-sonsei's seal.py.
#
#   nix build .#sonsei-firmware          # result/Wireless_neuron.bin
#   nix build .#sonsei-firmware-logging  # with a USB log console
#   nix run .#sonsei-flash -- status     # zmk-sonsei's flash.py
#
# zmk/flash.nu builds and flashes in one go, or flashes the firmware CI
# released on GitHub (--release).
{
  lib,
  zmk-nix,
  fetchurl,
  python3,
  writeShellApplication,
}: let
  # Dygma's keyscanner firmware 1.2.0, for Bazecor's custom firmware option
  # (the keyscanner keeps Dygma's firmware under ZMK).
  keyscanner = fetchurl {
    url = "https://raw.githubusercontent.com/Dygmalab/Firmware-release/5c1481774b8b17c68daf6d7106c6aa80e4e7adca/Sonsei/1.2.0/keyscanner.bin";
    hash = "sha256-4U1HggnMofTcfBY8lO1yJ5Z0bVSTZNZ5FgU2Ca98LAE=";
  };

  src = lib.fileset.toSource {
    root = ./.;
    fileset = ./config;
  };

  # The West dependencies of ./config/west.yml: ZMK, Zephyr and its modules.
  # After changing a revision there, update the hash: build, and take the one
  # Nix reports.
  #
  # zmk-nix runs a plain `west update`, which clones every project with its
  # full history. Here each project is fetched at its pinned revision only
  # (--narrow, depth 1). The fetched files are the same either way. West
  # can't fetch in parallel: it only updates projects from ZMK's and Zephyr's
  # imports in one sequential run.
  westDeps =
    (zmk-nix.fetchZephyrDeps {
      name = "sonsei-zmk-west-deps";
      hash = "sha256-v6umZe94hvh553iIxsHzBr9d6nuqHoBrc4rzy/dYM7g=";
      westRoot = "config";
      inherit src;
    }).overrideAttrs {
      # Git shows its transfer progress only on a terminal, unless given
      # --progress, and then updates one line with carriage returns, which
      # Nix's log prints only once the line ends. Here the download progress
      # becomes a line per 10 %, with the size and speed so far; the server's
      # own steps show only once done.
      buildPhase = ''
        runHook preBuild
        west update --narrow --fetch-opt=--depth=1 --fetch-opt=--progress 2>&1 |
          stdbuf -o0 tr '\r' '\n' |
          awk '
            /^remote: (Enumerating|Counting|Compressing)/ && !/done/ { next }
            /^(Receiving|Resolving)/ {
              step = substr($0, 1, 9)
              if (/done/) { last[step] = 0 }
              else {
                pct = $0; sub(/%.*/, "", pct); sub(/.* /, "", pct)
                if (pct - last[step] < 10) next
                last[step] = pct
              }
            }
            { print; fflush() }
          '
        runHook postBuild
      '';
    };

  build = logging:
    zmk-nix.buildKeyboard {
      name = "sonsei-zmk${lib.optionalString logging "-logging"}";
      inherit src westDeps;
      zephyrDepsHash = westDeps.outputHash;

      board = "sonsei";
      snippets = lib.optional logging "zmk-usb-logging";
      extraCmakeFlags = lib.optional logging "-DCONFIG_KSCAN_LOG_LEVEL_DBG=y";

      nativeBuildInputs = [python3];

      installPhase = ''
        runHook preInstall
        mkdir $out
        python3 "$(west list -f '{abspath}' zmk-sonsei)/scripts/seal.py" zephyr/zmk.bin $out/Wireless_neuron.bin
        cp ${keyscanner} $out/keyscanner.bin
        cp zephyr/zmk.hex zephyr/zmk.elf $out/
        runHook postInstall
      '';

      meta = {
        description = "ZMK firmware for the Dygma Sonsei";
        license = lib.licenses.mit;
        platforms = lib.platforms.all;
      };
    };

  firmware = build false;
in {
  sonsei-firmware = firmware;
  sonsei-firmware-logging = build true;

  # Python with pyserial, for running a flash.py downloaded from the release.
  sonsei-flash-env = python3.withPackages (ps: [ps.pyserial]);

  # zmk-sonsei's flasher, from the same revision the firmware is built with.
  sonsei-flash = writeShellApplication {
    name = "sonsei-flash";
    runtimeInputs = [(python3.withPackages (ps: [ps.pyserial]))];
    text = ''
      exec python3 ${westDeps}/zmk-sonsei/scripts/flash.py "$@"
    '';
  };
}
