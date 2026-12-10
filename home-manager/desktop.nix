# Home config shared by the desktop hosts (pc and x16; nixos/desktop.nix).
{
  pkgs,
  ...
}: {
  imports = [
    ./core.nix
    ./wezterm
  ];

  home.packages = with pkgs; [
    wl-clipboard
  ];
}
