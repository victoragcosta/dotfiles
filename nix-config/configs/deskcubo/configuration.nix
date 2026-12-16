# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  config,
  pkgs,
  lib,
  ...
}:
{
  imports = [
    # Include the results of the hardware scan.
    ../../modules/nixos/base.nix
    ./hardware-configuration.nix
  ];

  fileSystems."/mnt/sata-ssd" = {
    device = "/dev/disk/by-uuid/9bd6eb78-e750-4b56-820d-301472544d56";
    fsType = "ext4";
  };

  fileSystems."/mnt/hdd" = {
    device = "/dev/disk/by-uuid/a57743fa-e502-4f99-ba93-023a7429d734";
    fsType = "ext4";
  };

  networking.hostName = "deskcubo"; # Define your hostname.

  # Enable Wake-on-LAN on the onboard Ethernet controller.
  networking.interfaces.enp5s0.wakeOnLan.enable = true;
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  services.sunshine = {
    enable = lib.mkForce true;
    switch-screen = lib.mkForce true;
  };

  # Log in automatically at boot so a graphical session (and therefore
  # sunshine.service) exists without touching the machine, but immediately lock
  # it so the desktop is never left exposed. The lock screen can be unlocked
  # remotely through Sunshine, since input injection happens below the
  # compositor.
  services.displayManager.autoLogin = {
    enable = true;
    user = "cubo";
  };

  # Keep the user systemd manager (and its services, e.g. steam-run-url) alive
  # even when no session is active.
  users.users.cubo.linger = true;

  systemd.user.services.lock-on-graphical-session = {
    description = "Lock the session as soon as Plasma starts";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    # Units declared here are instantiated for every user, including sddm.
    unitConfig.ConditionUser = "cubo";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.systemd}/bin/loginctl lock-session";
    };
  };

  # Enables VR on my desktop
  my.vr = {
    enable = lib.mkForce true;
    programs.kaon.enable = lib.mkForce true;
  };

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?
}
