# CoolerControl (pc's fans, through the nct6775 driver; see nixos/pc.nix).
#
# Its Modes are snapshots of fan settings; CoolerControl activates the Mode
# mapped to the power profile whenever the profile changes (Serpantinum's
# power menu, or powerprofilesctl). The Modes and that mapping are set here:
# ./apply.nu writes them into CoolerControl's files in /etc/coolercontrol
# before its daemon starts, and keeps the rest (what the daemon wrote, such
# as the last applied fan settings, which it restores at boot). Changes made
# in its app to the Modes or the mapping last until the next restart.
{pkgs, ...}: let
  # The board's Nuvoton chip (nct6799), by CoolerControl's ID for it.
  nct6799 = "00a4da18625f56275c89e2fcd25a83c08c5ad3326452fa7e252fcc8a89c92493";

  normal = "1b2a8f46-6d1a-40c1-a431-73458b26039b";
  silent = "0fa871ce-ab6c-421b-b6aa-1632618f9a54";

  modes = {
    modes = [
      {
        uid = normal;
        name = "Normal";
        # No settings: activating it hands every fan back to the board's
        # firmware (unmanaged).
        all_device_settings = {};
      }
      {
        uid = silent;
        name = "Silent";
        all_device_settings.${nct6799}.fan2 = {
          channel_name = "fan2";
          speed_fixed = 30;
        };
      }
    ];
    order = [silent normal];
  };

  config = {
    power_profile_modes = {
      power-saver = silent;
      balanced = normal;
      performance = normal;
    };
  };

  json = pkgs.formats.json {};
in {
  programs.coolercontrol.enable = true;

  systemd.services.coolercontrold = {
    preStart = ''
      ${pkgs.nushell}/bin/nu ${./apply.nu} \
        ${json.generate "coolercontrol-config.json" config} \
        ${json.generate "coolercontrol-modes.json" modes}
    '';
    # Restart the daemon when they change, so a switch applies them.
    restartTriggers = [(json.generate "coolercontrol-config.json" config) (json.generate "coolercontrol-modes.json" modes)];
  };
}
