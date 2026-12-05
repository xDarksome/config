# niri config (pc only; the session itself is enabled in nixos/pc.nix).
# ~/.config/niri links to this directory in the checkout, so edits to
# config.kdl apply right away (niri reloads it).
{
  config,
  pkgs,
  username,
  ...
}: {
  xdg.configFile."niri".source = config.lib.file.mkOutOfStoreSymlink "/home/${username}/nixos-config/home-manager/niri";

  home.packages = with pkgs; [
    # X11 apps (Steam, most games): niri starts it when one connects.
    xwayland-satellite
    fuzzel # launcher (Super+C)
  ];
}
