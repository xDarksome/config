# Serpantinum (https://github.com/ilyamiro/serpantinum), the desktop shell in
# niri on pc: bar, dock, notifications, on-screen displays, lock screen, idle
# and wallpaper. Its home-manager module comes from the flake input (imported
# in nixos/pc.nix); niri's keys for it are in home-manager/niri/config.kdl.
#
# The shell keeps its settings in ~/.config/serpantinum/settings.json and
# writes it from its own settings page. The upstream module only creates the
# file when it doesn't exist; ./merge.nu also writes the settings below into it
# on every switch, keeping everything else.
{
  config,
  lib,
  pkgs,
  ...
}: let
  settings = {
    # Updates come from the flake input; the shell can't update itself in the
    # Nix store.
    general.autoUpdate = false;

    # Workspaces 1-9, as niri's named workspaces.
    bar.workspaceCount = 9;

    # Like COSMIC: the screen goes off after 15 minutes; no dimming, locking or
    # suspending when idle. Lock before the system sleeps.
    idle = {
      enabled = true;
      lockOnSleep = true;
      actions = {
        dim.enabled = false;
        dpms = {
          enabled = true;
          timeout = 15 * 60;
        };
        lock.enabled = false;
        suspend.enabled = false;
      };
    };

    # WezTerm instead of kitty in the dock, next to Ski, the shell's file
    # manager.
    dock.apps = [
      {
        name = "WezTerm";
        comment = "Wez's Terminal Emulator";
        desktop_id = "org.wezfurlong.wezterm";
        icon = "org.wezfurlong.wezterm";
      }
      {
        name = "Files";
        comment = "Access and organize files";
        desktop_id = "ski";
        icon = "ski";
      }
    ];
  };
in {
  programs.serpantinum = {
    enable = true;
    inherit settings;
    # Start with niri only, not with pc's other sessions (Hyprland, sway).
    systemd.target = "niri.service";
  };

  home.activation.serpantinumSettingsMerge = lib.hm.dag.entryAfter ["serpantinumSettings"] ''
    run ${pkgs.nushell}/bin/nu ${./merge.nu} \
      ${(pkgs.formats.json {}).generate "serpantinum-settings.json" (settings
      // {
        # Set in nixos/pc.nix: the wallpapers/ folder of the config checkout.
        inherit (config.programs.serpantinum.settings) wallpaperDir;
      })}
  '';
}
