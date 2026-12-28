# Brave enterprise policies (pc), read from /etc/brave/policies/managed.
#
# Auto Tab Discard settings: Brave hands them to the extension as its managed
# storage. The extension (built in
# home-manager/brave) only accepts the keys in its schema.json.
#
# The extension treats these as defaults: a setting saved in its own options
# page overrides them, and saving the options page saves every setting. If
# they don't apply, reset the extension's settings (options page, Reset,
# double-click) and leave the options page unsaved.
{pkgs, ...}: let
  autoTabDiscard = pkgs.callPackage ../home-manager/brave/auto-tab-discard.nix {};
in {
  environment.etc."brave/policies/managed/auto-tab-discard.json".text = builtins.toJSON {
    "3rdparty".extensions.${autoTabDiscard.id} = {
      # Discard every tab, pinned or not, when Brave (or the extension)
      # starts; the active tab is never discarded.
      "startup-pinned" = true;
      "startup-unpinned" = true;
      # Pinned tabs aren't protected, or startup couldn't discard them.
      "pinned" = false;
      # No minimum tab count: startup discarding applies it too, and would
      # skip discarding with 6 or fewer tabs.
      "number" = 0;
      # Never discarded, at startup or later. Covers subdomains, e.g.
      # app.slack.com and web.telegram.org.
      "whitelist" = ["slack.com" "telegram.org"];
    };
  };

  # t.me pages redirect to tg:// to open the Telegram desktop app, which isn't
  # installed. Blocking tg:// with URLBlocklist replaced the whole t.me page
  # with "This page is blocked", so instead Brave may launch tg:// from t.me
  # without asking, and the handler below ignores it: the t.me page stays.
  environment.etc."brave/policies/managed/telegram.json".text = builtins.toJSON {
    AutoLaunchProtocolsFromOrigins = [
      {
        protocol = "tg";
        allowed_origins = ["https://t.me"];
      }
    ];
  };

  # Without a tg:// handler the desktop shows an "Open With… No Apps
  # available" dialog. This one does nothing. The system-wide default leaves
  # ~/.config/mimeapps.list alone.
  environment.systemPackages = [
    (pkgs.makeDesktopItem {
      name = "ignore-tg-links";
      desktopName = "Ignore Telegram links";
      exec = "${pkgs.coreutils}/bin/true %u";
      mimeTypes = ["x-scheme-handler/tg"];
      noDisplay = true;
    })
  ];
  xdg.mime.defaultApplications."x-scheme-handler/tg" = "ignore-tg-links.desktop";

  # Energy Saver off (0 = disabled): it throttles background tabs and
  # animations to save power, which a desktop doesn't need.
  environment.etc."brave/policies/managed/energy-saver.json".text = builtins.toJSON {
    BatterySaverModeAvailability = 0;
  };
}
