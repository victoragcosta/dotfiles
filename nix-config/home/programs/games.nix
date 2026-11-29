{
  config,
  lib,
  pkgs,
  system,
  bedrock-on-linux,
  ...
}:
{
  config = lib.mkIf config.my.desktop.enable {
    # Allow unfree packages
    nixpkgs.config.allowUnfree = lib.mkForce true;

    users.users.cubo.packages = [
      pkgs.vintagestory
      # Minecraft
      (pkgs.prismlauncher.overrideAttrs (
        oldAttrs:
        let
          extraLibs = with pkgs; [
            glib
            nss
            nspr
            atk
            libdrm
            expat
            libxkbcommon
            libgbm
            gtk3
            pango
            cairo
            alsa-lib
            dbus
            at-spi2-core
            cups
            udev
            systemd
            libX11
            libXcomposite
            libXdamage
            libXext
            libXfixes
            libXrandr
          ];
        in
        {
          buildInputs = (oldAttrs.buildInputs or [ ]) ++ extraLibs;
          qtWrapperArgs = (oldAttrs.qtWrapperArgs or [ ]) ++ [
            "--prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath extraLibs}"
          ];
        }
      ))
      # Minecraft Bedrock (Windows build via Wine)
      #
      # BedrockOnLinux bundles PySide6/Qt 6.12, but the Plasma session exports a
      # QT_PLUGIN_PATH full of Qt 6.11 plugins. Qt picks those up first and fails
      # to load the "wayland" platform plugin ("no Qt platform plugin could be
      # initialized"). Drop the variable for this app only so it uses its own
      # bundled Qt plugins.
      (bedrock-on-linux.packages.${system}.default.overrideAttrs (old: {
        postFixup = (old.postFixup or "") + ''
          wrapProgram $out/bin/bedrock-on-linux --unset QT_PLUGIN_PATH
        '';
      }))
      # For accessing sunshine
      pkgs.moonlight-qt
      pkgs.ckan
    ];

    networking.firewall = {
      allowedUDPPorts = [
        19132
        7551
      ];
      # Se você usa o modo LAN do BedrockOnLinux, também pode precisar liberar uma faixa de portas UDP dinâmica
      allowedUDPPortRanges = [
        {
          from = 19133;
          to = 19200;
        }
      ];
    };

    environment.systemPackages = with pkgs; [
      # Package that helps games run with priority
      gamemode
      # Game backup
      ludusavi
    ];
  };
}
