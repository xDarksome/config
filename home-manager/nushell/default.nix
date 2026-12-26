{
  pkgs,
  lib,
  config,
  ...
}: let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  # The config repo's checkout: ~/nixos-config on Linux, ~/config on the Mac.
  nushellConfig = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/${
    if isDarwin
    then "config"
    else "nixos-config"
  }/home-manager/nushell";
in {
  home.packages = with pkgs; [
    nushell
    nushellPlugins.formats
  ];

  home.file =
    {
      ".config/nushell".source = nushellConfig;
    }
    # On macOS Nushell reads ~/Library/Application Support/nushell unless
    # XDG_CONFIG_HOME is set.
    // lib.optionalAttrs isDarwin {
      "Library/Application Support/nushell".source = nushellConfig;
    };
}
