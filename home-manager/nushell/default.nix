{
  pkgs,
  config,
  ...
}: {
  home.packages = with pkgs; [
    nushell
    nushellPlugins.formats
  ];

  # The config repo's checkout: ~/nixos-config on Linux, ~/config on the Mac.
  home.file.".config/nushell".source = let
    repo =
      if pkgs.stdenv.hostPlatform.isDarwin
      then "config"
      else "nixos-config";
  in
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/${repo}/home-manager/nushell";
}
