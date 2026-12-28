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
  # Only what differs from the shell's defaults (its docs/configure and the
  # code's fallbacks), so its own defaults keep applying to the rest.
  settings = {
    general = {
      # Updates come from the flake input; the shell can't update itself in
      # the Nix store.
      autoUpdate = false;
      weatherInterval = 30;
      sfxVolume = 5;
      # Off: its 3 px hover strips sit on the overlay layer along every screen
      # edge, above fullscreen games. Moving the mouse to an edge (Dota 2's
      # edge panning) slid the panel out, which took keyboard focus from the
      # game and stalled it until it was clicked again.
      quickactions = false;
    };

    theme = {
      activePreset = "GitHub Dark";
      # The preset's palette, without wallpaper-based (Matugen) colors.
      matugen = false;
      colors = {
        base = "#0d1117";
        blue = "#58a6ff";
        crust = "#010409";
        green = "#3fb950";
        mantle = "#010409";
        maroon = "#f85149";
        mauve = "#bc8cff";
        overlay0 = "#484f58";
        overlay1 = "#6e7681";
        overlay2 = "#8b949e";
        peach = "#f0883e";
        pink = "#d2a8ff";
        red = "#f85149";
        sapphire = "#388bfd";
        subtext0 = "#8b949e";
        subtext1 = "#b1bac4";
        surface0 = "#161b22";
        surface1 = "#21262d";
        surface2 = "#30363d";
        teal = "#39c5cf";
        text = "#c9d1d9";
        yellow = "#d29922";
      };
    };

    bar = {
      position = "left";
      style = "fill";
      distinctPills = true;
      # Workspaces 1-9, as niri's named workspaces.
      workspaceCount = 9;
      modules = {
        left = ["left" "dock"];
        center = ["workspaces"];
        right = [
          "sysmon"
          "tray"
          ["kb" "wifi" "bt" "mic" "vol" "timedate" "bat"]
        ];
      };
      groupColors.g_kb = "#e0e0e0";
      menuItems = ["settings" "launcher" "clipboard"];
      sysmonStats = ["cpu" "ram" "disk" "temp"];
      # The bar's dock module: Ski, the shell's file manager.
      dockApps = [
        {
          name = "Files";
          comment = "Access and organize files";
          desktop_id = "ski.desktop";
          icon = "ski";
        }
      ];
    };

    # WezTerm instead of kitty in the dock, next to Ski.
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

    # Lock out after too many failed unlock attempts.
    lockscreen.attemptLimitEnabled = true;

    # pc's monitor at scale 2, as niri sets it (home-manager/niri/config.kdl);
    # the shell's display settings would otherwise show and apply 1.
    display.monitors.DP-1.scale = 2;

    # One of the shell's bundled sounds (the default is none).
    notifications.soundFile = "${config.programs.serpantinum.package}/share/serpantinum/assets/sounds/notifications/Botanica.wav";

    # Like COSMIC: the screen goes off after 15 minutes; no dimming, locking or
    # suspending when idle. (The shell locks before the system sleeps by
    # default.)
    idle = {
      enabled = true;
      actions = {
        dim = {
          enabled = false;
          timeout = 150;
        };
        dpms.timeout = 15 * 60;
        lock.enabled = false;
        suspend.enabled = false;
      };
    };
  };

  # Desktop widgets on pc's monitor: the system ones except uptime, user and
  # battery (CPU, RAM, temperature, disk), down the right edge. Anchored to
  # the top right of the area beside the bar, so they follow the screen size;
  # the default size (180x130) with 16 px between them. Graphs, except for
  # disk, which has none and uses the circle; 80 % transparent (the
  # background, where the widget supports that, else the whole widget).
  widgets = lib.imap0 (i: type: {
    wId = "nix-${type}";
    inherit type;
    wType = type;
    wVariant =
      if type == "disk"
      then "circle"
      else "graph";
    # The circle style takes the value the other way round: 0.8 looks like
    # the graphs' 0.2.
    wOpacity =
      if type == "disk"
      then 0.8
      else 0.2;
    anchor = "top right";
    offsetX = 24;
    offsetY = 24 + i * (130 + 16);
  }) ["cpu" "ram" "temp" "disk"];
in {
  programs.serpantinum = {
    enable = true;
    inherit settings;
    # Start with niri only, not with every graphical session.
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

  home.activation.serpantinumWidgets = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${pkgs.nushell}/bin/nu ${./widgets.nu} DP-1 \
      ${(pkgs.formats.json {}).generate "serpantinum-widgets.json" widgets}
  '';
}
