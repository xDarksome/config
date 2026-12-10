# Home config shared by the desktop hosts (pc and x16; nixos/desktop.nix).
# x16 adds its own on top in ./x16.nix.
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
