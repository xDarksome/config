# Desktop PC: AMD Ryzen 9 9950X3D, Radeon RX 9070 XT. Shared desktop setup is
# in ./desktop.nix. Runs the disk that came from the x16 laptop
# (./legacy-fs.nix, `nixosConfigurations.pc`); fresh installs use ./disko.nix
# (`pc-disko`). The disk layout module also sets system.stateVersion.
# Session: niri with the Serpantinum shell, started from tuigreet.
{
  config,
  lib,
  pkgs,
  username,
  inputs,
  ...
}: {
  imports = [
    ./desktop.nix
    inputs.serpantinum.nixosModules.default

    ./bitcoin/mod.nix
    ./monero/mod.nix

    ./glance
    ./syncthing/mod.nix

    ./qbittorrent

    # Auto Tab Discard settings for Brave.
    ./brave.nix

    # Fan Modes, switched with the power profile.
    ./coolercontrol
  ];

  hardware = {
    cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    # Load amdgpu in the initrd for a native-resolution console from early boot
    # and a graphical LUKS prompt.
    amdgpu.initrd.enable = true;
  };

  boot.initrd.availableKernelModules = ["nvme" "xhci_pci" "ahci" "usbhid" "usb_storage" "sd_mod"];
  # Fan control. The board's fan controller is a Nuvoton chip (nct6775
  # driver), which the firmware also claims (ACPI). The driver reaches it
  # through ASUS's firmware interface only on boards in its list, and the
  # ROG STRIX B850-I isn't there, so it gets the chip directly:
  # acpi_enforce_resources=lax lets it load despite the firmware's claim.
  # CoolerControl then sets the fans, switching Mode with the power profile
  # (./coolercontrol).
  boot.kernelParams = ["acpi_enforce_resources=lax"];

  # Let xwayland-satellite's Xwayland socket get the 8 MiB send buffer it asks
  # for (home-manager/niri); the default cap is about 208 KiB.
  boot.kernel.sysctl."net.core.wmem_max" = 8 * 1024 * 1024;
  boot.kernelModules = ["kvm-amd" "nct6775"];

  networking.hostName = "pc";

  programs.steam.enable = true;

  # Per game, set Steam's launch options to `gamemoderun %command%`. While a
  # game runs, GameMode switches the CPU to its performance governor, raises
  # the game's priority, and pins it to the CCD with the 3D V-Cache (found from
  # the L3 sizes; pin_cores is on by default).
  # gamescope, Valve's game compositor, per game from its Steam launch options
  # (`gamescope ... -- %command%`). With niri at scale 2, X11 games go through
  # xwayland-satellite, which hands their cursor over at the wrong scale (twice
  # the size, blurry); gamescope gives the game a full-resolution surface,
  # draws the cursor itself and does adaptive sync (--adaptive-sync).
  programs.gamescope.enable = true;

  # No X11 bell through PipeWire: its x11-bell module crashes PipeWire (and
  # with it all audio) when the X server goes away, e.g. when
  # xwayland-satellite exits.
  services.pipewire.extraConfig.pipewire."90-no-x11-bell"."context.properties"."module.x11.bell" = false;

  programs.gamemode = {
    enable = true;
    settings.general.renice = 10;
  };

  # Login: tuigreet (https://github.com/tuigreet/tuigreet) on greetd, a text
  # greeter listing the installed sessions (niri); it remembers the last user
  # and session.
  services.greetd = {
    enable = true;
    settings.default_session = {
      user = "greeter";
      command = lib.concatStringsSep " " [
        (lib.getExe pkgs.tuigreet)
        "--time"
        "--remember"
        "--remember-user-session"
        "--asterisks"
        "--sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
      ];
    };
  };
  # Unlock the login keyring (Secret Service for apps) with the login password.
  security.pam.services.greetd.enableGnomeKeyring = true;

  # Desktop plumbing that COSMIC and Plasma used to switch on: drives and
  # network shares (file managers), power status and power modes, and firmware
  # updates.
  services = {
    gvfs.enable = true;
    udisks2.enable = true;
    upower.enable = true;
    power-profiles-daemon.enable = true;
    fwupd.enable = true;
  };

  home-manager.users.${username} = {
    # Steam outside the VPN: its own launcher entry, with every Exec line
    # (the app, its actions and steam:// links) run through mullvad-exclude.
    # Games started from it are excluded too. In ~/.local/share/applications,
    # this steam.desktop takes precedence over the system one.
    xdg.dataFile."applications/steam.desktop".source = pkgs.runCommand "steam-mullvad-exclude.desktop" {} ''
      sed 's|^Exec=steam |Exec=/run/wrappers/bin/mullvad-exclude steam |' \
        ${pkgs.steam-unwrapped}/share/applications/steam.desktop > $out
      grep -q '^Exec=/run/wrappers/bin/mullvad-exclude steam ' $out
    '';

    imports = [
      ../home-manager/niri
      inputs.serpantinum.homeManagerModules.default
      ../home-manager/serpantinum
      # Brave with Auto Tab Discard.
      ../home-manager/brave
    ];
    # The wallpaper picker shows the config repo's wallpapers/ (Git LFS, see
    # .gitattributes), straight from the checkout, so images added there show
    # up without a rebuild. The shell picks one of them on its first start.
    programs.serpantinum.settings.wallpaperDir = "/home/${username}/nixos-config/wallpapers";
    home.packages = with pkgs; [
      # Audio device and volume control: GUI and TUI, both native PipeWire.
      pwvucontrol
      wiremix
    ];
  };

  # The monitor is on the motherboard's USB-C port, which belongs to the CPU's
  # built-in GPU. niri renders on the RX 9070 XT anyway and uses the built-in
  # GPU only to scan out (debug render-drm-device in home-manager/niri's
  # config.kdl). This rule gives the RX 9070 XT's render node a fixed name for
  # that, matched by PCI device ID (check with `lspci -nn`: 1002:7550 is the
  # RX 9070 XT).
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="renderD[0-9]*", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x7550", SYMLINK+="dri/dgpu-render"
  '';

  # niri. Its config and shortcuts are in home-manager/niri.
  programs.niri.enable = true;

  # Serpantinum (flake input), the desktop shell in niri: bar, dock,
  # notifications, on-screen displays, lock screen, idle, wallpaper. Its
  # settings are in home-manager/serpantinum. The system module adds what the
  # shell relies on (PipeWire, NetworkManager, Bluetooth, power profiles, the
  # lock screen's PAM service, I2C for monitor brightness) and Ski, its file
  # manager.
  programs.serpantinum.enable = true;

  environment.sessionVariables = {
    # Apps pick their GPU separately from the compositor, and without this they
    # landed on the iGPU. Mesa's OpenGL and Vulkan device selection (and so
    # Proton/DXVK) take the RX 9070 XT as the default GPU by vendor:device ID.
    DRI_PRIME = "1002:7550";
  };
  # Music from the syncthing folder.
  services.navidrome = {
    enable = true;
    settings = {
      MusicFolder = "/home/${username}/sync/music";
    };
  };
  systemd.services.navidrome.serviceConfig.ProtectHome = lib.mkForce false;

  services.memos.enable = true;

  services.tor.relay.onionServices.test = {
    path = "/var/lib/tor/test-service/";
    map = [3000];
  };

  environment.systemPackages = with pkgs; [
    tor-browser

    mullvad-browser

    electrum

    qmk

    restic
    rclone
  ];

  # system.stateVersion comes from the disk layout module (see the top);
  # home-manager's state version from home-manager/core.nix.
}
