# ZMK firmware for the Dygma Sonsei, built from ./config with zmk-nix and
# sealed for Dygma's bootloader by zmk-sonsei's seal.py.
#
#   nix build .#sonsei-firmware          # result/Wireless_neuron.bin
#   nix build .#sonsei-firmware-logging  # with a USB log console
#   nix run .#sonsei-flash -- status     # zmk-sonsei's flash.py
#
# zmk/flash.nu builds and flashes in one go.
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

  build = logging:
    zmk-nix.buildKeyboard ({
        name = "sonsei-zmk${lib.optionalString logging "-logging"}";

        src = lib.fileset.toSource {
          root = ./.;
          fileset = ./config;
        };

        board = "sonsei";
        snippets = lib.optional logging "zmk-usb-logging";
        extraCmakeFlags = lib.optional logging "-DCONFIG_KSCAN_LOG_LEVEL_DBG=y";

        # The West dependencies of ./config/west.yml. Update it after changing a
        # revision there: build, and take the hash Nix reports.
        zephyrDepsHash = "sha256-IgvmzUWrsuipnGny2zq7Xakfw5h9Y2ea1Yvptg0tnzw=";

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
      }
      # The logging build shares the plain build's West dependencies rather
      # than downloading them again under another name.
      // lib.optionalAttrs logging {inherit (firmware) westDeps;});

  firmware = build false;
in {
  sonsei-firmware = firmware;
  sonsei-firmware-logging = build true;

  # zmk-sonsei's flasher, from the same revision the firmware is built with.
  sonsei-flash = writeShellApplication {
    name = "sonsei-flash";
    runtimeInputs = [(python3.withPackages (ps: [ps.pyserial]))];
    text = ''
      exec python3 ${firmware.westDeps}/zmk-sonsei/scripts/flash.py "$@"
    '';
  };
}
