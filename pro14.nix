# Work MacBook Pro 14 (Apple Silicon, MDM-managed), as close to the Linux
# setup as macOS allows: AeroSpace with the niri keys, an external keyboard
# that behaves like on Linux (Karabiner-Elements), and the shared terminal
# tools from home-manager. Nix itself is the Determinate install, and
# Karabiner-Elements comes from its official installer (see below).
#
#   darwin-rebuild switch --flake ~/config#pro14
#
# The repo is cloned to ~/config. The hostname (NA-C3HD7) is left to MDM.
{
  lib,
  pkgs,
  username,
  ...
}: let
  home = "/Users/${username}";

  # Keys of the external keyboard as Karabiner names them, with the name
  # AeroSpace uses for the ones bound there.
  letters = lib.stringToCharacters "abcdefghijklmnopqrstuvwxyz";
  digits = lib.stringToCharacters "1234567890";
  punctuation = [
    "hyphen"
    "equal_sign"
    "open_bracket"
    "close_bracket"
    "backslash"
    "semicolon"
    "quote"
    "grave_accent_and_tilde"
    "comma"
    "period"
    "slash"
  ];
  keys = letters ++ digits ++ punctuation;

  # The Win key (Command on a Mac) is the WM key, as Super is on niri.
  # Karabiner turns Win+key into these modifier sets, which apps don't use,
  # and AeroSpace binds them:
  #   Win+key       -> ctrl+alt+cmd+key
  #   Win+Shift+key -> ctrl+alt+cmd+shift+key
  #   Win+Ctrl+key  -> ctrl+alt+shift+key
  mod = "ctrl-alt-cmd";
  modShift = "ctrl-alt-cmd-shift";
  modCtrl = "ctrl-alt-shift";

  wezterm = "${pkgs.wezterm}/Applications/WezTerm.app";

  # The active window's border color; pro14-borders.nu hides it when there's
  # nothing to tell apart.
  borderColor = "0xfffaa356";
  updateBorder = "exec-and-forget ${pkgs.nushell}/bin/nu ${./pro14-borders.nu} ${pkgs.aerospace}/bin/aerospace ${pkgs.jankyborders}/bin/borders ${borderColor}";

  # Karabiner rules apply to external keyboards only; the built-in one stays
  # standard macOS.
  external = {
    type = "device_unless";
    identifiers = [{is_built_in_keyboard = true;}];
  };
  # In the terminal Ctrl stays Ctrl, for the shell and Helix.
  notTerminal = {
    type = "frontmost_application_unless";
    bundle_identifiers = ["^com\\.github\\.wez\\.wezterm$"];
  };

  remap = conditions: from: fromMods: optional: to: toMods: {
    type = "basic";
    from = {
      key_code = from;
      modifiers = {
        mandatory = fromMods;
        inherit optional;
      };
    };
    to = [
      {
        key_code = to;
        modifiers = toMods;
      }
    ];
    inherit conditions;
  };
  win = remap [external];
  inTerminal = {
    type = "frontmost_application_if";
    bundle_identifiers = notTerminal.bundle_identifiers;
  };
  app = remap [external notTerminal];

  karabiner = {
    profiles = [
      {
        name = "Linux";
        selected = true;
        virtual_hid_keyboard.keyboard_type_v2 = "ansi";
        # The Sonsei ZMK keyboard (Bluetooth) also reports itself as a
        # pointing device (ZMK's mouse keys), and Karabiner leaves such
        # devices alone unless told to modify them.
        devices = [
          {
            identifiers = {
              vendor_id = 7504;
              product_id = 24926;
              is_keyboard = true;
              is_pointing_device = true;
            };
            ignore = false;
            # Cancel out macOS's natural scrolling for its scroll keys, so
            # they scroll as on Linux; the trackpad keeps natural scrolling.
            mouse_flip_vertical_wheel = true;
            mouse_flip_horizontal_wheel = true;
          }
        ];
        complex_modifications.rules = [
          {
            description = "Win+C/L/P/W: Spotlight, lock, screenshot, Mission Control; Win+B in WezTerm";
            manipulators = [
              (win "c" ["command"] [] "spacebar" ["left_command"])
              (win "l" ["command"] [] "q" ["left_control" "left_command"])
              (win "p" ["command"] [] "4" ["left_command" "left_shift"])
              (win "w" ["command"] [] "up_arrow" ["left_control"])
              # AeroSpace closes windows with their close button, which
              # WezTerm's title-bar-less window lacks; WezTerm closes it on
              # Cmd+Shift+W instead (home-manager/wezterm/config.lua).
              (remap [external inTerminal] "b" ["command"] [] "w" ["left_command" "left_shift"])
            ];
          }
          {
            description = "Win+Ctrl+key for AeroSpace";
            manipulators = map (k: win k ["command" "control"] [] k ["left_control" "left_option" "left_shift"]) keys;
          }
          {
            description = "Win+key (and Win+Shift+key) for AeroSpace";
            manipulators = map (k: win k ["command"] ["shift"] k ["left_control" "left_option" "left_command"]) keys;
          }
          {
            description = "Linux text navigation outside the terminal";
            manipulators = [
              (app "left_arrow" ["control"] ["shift"] "left_arrow" ["left_option"])
              (app "right_arrow" ["control"] ["shift"] "right_arrow" ["left_option"])
              (app "up_arrow" ["control"] ["shift"] "up_arrow" ["left_option"])
              (app "down_arrow" ["control"] ["shift"] "down_arrow" ["left_option"])
              (app "delete_or_backspace" ["control"] [] "delete_or_backspace" ["left_option"])
              (app "delete_forward" ["control"] [] "delete_forward" ["left_option"])
              (app "home" ["control"] ["shift"] "up_arrow" ["left_command"])
              (app "end" ["control"] ["shift"] "down_arrow" ["left_command"])
              (app "home" [] ["shift"] "left_arrow" ["left_command"])
              (app "end" [] ["shift"] "right_arrow" ["left_command"])
            ];
          }
          {
            description = "Linux Ctrl shortcuts outside the terminal (Ctrl+Tab stays)";
            manipulators =
              [(app "y" ["control"] [] "z" ["left_command" "left_shift"])]
              ++ map (k: app k ["control"] ["shift"] k ["left_command"]) keys;
          }
        ];
      }
    ];
  };
in {
  nixpkgs.hostPlatform = "aarch64-darwin";

  # Determinate Nix manages Nix itself.
  nix.enable = false;

  system.primaryUser = username;
  users.users.${username}.home = home;

  fonts.packages = [pkgs.fira];

  # Display sleeps after 60 idle minutes on the charger (pmset -c); the
  # battery setting is left as is. nix-darwin's power.sleep.display sets both.
  # The screen saver is off (it can't differ by power source), so the screen
  # locks when the display sleeps: 60 minutes on the charger.
  system.activationScripts.postActivation.text = ''
    /usr/bin/pmset -c displaysleep 60
    launchctl asuser "$(id -u ${username})" sudo -u ${username} \
      defaults -currentHost write com.apple.screensaver idleTime -int 0
  '';

  system.defaults = {
    NSGlobalDomain = {
      # Close to niri's repeat-delay 350 ms and rate 25/s (units of 15 ms).
      InitialKeyRepeat = 23;
      KeyRepeat = 3;
      # Repeat keys instead of the accent pop-up.
      ApplePressAndHoldEnabled = false;
      NSAutomaticWindowAnimationsEnabled = false;
    };
    # No mouse acceleration, as on niri. The speed (System Settings, Mouse,
    # Tracking speed 5) was matched by hand to Linux: the Sonsei's mouse keys
    # cross the screen in about as long as on the 4K monitor at scale 2.
    CustomUserPreferences.".GlobalPreferences" = {
      "com.apple.mouse.scaling" = 0.875;
      "com.apple.mouse.linear" = true;
    };
    dock.autohide = true;
    # Both recommended by AeroSpace.
    dock.expose-group-apps = true;
    spaces.spans-displays = true;
  };

  services.aerospace = {
    enable = true;
    settings = {
      gaps = {
        inner.horizontal = 0;
        inner.vertical = 0;
        outer.left = 0;
        outer.right = 0;
        outer.top = 0;
        outer.bottom = 0;
      };
      # Tile WezTerm even if AeroSpace's dialog heuristics say otherwise.
      # Show or hide the active window's border.
      on-focus-changed = [updateBorder];
      exec-on-workspace-change = ["/bin/sh" "-c" (lib.removePrefix "exec-and-forget " updateBorder)];
      on-window-detected = [
        {
          "if".app-id = "com.github.wez.wezterm";
          run = ["layout tiling"];
        }
      ];
      # The niri binds (home-manager/niri/config.kdl), Win as Mod.
      mode.main.binding = let
        workspaceKeys = ["i" "e" "a" "y" "o" "u" "x" "j" "k"];
        workspaces = lib.listToAttrs (lib.concatLists (lib.imap1 (n: k: [
            (lib.nameValuePair "${mod}-${k}" "workspace ${toString n}")
            (lib.nameValuePair "${modCtrl}-${k}" "move-node-to-workspace ${toString n}")
          ])
          workspaceKeys));
      in
        workspaces
        // {
          "${mod}-n" = "exec-and-forget open -na '${wezterm}'";
          "${mod}-b" = "close";
          "${mod}-f" = "macos-native-fullscreen";
          "${mod}-m" = ["fullscreen" updateBorder];

          "${mod}-h" = "focus left";
          "${mod}-t" = "focus down";
          "${mod}-d" = "focus up";
          "${mod}-s" = "focus right";
          "${modCtrl}-h" = "move left";
          "${modCtrl}-t" = "move down";
          "${modCtrl}-d" = "move up";
          "${modCtrl}-s" = "move right";

          "${mod}-minus" = "resize smart -50";
          "${mod}-equal" = "resize smart +50";
          "${modShift}-minus" = "resize height -50";
          "${modShift}-equal" = "resize height +50";
          "${modCtrl}-r" = "balance-sizes";
        };
    };
  };

  # The active window's border, as on niri.
  services.jankyborders = {
    enable = true;
    width = 1.0;
    hidpi = true;
    active_color = borderColor;
    # Square, as on niri.
    style = "square";
    inactive_color = "0x00000000";
  };

  # Karabiner-Elements itself is installed with its official installer, not
  # nix-darwin's services.karabiner-elements: that module expects the launch
  # agent files Karabiner moved into its app in v15, and its activation fails
  # (nix-darwin/nix-darwin#1041). Its rules come from home-manager below.

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = {inherit username;};
    users.${username} = {lib, ...}: let
      hmLib = lib.hm;
    in {
      imports = [
        ./home-manager/nushell
        ./home-manager/git
        ./home-manager/gitui
        ./home-manager/helix
        ./home-manager/wezterm
      ];

      home.username = username;
      home.homeDirectory = home;

      # core.nix's tools, without the Linux-only ones.
      home.packages = with pkgs; [
        zoxide

        file
        wget
        zip
        unzip
        libargon2

        age
        gnupg
        gpg-tui
        pinentry-curses

        sops

        (python3.withPackages (ps: [
          ps.bech32
        ]))

        dua

        btop
      ];

      # A copy, not a link into the store: Karabiner saves its config by
      # replacing the file, which would drop a symlink. Every switch puts
      # the Nix version back, and Karabiner reloads it.
      home.activation.karabiner = hmLib.dag.entryAfter ["writeBoundary"] ''
        run rm -f "$HOME/.config/karabiner/karabiner.json"
        run mkdir -p "$HOME/.config/karabiner"
        run cp ${pkgs.writeText "karabiner.json" (builtins.toJSON karabiner)} "$HOME/.config/karabiner/karabiner.json"
        run chmod 644 "$HOME/.config/karabiner/karabiner.json"
      '';

      # The wallpaper, from the repo's wallpapers/ (Git LFS: needs a
      # `git lfs pull` in ~/config first). Set on every display and Space on
      # each switch; a failure only warns, e.g. if MDM enforces its own.
      home.activation.wallpaper = hmLib.dag.entryAfter ["writeBoundary"] ''
        wallpaper="$HOME/config/wallpapers/1308922.jpg"
        if [ ! -f "$wallpaper" ]; then
          warnEcho "No wallpaper at $wallpaper"
        elif head -c 40 "$wallpaper" | grep -q "git-lfs"; then
          warnEcho "$wallpaper is a Git LFS pointer: run git lfs pull in ~/config"
        else
          run ${pkgs.desktoppr}/bin/desktoppr "$wallpaper" || warnEcho "Couldn't set the wallpaper"
        fi
      '';

      home.stateVersion = "26.11";
    };
  };

  system.stateVersion = 6;
}
