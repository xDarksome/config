# AirPlay receiver, so a Mac can mirror or extend its screen to this machine
# (Control Center → Screen Mirroring). Runs in the desktop session. A new
# device enters a password once, from:
#   cat ~/.local/state/uxplay/password
{
  pkgs,
  username,
  ...
}: {
  # UxPlay announces itself through Avahi.
  services.avahi.settings.publish = {
    disable-publishing = false;
    disable-user-service-publishing = false;
    # The announcement points at <hostname>.local, so its address too.
    publish-addresses = true;
  };

  # UxPlay's fixed ports (its -p option).
  networking.firewall = {
    allowedTCPPorts = [7000 7001 7100];
    allowedUDPPorts = [6000 6001 7011];
  };

  # Hardware video decoding on the Intel GPU.
  hardware.graphics.extraPackages = [pkgs.intel-media-driver];

  home-manager.users.${username}.systemd.user.services.uxplay = {
    Unit = {
      Description = "AirPlay receiver";
      PartOf = ["graphical-session.target"];
      After = ["graphical-session.target"];
    };
    Service = {
      # stdbuf: UxPlay buffers its output when it isn't a terminal, so
      # without it the journal shows nothing.
      ExecStart = "${pkgs.coreutils}/bin/stdbuf -oL -eL ${pkgs.nushell}/bin/nu ${./uxplay.nu} ${pkgs.uxplay}/bin/uxplay";
      Restart = "on-failure";
    };
    Install.WantedBy = ["graphical-session.target"];
  };
}
