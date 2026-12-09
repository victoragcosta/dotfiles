{
  config,
  lib,
  pkgs,
  stable-pkgs,
  ...
}:
{
  config = lib.mkMerge [
    {
      # Allow unfree packages
      nixpkgs.config.allowUnfree = true;

      users.users.cubo.packages =
        with pkgs;
        [ android-tools ]
        ++ lib.optionals config.my.vpn.enable [
          proton-vpn-cli
        ]
        ++ lib.optionals config.my.desktop.enable [
          vial
          thunderbird
          spotify
          orca-slicer
          zapzap
          (stable-pkgs.discord.override {
            # On cubobook, Discord's bundled Electron defaults to the first DRM
            # render node, which is the NVIDIA dGPU (renderD128). KWin composites
            # on the AMD iGPU, so screen-share dma-bufs allocated on the dGPU
            # can't be imported by the compositor (ghost frames / flicker). Pin
            # Discord to the iGPU's render node so its buffers stay on the
            # compositor's GPU.
            commandLineArgs =
              "--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --force-device-scale-factor=1"
              + lib.optionalString (config.networking.hostName == "cubobook")
                " --render-node-override=/dev/dri/by-path/pci-0000:05:00.0-render";
          })
          stable-pkgs.freecad
          easyeffects
          libreoffice-qt
          yt-dlp
          theclicker
          proton-vpn
        ];

      environment.systemPackages = [ pkgs.rclone ];

      services.cloudflare-warp.enable = config.my.vpn.enable;
    }
    (lib.mkIf config.my.vpn.enable {
      # Keep WARP installed, but only start it on demand with
      # `sudo systemctl start cloudflare-warp`.
      systemd.services.cloudflare-warp = {
        wantedBy = lib.mkForce [ ];
        restartIfChanged = lib.mkForce false;
        serviceConfig.Restart = lib.mkForce "no";
      };
    })
    (lib.mkIf config.my.desktop.enable {
      # Add flatpak
      services.flatpak.enable = true;
      systemd.services.flatpak-repo = {
        wantedBy = [ "multi-user.target" ];
        path = [ pkgs.flatpak ];
        script = ''
          flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
        '';
      };

      environment.variables = {
        # Fix libreoffice using x11 instead of wayland
        QT_QPA_PLATFORM = "wayland";
        # Fix giant scale discord
        ELECTRON_OZONE_PLATFORM_HINT = "auto";
      };
    })
  ];
}
