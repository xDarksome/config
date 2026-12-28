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
  # Start a user service with niri only, not with every graphical session:
  # niri runs as niri.service, and puts the Wayland session's environment into
  # systemd before it reports ready.
  withNiri = {
    Unit = {
      PartOf = ["niri.service"];
      After = ["niri.service"];
    };
    Install.WantedBy = ["niri.service"];
  };

  # xwayland-satellite, patched to find out why it drops Xwayland's Wayland
  # connection (Xwayland logs "Connection reset by peer", then satellite
  # panics and every X11 app, e.g. Dota 2, loses its display):
  # - ./xwayland-satellite-log-drops.patch logs the reason wayland-backend
  #   gives when it drops Xwayland (satellite discarded it), and asks for an
  #   8 MiB send buffer on Xwayland's socket (logging what it got), so a few
  #   seconds of Xwayland not reading don't fill it;
  # - ./wayland-backend-drop-reason.patch, for the vendored wayland-backend:
  #   when sending an event fails it drops the client with a reason naming the
  #   event and the error, instead of a bare ConnectionClosed.
  # Look for "Xwayland's Wayland" in the journal (journalctl --user -b).
  xwayland-satellite = pkgs.xwayland-satellite.overrideAttrs (old: {
    patches = (old.patches or []) ++ [./xwayland-satellite-log-drops.patch];
    postPatch =
      (old.postPatch or "")
      + ''
        patch -p1 -d "$cargoDepsCopy/source-registry-0/wayland-backend-0.3.11" \
          < ${./wayland-backend-drop-reason.patch}
      '';
  });
in {
  xdg.configFile."niri".source = config.lib.file.mkOutOfStoreSymlink "/home/${username}/nixos-config/home-manager/niri";

  home.packages = with pkgs; [
    # X11 apps (Steam, most games): niri starts it when one connects.
    xwayland-satellite
    # Media keys (config.kdl).
    playerctl
  ];

  # The Serpantinum shell (home-manager/serpantinum) brings the bar,
  # notifications, on-screen displays, lock screen, idle handling and
  # wallpaper.

  # Password prompts for polkit (e.g. NetworkManager's and blueman's GUI tools).
  systemd.user.services.polkit-gnome-agent = lib.recursiveUpdate withNiri {
    Unit.Description = "polkit authentication agent";
    Service = {
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
    };
  };

  # Border colors from Serpantinum's palette: the shell writes its current
  # colors (from the wallpaper or a preset) to
  # ~/.local/state/serpantinum/qs_colors.json, and recolors only itself and
  # apps, never compositor borders. Whenever that file changes, and when niri
  # starts, ./serpantinum-colors.nu renders them into
  # ~/.local/state/niri/serpantinum-colors.kdl, which config.kdl includes;
  # niri reloads it on its own.
  systemd.user.services.niri-serpantinum-colors = lib.recursiveUpdate withNiri {
    Unit.Description = "niri border colors from Serpantinum's palette";
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.nushell}/bin/nu ${./serpantinum-colors.nu}";
    };
  };
  systemd.user.paths.niri-serpantinum-colors = lib.recursiveUpdate withNiri {
    Unit.Description = "watch Serpantinum's palette";
    Path.PathChanged = "%h/.local/state/serpantinum/qs_colors.json";
  };
}
