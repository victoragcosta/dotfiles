# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  pkgs,
  lib,
  ...
}:
{
  imports = [ ./common.nix ];

  # Build aarch64 hosts (cubopi) locally through QEMU user emulation.
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.memtest86.enable = true;
  # Keep the 196 MiB ESP from filling up with kernels/initrds.
  boot.loader.systemd-boot.configurationLimit = 3;

  # Select internationalisation properties.
  i18n.inputMethod = {
    type = "fcitx5";
    enable = true;
    fcitx5.addons = with pkgs; [
      fcitx5-mozc
      fcitx5-gtk
    ];
  };

  environment.variables = {
    # Cedilla fix
    # GTK_IM_MODULE = "cedilla";
    # QT_IM_MODULE = "cedilla";

    # Better compatibility with fcitx5
    XMODIFIERS = "@im=fcitx";
  };

  # Enable the KDE Plasma Desktop Environment.
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  # Enable advanced features for Xbox and similar controllers
  hardware.xpadneo.enable = true;

  environment.systemPackages = with pkgs; [
    ghostty
    brave
    vlc
    # torrential # removed
    gparted
    kdePackages.kalk
    gamemode
    quickemu

    # Diagnostics tools
    v4l-utils
    clinfo
    libcamera
  ];

  # setup virtualisation
  virtualisation.spiceUSBRedirection.enable = true;

  # List programs you want to enable
  programs = {
    steam.enable = lib.mkDefault true;
    # Adds better support for running AppImages
    appimage.enable = lib.mkDefault true;
  };

  # Enables my VR configuration at ../home/vr.nix if this is set to true
  my.vr = {
    enable = lib.mkDefault false;
    programs = {
      kaon.enable = lib.mkDefault false;
      wayvr.enable = lib.mkDefault true;
    };
  };

  # List services that you want to enable:
  services = {
    # Auto mount drives
    udisks2.enable = true;

    # Configure and install udev related packages
    udev.packages = with pkgs; [
      vial
      via
    ];

    # Enable fwupd to update BIOS and other firmwares
    fwupd.enable = true;

    # Enable MongoDB server
    mongodb.enable = true;

    # Disable sunshine by default
    sunshine = {
      enable = lib.mkDefault false;
      switch-screen = lib.mkDefault false;
    };
  };
}
