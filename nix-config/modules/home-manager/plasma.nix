{
  lib,
  config,
  ...
}:

{
  # To easily find changed configurations you can run
  # `nix run github:nix-community/plasma-manager/trunk#rc2nix > plasma.nix`

  # Enable and configure Plasma settings
  programs.plasma = {
    enable = lib.mkDefault true;

    # System Settings > Appearance > Wallpaper
    workspace = {
      # Point at the home-manager-managed wallpaper (shared with Ghostty)
      # instead of ./files/... — plasma-manager stringifies path values into
      # /nix/store/<flake-source>-source/..., which is not stable and gets
      # garbage collected. `/. + ...` builds a path value from the home
      # directory string without copying the file into the nix store.
      wallpaper = /. + config.xdg.dataHome + "/wallpapers/japan.jpg";
      wallpaperFillMode = "preserveAspectCrop";
    };

    #
    # System Settings (Mimic System Settings GUI order)
    #
    # System Settings > Keyboard > Keyboard
    input.keyboard = {
      numlockOnStartup = "on";
      # options = ["ctrl:nocaps"];
    };

    # System Settings > Keyboard > Shortcuts > Plasma Manager
    hotkeys.commands = {
      launch-brave = {
        name = "Launch Brave";
        key = "Meta+Shift+B";
        command = "brave";
      };
      toggle-polonium = {
        name = "Toggle Auto-Tiling";
        key = "Meta+Ctrl+T";
        command = "/home/cubo/dotfiles/toggle-tiling.sh";
      };
    };

    # System Settings > Text & Fonts > Fonts
    fonts = {
      fixedWidth = {
        family = "FiraCode Nerd Font Mono";
        pointSize = 10;
      };
    };

    kwin = {
      # System Settings > Window Management > Desktop Effects > ...
      effects = {
        blur = {
          enable = true;
          noiseStrength = 1;
          strength = 1;
        };
        fallApart.enable = true;
        fps.enable = false; # useful for benchmarking
        minimization = {
          animation = "magiclamp";
          duration = 250;
        };
        slideBack.enable = true;
        translucency.enable = true;
        wobblyWindows.enable = true;
      };

      # Tiling window manager
      scripts.polonium = {
        # enable = true;
        settings = {
          layout.engine = "binaryTree";
        };
      };
    };

    # System Settings > Screen Locking > Configure Appearance
    kscreenlocker = {
      autoLock = false;
      # timeout = 0;
    };

    powerdevil = {

      # When connected to a charger
      AC = {
        autoSuspend.action = "nothing";
        # autoSuspend.idleTimeout = 10 * 60; # 10 min in s
        dimDisplay.enable = true;
        dimDisplay.idleTimeout = 3 * 60; # 3 min in s
        inhibitLidActionWhenExternalMonitorConnected = true;
        powerButtonAction = "showLogoutScreen";
        powerProfile = "balanced";
        turnOffDisplay.idleTimeout = 5 * 60; # 5 min in s
        turnOffDisplay.idleTimeoutWhenLocked = 1 * 60; # 1 min in s
        whenLaptopLidClosed = "doNothing";
        whenSleepingEnter = "hybridSleep";
      };

      # When not connected to a charger
      battery = {
        autoSuspend.action = "hibernate";
        autoSuspend.idleTimeout = 5 * 60;
        dimDisplay.enable = true;
        dimDisplay.idleTimeout = 1 * 60; # 1 min in s
        inhibitLidActionWhenExternalMonitorConnected = true;
        powerButtonAction = "showLogoutScreen";
        powerProfile = "powerSaving";
        turnOffDisplay.idleTimeout = 3 * 60; # 3 min in s
        turnOffDisplay.idleTimeoutWhenLocked = 1 * 60; # 1 min in s
        whenLaptopLidClosed = "sleep";
        whenSleepingEnter = "hybridSleep";
      };

      batteryLevels = {
        criticalAction = "hibernate";
        criticalLevel = 5;
        lowLevel = 15;
      };
    };

    #
    # Spectacle
    #
    spectacle = {
      # Spectacle > Configure Spectacle > Shortcuts
      shortcuts = {
        captureActiveWindow = "Meta+@";
        captureCurrentMonitor = "Meta+#";
        captureRectangularRegion = "Meta+Shift+S";
        recordRegion = "Meta+Shift+R";
        recordScreen = "Meta+R";
      };
    };

    # Other shortcuts
    shortcuts = {
      "services/com.mitchellh.ghostty.desktop"."_launch" = "Meta+T";
      "services/org.kde.konsole.desktop"."_launch" = [ ];
      "services/org.kde.plasma.emojier.desktop"."_launch" = "Meta+.";
    };

  };
}
