# Brave (x16), with Auto Tab Discard built from its GitHub source
# (./auto-tab-discard.nix) and this config's own Focus New Tabs
# (./focus-new-tabs.nix). home-manager writes Brave's "External Extensions"
# entries for the local .crx files; Brave installs them on its next start.
{pkgs, ...}: let
  autoTabDiscard = pkgs.callPackage ./auto-tab-discard.nix {};
  focusNewTabs = pkgs.callPackage ./focus-new-tabs.nix {};
in {
  programs.brave = {
    enable = true;
    extensions = [
      {
        inherit (autoTabDiscard) id version;
        crxPath = "${autoTabDiscard}/auto-tab-discard.crx";
      }
      {
        inherit (focusNewTabs) id version;
        crxPath = "${focusNewTabs}/focus-new-tabs.crx";
      }
    ];
  };
}
