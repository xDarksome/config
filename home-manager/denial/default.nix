# Denial (https://github.com/denialwm/denial; pc only, the session is enabled
# in nixos/pc.nix), set up like the other sessions: the shortcuts ported from
# COSMIC (as in home-manager/niri/config.kdl), the keyboard and mouse settings,
# COSMIC's accent color, square corners, no idle lock.
#
# Denial keeps its settings in ~/.config/denial/settings.json and
# shortcuts.json, which its Settings app writes too and Denial reloads when
# they change. So they aren't links into the store: on every switch, ./merge.nu
# writes the values below into them and leaves everything else as it is.
# Changing one of these values in Settings lasts until the next switch.
{
  lib,
  pkgs,
  username,
  ...
}: let
  json = pkgs.formats.json {};

  # Only these keys are set; the rest of each section keeps Denial's defaults
  # or what Settings saved.
  settings = {
    keyboard = {
      # Super+Space switches the layout: Denial's own shortcut does that, so
      # without the grp:win_space_toggle option the other sessions use (with
      # it, Super+Space would switch twice). Denial has no keyboard model
      # setting; pc104 is xkb's default anyway.
      layouts = [
        {
          layout = "us";
          variant = "";
        }
        {
          layout = "ru";
          variant = "";
        }
      ];
      options = [];
      repeatDelayMs = 350;
      repeatRateHz = 25;
    };
    # No mouse acceleration (libinput's flat profile).
    mouse.accelerationEnabled = false;
    appearance = {
      colorSchemePreference = "preferDark";
      # COSMIC's accent color, #faa356, as the active window's border (and the
      # shell's accent) instead of one taken from the wallpaper. ARGB.
      accentSource = "custom";
      customAccentColor = 4294615894; # 0xFFFAA356
      focusedWindowBorderEnabled = true;
      # Square corners.
      windowCornerRadiusScale = 0.0;
    };
    layout = {
      # Columns that scroll sideways, like niri.
      windowLayout = "scrolling";
      workspacesEnabled = true;
      workspaceCount = 9;
      # No gap around maximized windows.
      maximizePadding = 0;
    };
    # Denial's animations can't be turned off; this is the fastest they go.
    animations = {
      durationScale = 0.5;
      windowCloseEffect = "none";
    };
    # Like COSMIC: the screen goes off after 15 minutes, no locking or
    # suspending when idle.
    power = {
      idleLockEnabled = false;
      idleDpmsEnabled = true;
      idleDpmsTimeoutSeconds = 15 * 60;
      idleSuspendEnabled = false;
    };
  };

  action = action: {
    type = "denialAction";
    inherit action;
  };
  spawn = command: {
    type = "spawn";
    inherit command;
  };
  # Denial's launcher; its own default for Super.
  launcher = {
    type = "pluginAction";
    id = "denial_launcher.openApplications";
  };
  playerctl = command: spawn ["${pkgs.playerctl}/bin/playerctl" command];

  # Workspaces 1-9 on i e a y o u x j k.
  workspaceKeys = ["I" "E" "A" "Y" "O" "U" "X" "J" "K"];
  # Focus on h/t/d/s (left/down/up/right).
  directions = {
    H = "Left";
    T = "Down";
    D = "Up";
    S = "Right";
  };

  shortcuts =
    {
      # Apps
      "Super+N" = spawn ["wezterm"];
      "Super+C" = launcher;
      "Super+L" = action "lockScreen";
      "Super+P" = action "captureRegion";

      # Media players (Denial handles the volume keys itself).
      "PlayPause" = playerctl "play-pause";
      "NextTrack" = playerctl "next";
      "PreviousTrack" = playerctl "previous";

      # All workspaces and windows at a glance.
      "Super+W" = action "openOverview";

      # Windows
      "Super+B" = action "closeWindow";
      "Super+F" = action "toggleFullscreen";
      "Super+M" = action "toggleMaximize";
      # COSMIC's "Terminate": end the session.
      "Super+Ctrl+Escape" = action "shutdown";
      # Resizing, besides Denial's own Super+R, Super+Minus/Equal (width) and
      # Super+Shift+Minus/Equal (height): back to the default height.
      "Super+Ctrl+R" = action "resetWindowHeight";
    }
    # Focus, and with Ctrl, swap the window that way.
    // lib.concatMapAttrs (key: dir: {
      "Super+${key}" = action "focus${dir}";
      "Super+Ctrl+${key}" = action "swap${dir}";
    })
    directions
    # Workspaces; with Ctrl, move the window there.
    // lib.listToAttrs (lib.concatLists (lib.imap1 (n: key: [
        (lib.nameValuePair "Super+${key}" (action "switchWorkspace${toString n}"))
        (lib.nameValuePair "Super+Ctrl+${key}" (action "moveToWorkspace${toString n}"))
      ])
      workspaceKeys));

  # Denial's default shortcuts (v0.6.14, compositor/src/bin/deniald/
  # native_shortcut.rs, default_shortcut_file), for when shortcuts.json
  # doesn't exist yet: Denial would write these itself on its first start.
  # Those on keys above are replaced; so is Super alone, which opens the
  # launcher by default (Super+C does here).
  defaultShortcuts =
    {
      "Ctrl+Alt+Backspace" = action "shutdown";
      "Super" = launcher;
      "Super+A" = action "openOverview";
      "ThreeFingerSwipeUp" = action "openOverview";
      "Super+Shift+Up" = action "toggleVerticalMaximize";
      "Super+Tab" = action "windowSwitcher";
      "Super+V" = action "openClipboard";
      "Super+Shift+S" = action "captureRegion";
      "Super+M" = action "minimizeWindow";
      "Super+Shift+M" = action "minimizeAllWindows";
      "Super+W" = action "toggleMaximize";
      "Super+F" = action "toggleFullscreen";
      "Super+Escape" = action "releasePointer";
      "Super+K" = action "closeWindow";
      "Super+L" = action "lockScreen";
      "VolumeUp" = action "volumeUp";
      "VolumeDown" = action "volumeDown";
      "VolumeMute" = action "volumeMute";
      "BrightnessUp" = action "brightnessUp";
      "BrightnessDown" = action "brightnessDown";
      "Super+VolumeUp" = action "brightnessUp";
      "Super+VolumeDown" = action "brightnessDown";
      "Super+Space" = action "nextKeyboardLayout";
      "Super+Shift+Space" = action "previousKeyboardLayout";
      "ThreeFingerSwipeLeft" = action "windowSwitcher";
      "ThreeFingerSwipeRight" = action "windowSwitcher";
      "Super+Left" = action "focusLeft";
      "Super+Right" = action "focusRight";
      "Super+Up" = action "focusUp";
      "Super+Down" = action "focusDown";
      "Super+Ctrl+Left" = action "swapLeft";
      "Super+Ctrl+Right" = action "swapRight";
      "Super+Ctrl+Up" = action "swapUp";
      "Super+Ctrl+Down" = action "swapDown";
      "Super+Alt+Left" = action "previousWorkspace";
      "Super+Alt+Right" = action "nextWorkspace";
      "Super+Alt+Shift+Left" = action "moveToPreviousWorkspace";
      "Super+Alt+Shift+Right" = action "moveToNextWorkspace";
      "FourFingerSwipeRight" = action "previousWorkspace";
      "FourFingerSwipeLeft" = action "nextWorkspace";
      "FourFingerSwipeDown" = action "previousWorkspace";
      "FourFingerSwipeUp" = action "nextWorkspace";
      "Super+Minus" = action "resizeShrinkWidth";
      "Super+Equal" = action "resizeGrowWidth";
      "Super+Shift+Minus" = action "resizeShrinkHeight";
      "Super+Shift+Equal" = action "resizeGrowHeight";
      "Super+R" = action "cyclePresetWindowWidth";
      "Super+Alt+P" = {
        type = "pluginAction";
        id = "denial_desktop.colorTuning";
      };
    }
    // lib.listToAttrs (lib.concatMap (n: [
      (lib.nameValuePair "Super+${toString n}" (action "switchWorkspace${toString n}"))
      (lib.nameValuePair "Super+Shift+${toString n}" (action "moveToWorkspace${toString n}"))
    ]) (lib.range 1 9));

  toBindings = lib.mapAttrsToList (shortcut: target: {inherit shortcut target;});

  config = json.generate "denial-config.json" {
    inherit settings;
    # Settings and shortcuts versions of Denial 0.6.14; merge.nu leaves a file
    # of another version alone.
    settingsVersion = 30;
    shortcutsVersion = 13;
    shortcuts = toBindings shortcuts;
    # Keys whose default bindings are dropped besides the ones above.
    replaced = ["Super"];
    defaultShortcuts = toBindings defaultShortcuts;
    # The same image as the other sessions' background.
    wallpaper = "file:/home/${username}/wallpaper.jpg";
  };
in {
  home.activation.denialConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${pkgs.nushell}/bin/nu ${./merge.nu} ${config}
  '';
}
