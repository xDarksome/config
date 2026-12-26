# Focus New Tabs (./focus-new-tabs): a tiny extension of this config's own
# that switches to tabs opened from another tab, so a middle-clicked link
# opens in front (Chromium has no setting for that). Packed into a .crx for
# Brave to install locally, signed with a fixed key (./focus-new-tabs.pem) to
# keep its ID stable, like ./auto-tab-discard.nix. Bump `version` (here and in
# the manifest) whenever the extension changes, or Brave keeps the old one.
{
  stdenvNoCC,
  go-crx3,
}: let
  version = "1.0";
  # From the key: `crx3 id focus-new-tabs.crx`.
  id = "jdldnhogjgkglefpklppgdmlpeoeipig";
in
  stdenvNoCC.mkDerivation {
    pname = "focus-new-tabs-crx";
    inherit version;
    src = ./focus-new-tabs;

    nativeBuildInputs = [go-crx3];

    buildPhase = ''
      grep -q '"version": "${version}"' manifest.json
      crx3 pack . -p ${./focus-new-tabs.pem} -o $TMPDIR/focus-new-tabs.crx
      test "$(crx3 id $TMPDIR/focus-new-tabs.crx)" = "${id}"
    '';

    installPhase = ''
      install -Dm444 $TMPDIR/focus-new-tabs.crx $out/focus-new-tabs.crx
    '';

    passthru = {inherit id;};
  }
