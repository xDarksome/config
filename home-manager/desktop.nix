# Home config of the desktop host (pc; nixos/desktop.nix).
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
