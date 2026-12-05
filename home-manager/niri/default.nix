# niri config (pc only; the session itself is enabled in nixos/pc.nix).
# ~/.config/niri links to this directory in the checkout, so edits to
# config.kdl apply right away (niri reloads it).
{
  config,
  lib,
  pkgs,
  username,
  ...
}: let
  # Start a user service with niri only, not with pc's other sessions (COSMIC,
  # Plasma, Hyprland, sway): niri runs as niri.service, and puts the Wayland
  # session's environment into systemd before it reports ready.
  withNiri = {
    Unit = {
      PartOf = ["niri.service"];
      After = ["niri.service"];
    };
    Install.WantedBy = ["niri.service"];
  };
  lock = "${pkgs.swaylock}/bin/swaylock -f -c 000000";
in {
  xdg.configFile."niri".source = config.lib.file.mkOutOfStoreSymlink "/home/${username}/nixos-config/home-manager/niri";

  home.packages = with pkgs; [
    # X11 apps (Steam, most games): niri starts it when one connects.
    xwayland-satellite
    # Media keys (config.kdl).
    playerctl
  ];

  # What the COSMIC session runs itself (cosmic-osd, cosmic-notifications,
  # cosmic-idle, cosmic-bg), for niri.

  # Password prompts for polkit (e.g. NetworkManager's and blueman's GUI tools).
  systemd.user.services.polkit-gnome-agent = lib.recursiveUpdate withNiri {
    Unit.Description = "polkit authentication agent";
    Service = {
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
    };
  };

  # Notifications: mako, in COSMIC's colors with the border accent. A plain
  # niri-only service rather than home-manager's services.mako, which installs
  # a D-Bus activation file that would let mako start in the other sessions
  # and take over from their own notification daemons.
  xdg.configFile."mako/config".text = ''
    background-color=#0d1117
    text-color=#f5f5f5
    border-color=#faa356
    border-size=2
    border-radius=0
    default-timeout=5000
  '';
  systemd.user.services.mako = lib.recursiveUpdate withNiri {
    Unit.Description = "mako notification daemon";
    Service = {
      Type = "dbus";
      BusName = "org.freedesktop.Notifications";
      ExecStart = "${pkgs.mako}/bin/mako";
      Restart = "on-failure";
    };
  };

  # Idle: like COSMIC's settings, turn the screen off after 15 minutes and
  # don't suspend; lock before the system sleeps, or when asked to lock.
  services.swayidle = {
    enable = true;
    systemdTargets = ["niri.service"];
    timeouts = [
      {
        timeout = 15 * 60;
        command = "${pkgs.niri}/bin/niri msg action power-off-monitors";
      }
    ];
    events = {
      before-sleep = lock;
      lock = lock;
    };
  };

  # Wallpaper: the same image as COSMIC's background, zoomed to fill.
  systemd.user.services.swaybg = lib.recursiveUpdate withNiri {
    Unit.Description = "wallpaper";
    Service = {
      ExecStart = "${pkgs.swaybg}/bin/swaybg -m fill -i %h/wallpaper.jpg";
      Restart = "on-failure";
    };
  };

  # On-screen volume indicator for the media keys (config.kdl).
  services.swayosd.enable = true;
  systemd.user.services.swayosd = {
    Unit = {
      PartOf = lib.mkForce ["niri.service"];
      After = lib.mkForce ["niri.service"];
    };
    Install.WantedBy = lib.mkForce ["niri.service"];
  };

  # Walker (https://github.com/abenz1267/walker) as the launcher (Super+C),
  # with elephant, its backend, as a user service. Walker's own background
  # service isn't used: niri starts it at login (config.kdl), so it only runs
  # in niri, not in pc's other sessions.
  services.elephant = {
    enable = true;
    # The wireplumber provider (audio devices: set default, volume, mute) only
    # loads when wpctl and pw-dump are on elephant's PATH, which its package
    # doesn't add and a user service's PATH doesn't reliably include.
    package = pkgs.symlinkJoin {
      name = "elephant-with-wireplumber";
      paths = [pkgs.elephant];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/elephant \
          --suffix PATH : ${lib.makeBinPath [pkgs.wireplumber pkgs.pipewire]}
      '';
      meta.mainProgram = "elephant";
    };
  };
  services.walker = {
    enable = true;
    systemd.enable = false;
    # Added to Walker's defaults: audio devices are listed after typing "#"
    # (Ctrl+D sets the default device, Ctrl+Y/Ctrl+N change the volume,
    # Ctrl+M mutes).
    settings.providers.prefixes = [
      {
        prefix = "#";
        provider = "wireplumber";
      }
    ];
  };
}
