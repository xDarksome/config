# Desktop PC: AMD Ryzen 9 9950X3D, Radeon RX 9070 XT. Shared desktop setup is
# in ./desktop.nix. Disk layout: ./disko.nix (installed from the installer ISO).
# Sessions: Hyprland, niri and sway, plus Denial for testing, picked in
# tuigreet (no COSMIC or KDE).
{
  config,
  lib,
  pkgs,
  username,
  inputs,
  ...
}: let
  # Sway's pc-only output and gaming settings (merged into home-manager/sway).
  swayGaming = {
    # VRR. Sway has no fullscreen-only mode: it's on for the desktop too,
    # which can flicker on some monitors. No tearing: with the monitor on the
    # iGPU and games on the RX 9070 XT, tearing capped fullscreen games at ~60
    # FPS in Hyprland (and allow_tearing defaults to off).
    output."*".adaptive_sync = "on";
  };
in {
  imports = [
    ./desktop.nix
    inputs.denial.nixosModules.default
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
  # greeter listing the installed sessions; it remembers the last user and
  # session.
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

  # Hyprland. Its config and shortcuts are in home-manager/hyprland.
  programs.hyprland.enable = true;
  # Super+L; the NixOS module also sets up its PAM service.
  programs.hyprlock.enable = true;
  home-manager.users.${username} = {
    imports = [../home-manager/hyprland ../home-manager/niri ../home-manager/denial];
    home.packages = with pkgs; [
      # Audio device and volume control: GUI and TUI, both native PipeWire.
      pwvucontrol
      wiremix
    ];
    wayland.windowManager.sway.config = swayGaming;
  };

  # The monitor is on the motherboard's USB-C port, which belongs to the CPU's
  # built-in GPU. Render on the RX 9070 XT anyway and use the
  # built-in GPU only to scan out: Hyprland renders on the first device in
  # AQ_DRM_DEVICES, and games pick the compositor's main GPU. The list is
  # colon-separated, so the by-path names (which contain colons) can't be used;
  # these rules add colon-free names, matched by PCI device ID
  # (check with `lspci -nn`: 1002:7550 is the RX 9070 XT, 1002:13c0 the iGPU).
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x7550", SYMLINK+="dri/dgpu"
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x13c0", SYMLINK+="dri/igpu"
    SUBSYSTEM=="drm", KERNEL=="renderD[0-9]*", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x7550", SYMLINK+="dri/dgpu-render"
  '';

  # niri. Its config and shortcuts are in home-manager/niri.
  programs.niri.enable = true;

  # Denial (flake input), being tried out next to niri. Its module adds the
  # session, its portal and a polkit agent (both only used in Denial), and the
  # wlroots portal's screen-share picker (a Zenity list, as Denial has no
  # layer-shell yet; sway shares that portal).
  programs.denial = {
    enable = true;
    # Skip one of the compositor's tests: it checks that a thread's recorded
    # run time (/proc/<tid>/schedstat) grows across a short busy loop, but the
    # kernel only updates that at scheduler ticks, and the 9950X3D finishes
    # the loop between two of them. The compositor is built inside the
    # package through callPackage, so only that call gets the extra flag.
    package = pkgs.denial.override {
      callPackage = path: args: let
        drv = pkgs.callPackage path args;
      in
        if baseNameOf (toString path) == "compositor.nix"
        then
          drv.overrideAttrs (old: {
            checkFlags = (old.checkFlags or []) ++ ["--skip=cpu_scheduling::game::tests::this_thread_counts_its_cycles"];
          })
        else drv;
    };
  };
  # The monitor is on the iGPU's USB-C port: keep KMS there and render on the
  # RX 9070 XT, as the other sessions do (the udev rules for these names are
  # above). Denial's launcher reads this file; settings and shortcuts are in
  # home-manager/denial.
  environment.etc."denial/session.conf".text = ''
    DENIAL_DRM_DEVICE=/dev/dri/igpu
    DENIAL_RENDER_DEVICE=/dev/dri/dgpu-render
  '';
  # Denial's prebuilt Flutter engine; without it, the engine builds from
  # source for hours.
  nix.settings = {
    extra-substituters = ["https://denial.cachix.org"];
    extra-trusted-public-keys = ["denial.cachix.org-1:wd8YTnvPmugFrtdMJWtR1XdVknR3/g2nmBJkT+vAruo="];
  };

  # Sway. Its config is home-manager/sway (shared with x16's home config); the
  # pc-only settings are swayGaming above.
  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
  };

  environment.sessionVariables = {
    AQ_DRM_DEVICES = "/dev/dri/dgpu:/dev/dri/igpu";
    # The same for sway (wlroots): the first device renders.
    WLR_DRM_DEVICES = "/dev/dri/dgpu:/dev/dri/igpu";
    # Apps pick their GPU separately from the compositor, and without this they
    # landed on the iGPU. Mesa's OpenGL and Vulkan device selection (and so
    # Proton/DXVK) take the RX 9070 XT as the default GPU by vendor:device ID.
    DRI_PRIME = "1002:7550";
  };
  # Required; keep it at the release the machine was first installed with.
  # (home-manager's state version comes from home-manager/core.nix.)
  system.stateVersion = "26.11";
}
