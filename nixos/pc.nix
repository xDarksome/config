# Desktop PC: AMD Ryzen 9 9950X3D, Radeon RX 9070 XT. Shared desktop setup is
# in ./desktop.nix. Disk layout: ./disko.nix (installed from the installer ISO).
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
  ];

  hardware = {
    cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    # Load amdgpu in the initrd for a native-resolution console from early boot
    # and a graphical LUKS prompt.
    amdgpu.initrd.enable = true;
  };

  boot.initrd.availableKernelModules = ["nvme" "xhci_pci" "ahci" "usbhid" "usb_storage" "sd_mod"];
  boot.kernelModules = ["kvm-amd"];

  networking.hostName = "pc";

  programs.steam.enable = true;

  # Per game, set Steam's launch options to `gamemoderun %command%`. While a
  # game runs, GameMode switches the CPU to its performance governor, raises
  # the game's priority, and pins it to the CCD with the 3D V-Cache (found from
  # the L3 sizes; pin_cores is on by default).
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
  # updates. (x16 gets its own through COSMIC, with system76-power for power.)
  services = {
    gvfs.enable = true;
    udisks2.enable = true;
    upower.enable = true;
    power-profiles-daemon.enable = true;
    fwupd.enable = true;
  };

  home-manager.users.${username} = {
    imports = [
      ../home-manager/niri
      inputs.serpantinum.homeManagerModules.default
      ../home-manager/serpantinum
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
  # Required; keep it at the release the machine was first installed with.
  # (home-manager's state version comes from home-manager/core.nix.)
  system.stateVersion = "26.11";
}
