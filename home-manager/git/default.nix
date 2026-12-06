{
  pkgs,
  ...
}: {
  # git-lfs for the wallpapers in the config repo (see .gitattributes); its
  # filter is set up in ./config.toml.
  home.packages = with pkgs; [git git-lfs];

  home.file = {
    ".config/git/config".source = ./config.toml;
  };
}
